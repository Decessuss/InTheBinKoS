-- Shared guild list. Only current officer-chat speakers may publish records.
local PREFIX,LEGACY_PREFIX = "ForeverKoS2","ForeverKoS1"
local frame = CreateFrame("Frame")
local guild, db, me
local roster, queue, requests, seen = {}, {}, {}, {}
local rosterGUIDs={}
local queuedMessages={}
local unavailableWhispers={}
local recentWhispers={}
local receiveBudget={}
local accessDelivery={}
local announced={}
local announcedGuilds={}
local localSoundTimes={}
local localGuildSoundTimes={}
local debugEnabled=false
local accessDebug=false
local debugSeen={}
local elapsed, refresh, lastRequest,lastQueryQueued = 0, 0, -1000000,-1000000
ForeverKoS = {}
local function say(s) print("|cffff5555<in the bin> KoS List:|r " .. s) end
local function clean(s) return (tostring(s or ""):gsub("[%c|]", " ")) end
local function accessTrace(text) if accessDebug then say("ACCESS: " .. clean(text)) end end
local function displayName(s) return clean(s):match("^[^-]+") or "" end
ForeverKoS.DisplayName = displayName
-- Character identity is the full first/last name only. Legacy realm suffixes
-- are discarded at every input boundary, including roster and addon messages.
local function full(s)
    if type(s)~="string" or s:find("[%c|]") then return nil end
    s=s:match("^ *(.-) *$"):gsub(" +"," ")
    s=s:match("^([^-]+)") or ""
    s=s:match("^ *(.-) *$")
    if s=="" or #s>100 then return nil end
    return s
end
-- Quoted names support spaces while keeping existing single-name commands compatible.
local function parseNameReason(input)
    local text = input:match("^ *(.-) *$")
    local quote = text:sub(1,1)
    if quote == '"' or quote == "'" then
        local finish = text:find(quote,2,true)
        if not finish then return nil,nil,"Close the quoted player name." end
        local tail = text:sub(finish+1)
        if tail ~= "" and not tail:match("^%s") then return nil,nil,"Put a space after the quoted player name." end
        local name = text:sub(2,finish-1)
        if name == "" then return nil,nil,"Enter a player name inside the quotes." end
        return name,tail:match("^%s*(.*)$")
    end
    return text:match("^(%S+)%s*(.*)$")
end
ForeverKoS.ParseNameReason = parseNameReason
local function key(s) local n = full(s); return n and string.lower(n) end
local function characterName(n,surname)
    -- Forever returns first name and surname in the two UnitFullName slots.
    -- A real realm value is still ignored, for compatibility with standard clients.
    local realm=GetRealmName and GetRealmName()
    local normalizedRealm=GetNormalizedRealmName and GetNormalizedRealmName()
    if n and surname and surname~="" and not n:find(" ",1,true)
        and surname~=realm and surname~=normalizedRealm then n=n .. " " .. surname end
    return full(n)
end
ForeverKoS.CharacterNameFromParts=characterName
local function unitName(unit)
    local n,surname=UnitFullName(unit)
    if not n and UnitName then n=UnitName(unit) end
    return characterName(n,surname)
end
ForeverKoS.UnitCharacterName=unitName
-- Migrate active records without modifying the retained legacy snapshots.
local function migrateGuild(scope)
    local root=ForeverKoSDB.guilds
    local target=root[scope] or {clock=0,records={}}
    if target.realmFreeNames then return target end
    local result={clock=target.clock or 0,records={},grants={},sightings={},guildTargets={},realmFreeNames=true}
    for k,v in pairs(target) do
        if k~="records" and k~="grants" and k~="sightings" and k~="guildTargets" then result[k]=v end
    end
    local function mergeMap(source,field)
        for _,old in pairs(source[field] or {}) do
            local row={};for k,v in pairs(old) do row[k]=v end
            row.editor=row.editor and full(row.editor)
            row.spotter=row.spotter and full(row.spotter)
            if field~="guildTargets" then row.name=full(row.name) end
            local k=field=="guildTargets" and row.name and string.lower(row.name) or key(row.name)
            if k then
                local previous=result[field][k]
                local stamp=field=="sightings" and (row.stamp or 0) or (row.rev or 0)
                local oldStamp=previous and (field=="sightings" and (previous.stamp or 0) or (previous.rev or 0)) or -1
                local editor=row.editor or row.spotter or ""
                local oldEditor=previous and (previous.editor or previous.spotter or "") or ""
                if not previous or stamp>oldStamp or (stamp==oldStamp and (editor>oldEditor or (editor==oldEditor and row.deleted))) then result[field][k]=row end
                if field~="sightings" then result.clock=math.max(result.clock,row.rev or 0) end
            end
        end
    end
    for oldScope,source in pairs(root) do
        if oldScope==scope or oldScope:sub(1,#scope+1)==scope .. "@" then
            for _,field in ipairs({"records","grants","sightings","guildTargets"}) do mergeMap(source,field) end
        end
    end
    result.realmFreeNames=true
    root[scope]=result
    return result
end
local function nativeOfficer()
    local query=C_GuildInfo and C_GuildInfo.IsGuildOfficer or IsGuildOfficer
    if type(query)~="function" then return nil end
    local ok,value=pcall(query)
    if ok and type(value)=="boolean" then return value end
end
local function rankOrder(name)
    local k=key(name)
    local guid=k and rosterGUIDs[k]
    if k and k==key(me) and UnitGUID then guid=UnitGUID("player") or guid end
    if guid and C_GuildInfo and C_GuildInfo.GetGuildRankOrder then
        local ok,value=pcall(C_GuildInfo.GetGuildRankOrder,guid)
        if ok and type(value)=="number" and value>=1 then return value end
    end
    local rank=k and roster[k]
    if rank==nil and k and k==key(me) then
        local _,_,ownRank=GetGuildInfo("player")
        rank=ownRank
    end
    return type(rank)=="number" and rank+1 or nil
end
local function rankFlags(order)
    if not order or not (C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags) then return nil end
    local ok,flags=pcall(C_GuildInfo.GuildControlGetRankFlags,order)
    return ok and type(flags)=="table" and flags or nil
end
-- Permanent addon administrator; peers apply the same guild-roster check.
local function isNamedAdmin(name)
    local k=key(name)
    return guild~=nil and (k=="decessuss reaper"or k=="decbank reaper")and roster[k]~=nil
end
local function isOfficer(name)
    local k=key(name)
    if not k then return false end
    if isNamedAdmin(name) then return true end
    -- The server's own-player check does not depend on the guild roster cache.
    -- Never use it to authorize another character or a claimed addon message.
    if k==key(me) and GetGuildInfo("player") and nativeOfficer()==true then return true end
    local order=rankOrder(name)
    if order==1 then return true end
    local flags=rankFlags(order)
    return flags~=nil and flags[4]==true
end
local function permitted(name)
    if isOfficer(name) then return true end
    local k=key(name)
    local grant=db and db.grants and db.grants[k]
    return k~=nil and roster[k]~=nil and grant~=nil and not grant.deleted
end
local function rebuild()
    local g = GetGuildInfo("player")
    me = unitName("player")
    local scope = g
    if scope ~= guild then
        guild, db = scope, nil
        queue, seen, requests = {}, {}, {}
        queuedMessages={};unavailableWhispers={};recentWhispers={}
        announced={};announcedGuilds={};localSoundTimes={};localGuildSoundTimes={};accessDelivery={};receiveBudget={}
        lastRequest,lastQueryQueued = -1000000,-1000000
        if scope then
            db=migrateGuild(scope)
            if ForeverKoS.Security then ForeverKoS.Security.Migrate(db) end
        end
    end
    roster,rosterGUIDs = {},{}
    if not g then return end
    for i=1, GetNumGuildMembers() do
        local n, _, rank, _, _, _, _, _, _, _, _, _, _, _, _, _, guid = GetGuildRosterInfo(i)
        local k=key(n)
        if k then roster[k]=rank;rosterGUIDs[k]=guid end
    end
    if db and ForeverKoS.Security and ForeverKoS.Security.CanRestore(db) and #ForeverKoS.Security.State(db).backups==0 then ForeverKoS.Security.Backup(db) end
end
local function encode(s) return (s:gsub("([^%w%-%. ])", function(c) return string.format("%%%02X", string.byte(c)) end)) end
local function decode(s) return (s:gsub("%%(%x%x)", function(c) return string.char(tonumber(c,16)) end)) end
local function pack(r)
    return table.concat({"R", r.rev, encode(r.editor), r.deleted and "1" or "0", encode(r.name), encode(r.reason)}, "\t")
end
local function merge(r,source,actor)
    if not db then return end
    r.name=full(r.name);r.editor=full(r.editor)
    local k = key(r.name)
    if not k or not r.editor then return end
    return ForeverKoS.Security.Merge(db,"records",k,r,source or "local",actor or me)
end
local function whisperUnavailable(target)
    local k=key(target)
    if not k then return true end
    if unavailableWhispers[k] and GetTime()-unavailableWhispers[k]<60 then return true end
    -- Read the current roster at send time: a cached reply can outlive its recipient.
    for i=1,GetNumGuildMembers() do
        local name,_,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
        if key(name)==k then return online~=true and online~=1 end
    end
    return true
end
local function cancelWhispers(target)
    local k=key(target);if not k then return end
    unavailableWhispers[k]=GetTime()
    for i=#queue,1,-1 do
        local item=queue[i]
        if item[2]=="WHISPER" and key(item[3])==k then
            table.remove(queue,i);queuedMessages[item[6]]=nil
        end
    end
end
local function systemPlayer(message,format)
 if type(format)~="string"then return end
 local marker="\001"
 local pattern=format:gsub("%%1%$s",marker):gsub("%%s",marker)
 if not pattern:find(marker,1,true)then return end
 pattern=pattern:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1"):gsub(marker,"(.+)")
 local name=message:match("^"..pattern.."$")
 if name then
  name=name:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
  name=name:gsub("|H[^|]*|h(.-)|h",function(display)return display:gsub("^%[",""):gsub("%]$","")end)
 end
 return name
end
function ForeverKoS.HandleOfflineSystemMessage(message)
 if type(message)~="string"or(issecretvalue and issecretvalue(message))then return end
 -- A real offline notification is authoritative even before the roster updates.
 local name=systemPlayer(message,ERR_FRIEND_OFFLINE_S)or systemPlayer(message,ERR_GUILD_MEMBER_OFFLINE_S)
 local k=name and key(name)
 if k and roster[k]~=nil then cancelWhispers(name);return end
 name=systemPlayer(message,ERR_CHAT_PLAYER_NOT_FOUND_S);k=name and key(name)
 if not k then return end
 -- Track each destination: another send must not erase an earlier failure.
 if recentWhispers[k]and GetTime()-recentWhispers[k]<=20 then cancelWhispers(name);return end
 for _,item in ipairs(queue)do
  if item[2]=="WHISPER"and key(item[3])==k then cancelWhispers(name);return end
 end
end
local function isLegacyReadOnly(msg)
    return msg=="P" or msg=="l" or msg:sub(1,2)=="V\t" or msg:sub(1,2)=="K\t" or msg:sub(1,2)=="L\t" or msg:sub(1,2)=="W\t"
end
local function enqueue(msg, channel, target)
    if #msg>250 then return end
    channel=channel or "GUILD"
    if channel=="WHISPER" and whisperUnavailable(target) then return end
    local code=msg:sub(1,2)
    local live=channel=="GUILD" and code=="S\t"
    local classInfo=channel=="GUILD" and code=="I\t"
    local identity=live and (msg:match("^S\t[^\t]+\t([^\t]+)") or msg) or msg
    local wirePrefix=isLegacyReadOnly(msg) and LEGACY_PREFIX or PREFIX
    local id=channel .. "\001" .. (target or "") .. "\001" .. (live and "sighting:" or "") .. identity
    local pending=queuedMessages[id]
    if pending then
        if live then pending[1]=msg;pending[5]=GetTime() end
        return
    end
    local bulk=channel=="WHISPER" and (code=="C\t" or code=="H\t" or code=="U\t" or code=="g\t" or code=="d\t" or code=="N\t" or code=="D\t")
    local priority=(live or classInfo) and 0 or (bulk and 2 or 1)
    if #queue>=5000 then
        if not live and not classInfo then return end
        -- Fresh sightings must still fit when history has filled the queue.
        local dropped=table.remove(queue,#queue);queuedMessages[dropped[6]]=nil
    end
    local item={msg,channel,target,priority,GetTime(),id,wirePrefix,0}
    queue[#queue+1]=item;queuedMessages[id]=item
end
local function transportBlocked()
    if type(IsInInstance)~="function" then return false end
    local ok,inside=pcall(IsInInstance)
    return not ok or inside==true
end
local function nextMessage()
    if transportBlocked() then return end
    while #queue>0 do
        local index=1
        for i=2,#queue do if queue[i][4]<queue[index][4] then index=i end end
        local item=table.remove(queue,index);queuedMessages[item[6]]=nil
        if item[2]=="WHISPER" and whisperUnavailable(item[3]) then
            cancelWhispers(item[3])
        elseif item[4]~=0 or GetTime()-item[5]<=25 then return item end
    end
end
local function pendingSnapshot(target)
    for _,item in ipairs(queue) do
        if item[2]=="WHISPER" and key(item[3])==key(target) then return true end
    end
    return false
end
local function packGrant(r,cached)
    return table.concat({cached and "g" or "G",r.rev,encode(r.editor),r.deleted and "1" or "0",encode(r.name)},"\t")
end
local function mergeGrant(r)
    db.grants=db.grants or {}
    r.name=full(r.name);r.editor=full(r.editor)
    local k=key(r.name)
    if not k or not r.editor then return end
    if not ForeverKoS.Security.GrantCapacity(db,k,r.deleted) then return end
    if not r.deleted and roster[k]==nil then return end
    local old=db.grants[k]
    if not old or r.rev>old.rev or (r.rev==old.rev and ((r.deleted and not old.deleted) or (r.deleted==old.deleted and r.editor>old.editor))) then
        db.grants[k]=r;db.clock=math.max(db.clock,r.rev)
        if ForeverKoS.Security then ForeverKoS.Security.Audit(db,r.deleted and "revoke" or "grant","grants",r.name,r.editor) end
        return true
    end
end
function ForeverKoS.CanAdminGuildAccess() return db~=nil and isOfficer(me) end
function ForeverKoS.CanManageAccess() return ForeverKoS.CanAdminGuildAccess() end
function ForeverKoS.GetGrantDelivery(name)
    return accessDelivery[key(name)]
end
function ForeverKoS.SetEditor(name,enabled)
    if not db or not isOfficer(me) then say("Only guild officers can grant or revoke access."); return end
    name=full(name)
    if not name or roster[key(name)]==nil then say("Enter a current guild member's character name."); return end
    local r={name=name,editor=me,rev=db.clock+1,deleted=not enabled}
    local message=packGrant(r)
    if #message>250 then say("Character name is too long to sync."); return end
    if db.clock>=999999999999 then say("Logical revision limit reached.");return end
    if not mergeGrant(r) then say("Grant refused: check named delegate capacity.");return end; accessDelivery[key(name)]={rev=r.rev,status="Waiting for recipient addon"};enqueue(message)
    say((enabled and "Queued list-editing grant for " or "Queued named-access revocation for ") .. displayName(name)
        .. (not enabled and ". Guild officer permissions still apply." or "."))
end
local function publish(target)
    if not db or (not target and not permitted(me)) then return end
    -- Access records require a real officer sender; ordinary peer caches cannot confer permissions.
    if isOfficer(me) then
        for _,r in pairs(db.grants or {}) do if target then enqueue(packGrant(r,true),"WHISPER",target) end end
    end
    for _, r in pairs(db.records) do
        local message=pack(r)
        -- Requested peer snapshots are explicitly distinct from officer edits.
        -- A current officer's explicit publish attests only existing accepted
        -- entries; cached author identity remains history, not the wire actor.
        if target then enqueue("C" .. message:sub(2),"WHISPER",target)
        elseif isOfficer(me) then enqueue("B" .. message:sub(2)) end
    end
    if ForeverKoS.PublishGuildTargets then ForeverKoS.PublishGuildTargets(target) end
    if ForeverKoS.PublishSightings then ForeverKoS.PublishSightings(target) end
    if ForeverKoS.PublishRequests then ForeverKoS.PublishRequests(target) end
end
local function request()
    if not db or GetTime() - lastQueryQueued < 30 then return end
    lastQueryQueued = GetTime()
    enqueue("Q")
end
local function receive(prefix, message, channel, sender)
    if (prefix~=PREFIX and prefix~=LEGACY_PREFIX) or not db or type(message)~="string" or #message>250 then return end
    if channel ~= "GUILD" and channel ~= "WHISPER" then return end
    local senderKey = key(sender)
    if message:sub(1,2)=="G\t" then
        accessTrace("Grant received from [" .. tostring(sender) .. "]; key=[" .. tostring(senderKey)
            .. "]; roster rank=" .. tostring(senderKey and roster[senderKey]) .. "; self=[" .. tostring(me) .. "]")
    end
    if not senderKey or roster[senderKey] == nil or senderKey == key(me) then return end
    -- Protocol v1 remains for presence and read-only PvP statistics only.
    -- It cannot affect list rules, permissions, requests or sighting history.
    if prefix==LEGACY_PREFIX and not isLegacyReadOnly(message) then return end
    local stamp=GetTime();local budget=receiveBudget[senderKey]
    if not budget or stamp-budget.start>=10 then budget={start=stamp,count=0};receiveBudget[senderKey]=budget end
    budget.count=budget.count+1;if budget.count>120 then return end
    if ForeverKoS.ReceivePvPStats and ForeverKoS.ReceivePvPStats(message,sender) then return end
    if ForeverKoS.ReceiveRequest and ForeverKoS.ReceiveRequest(message,sender,channel,isOfficer(sender),GetTime()-lastRequest<=1200) then return end
    if ForeverKoS.ReceivePresence and ForeverKoS.ReceivePresence(message,sender,channel) then return end
    if ForeverKoS.ReceiveGuildTarget and ForeverKoS.ReceiveGuildTarget(message,sender,channel,permitted(sender),GetTime()-lastRequest<=1200,isOfficer(sender)) then return end
    if message:sub(1,2)=="J\t" then
        local revision,result=message:match("^J\t(%d+)\t([AR])$")
        local pending=accessDelivery[senderKey]
        if channel=="WHISPER" and pending and pending.rev==tonumber(revision) then
            -- Routine list snapshots can elicit the same acknowledgement again.
            -- Keep the result visible in the UI without repeating chat messages.
            if pending.result=="A" then return end
            pending.status=result=="A" and "Confirmed by recipient addon" or "Rejected: officer not recognized on their client"
            pending.result=result
            if not pending.notified then
                pending.notified=true
                say(displayName(sender) .. ": " .. pending.status)
            end
        end
        return
    end
    if message:sub(1,2)=="G\t" or message:sub(1,2)=="g\t" then
        local cached=message:sub(1,2)=="g\t"
        if cached and (channel~="WHISPER" or GetTime()-lastRequest>1200) then return end
        if not cached and channel~="GUILD" then return end
        local revision,editor,deleted,name=message:match("^[Gg]\t(%d+)\t([^\t]+)\t([01])\t([^\t]+)$")
        revision=tonumber(revision)
        if not revision or revision>1000000000000 then return end
        editor,name=full(decode(editor)),full(decode(name))
        if not full(editor) or not full(name) or (not cached and (key(editor)~=senderKey or revision>(db.clock or 0)+10000)) then return end
        if not isOfficer(sender) then
            accessTrace("Grant rejected: sender officer permission unavailable.")
            if key(name)==key(me) then enqueue("J\t" .. revision .. "\tR","WHISPER",sender) end
            return
        end
        mergeGrant({name=name,editor=editor,rev=revision,deleted=deleted=="1"})
        accessTrace("Grant target=[" .. tostring(name) .. "]; target matches self=" .. tostring(key(name)==key(me))
            .. "; editing=" .. tostring(permitted(me)))
        if key(name)==key(me) then
            local current=db.grants[key(name)]
            if current.rev==revision and current.editor==editor and current.deleted==(deleted=="1") then
                enqueue("J\t" .. revision .. "\tA","WHISPER",sender)
            end
        end
        return
    end
    if message:sub(1,2)=="I\t" then
        if ForeverKoS.ReceiveSightingClass then ForeverKoS.ReceiveSightingClass(message,sender) end
        return
    end
    if message:sub(1,2) == "S\t" then
        if ForeverKoS.ReceiveSighting then ForeverKoS.ReceiveSighting(message, sender, isOfficer(sender),channel~="GUILD") end
        return
    end
    if message:sub(1,2)=="H\t" then
        if channel=="WHISPER" and GetTime()-lastRequest<=1200 and ForeverKoS.ReceiveSighting then
            ForeverKoS.ReceiveSighting("S" .. message:sub(2),sender,true,true)
        end
        return
    end
    if message == "Q" then
        if pendingSnapshot(sender) then return end
        if GetTime() - (requests[senderKey] or -100) >= 60 then
            requests[senderKey] = GetTime()
            publish(sender)
        end
        return
    end
    local broadcastCache=message:sub(1,2)=="B\t"
    local cached=message:sub(1,2)=="C\t" or broadcastCache
    if broadcastCache then
        if channel~="GUILD" or not isOfficer(sender) then return end
        message="R" .. message:sub(2)
    elseif cached then
        if channel~="WHISPER" or GetTime()-lastRequest>1200 then return end
        message="R" .. message:sub(2)
    elseif channel~="GUILD" or not permitted(sender) then return end
    local v, editor, deleted, name, reason = message:match("^R\t(%d+)\t([^\t]+)\t([01])\t([^\t]+)\t([^\t]*)$")
    v = tonumber(v)
    if not v or v > 1000000000000 then return end
    editor, name, reason = decode(editor), decode(name), decode(reason)
    if not full(editor) or not full(name) or #reason > 60 or reason:find("[%c|]") then return end
    if not cached and key(editor)~=senderKey then return end
    local source=cached and (isOfficer(sender) and "officer-cache" or "peer") or "direct"
    merge({rev=v,editor=editor,deleted=deleted=="1",name=name,reason=reason},source,sender)
end
local function edit(name, reason, deleted)
    if not db or not permitted(me) then say("Editing requires current officer-chat speak permission and a loaded guild roster."); return end
    name = full(name)
    if not name then say("Use the full first and last character name."); return end
    if not ForeverKoS.Security.HasCapacity(db,"records",key(name)) then say("List record limit reached.");return false end
    -- Bound encoded record size, including multibyte names. Never save unsyncable edits.
    if db.clock>=999999999999 then say("Logical revision limit reached.");return false end
    local r = {rev=db.clock+1, editor=me, name=name, reason=clean(reason):sub(1,60), deleted=deleted}
    if #pack(r) > 250 then say("Name/reason too long to sync; use a shorter reason."); return end
    if not merge(r,"local",me) then return false end
    enqueue(pack(r))
    say((deleted and "Removed " or "Added ") .. displayName(name) .. ".");return true
end
function ForeverKoS.PlaySightingSound()
    if type(PlaySoundFile)=="function" then
        local ok,played=pcall(PlaySoundFile,"Interface\\AddOns\\InTheBinKoS\\Media\\EnemySpotted.mp3","Master")
        if ok and played then return end
    end
    -- Keep alerts audible if the client cannot load the bundled clip.
    PlaySound(8959,"Master")
end
-- Local per-opponent suppression of this character's sightings.
local sightingMutes={}
local function muteKey(name) return key(name) end
function ForeverKoS.IsSightingMuted(name)
    local k=muteKey(name);local deadline=k and sightingMutes[k]
    if deadline and GetTime()<deadline then return true end
    if k then sightingMutes[k]=nil end
    return false
end
local function muteLink(name,unmute)
    local encoded=(name:gsub("([^%w ])",function(c)return string.format("%%%02X",c:byte())end))
    return "|Hgarrmission:kosmute:" .. (unmute and "unmute" or "mute") .. ":" .. encoded .. "|h[" .. (unmute and "Unmute" or "Mute 30m") .. "]|h"
end
function ForeverKoS.SetSightingMute(name,seconds)
    name=full(name);if not name then return end
    local k=muteKey(name)
    if seconds==0 then sightingMutes[k]=nil;say("Your sightings of " .. name .. " are unmuted.");return end
    sightingMutes[k]=GetTime()+1800
    say("Your sightings of " .. name .. " are muted for 30 minutes. " .. muteLink(name,true))
end
function ForeverKoS.HandleMuteLink(link)
    if type(link)~="string" then return end
    local action,encoded=link:match("^garrmission:kosmute:(%a+):(.+)$")
    if action~="mute" and action~="unmute" then return end
    local name=(encoded:gsub("%%(%x%x)",function(c)return string.char(tonumber(c,16))end))
    ForeverKoS.SetSightingMute(name,action=="unmute" and 0 or 1)
end
if hooksecurefunc and SetItemRef then hooksecurefunc("SetItemRef",function(link)ForeverKoS.HandleMuteLink(link)end) end
local validClasses={WARRIOR=true,PALADIN=true,HUNTER=true,ROGUE=true,PRIEST=true,SHAMAN=true,MAGE=true,WARLOCK=true,DRUID=true,DEATHKNIGHT=true,MONK=true,DEMONHUNTER=true,EVOKER=true}
function ForeverKoS.ValidClassToken(token) return type(token)=="string" and validClasses[token] and token or nil end
function ForeverKoS.ClassColoredName(name,token)
    token=ForeverKoS.ValidClassToken(token)
    if token=="PRIEST" then return "|cffbfbfbf" .. displayName(name) .. "|r" end
    local color=token and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[token]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]))
    if not color then return displayName(name) end
    local function byte(v)return math.floor(math.max(0,math.min(1,v))*255+0.5)end
    return string.format("|cff%02x%02x%02x%s|r",byte(color.r),byte(color.g),byte(color.b),displayName(name))
end
function ForeverKoS.SightingInMyZone(sighting)
    if not sighting or type(sighting.map)~="number" or sighting.map<=0 then return false end
    local ok,same=pcall(function()
        if C_Map and C_Map.GetBestMapForUnit then
            local map=C_Map.GetBestMapForUnit("player")
            if map and map==sighting.map then return true end
        end
        local zone=GetRealZoneText and GetRealZoneText() or GetZoneText()
        local info=C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(sighting.map)
        return type(zone)=="string" and zone~="" and info and info.name==zone or false
    end)
    return ok and same==true
end
local function alert(name, reason, test, sighting, rule, level, classToken)
    if (not sighting or key(sighting.spotter)==key(me)) and ForeverKoS.IsSightingMuted(name) then return end
    local localOnly=ForeverKoS.Settings().sightingSoundSameZoneOnly==true
    local personallySpotted=not sighting or key(sighting.spotter)==key(me)
    -- Distant silent reports must not consume the sound cooldown for a later
    -- local/same-zone detection. Chat/aura cooldowns remain shared as before.
    if localOnly and (personallySpotted or ForeverKoS.SightingInMyZone(sighting)) and not test and db and db.sound~=false then
        local k=key(name)
        local guildKey=rule and rule.kind=="guild" and string.lower(rule.name)
        if (not localSoundTimes[k] or GetTime()-localSoundTimes[k]>=60)
                and (not guildKey or not localGuildSoundTimes[guildKey] or GetTime()-localGuildSoundTimes[guildKey]>=60) then
            localSoundTimes[k]=GetTime()
            if guildKey then localGuildSoundTimes[guildKey]=GetTime() end
            ForeverKoS.PlaySightingSound()
        end
    end
    if not test then
        local k=key(name)
        if k and announced[k] and GetTime()-announced[k]<60 then return end
        local guildKey=rule and rule.kind=="guild" and string.lower(rule.name)
        if guildKey and announcedGuilds[guildKey] and GetTime()-announcedGuilds[guildKey]<60 then return end
        if k then announced[k]=GetTime() end
        if guildKey then announcedGuilds[guildKey]=GetTime() end
    end
    local location = ""
    if sighting then
        local link=sighting.map~=0 and ForeverKoS.LinkForPosition and ForeverKoS.LinkForPosition(sighting.map,sighting.x,sighting.y)
        location=link and (" — " .. link) or " — location unavailable"
    elseif ForeverKoS.MakeSpotLink then
        local ok, link = pcall(ForeverKoS.MakeSpotLink)
        location = ok and link and (" — " .. link) or " — location unavailable"
    end
    level=level or (sighting and sighting.level)
    local levelText=level and (level==-1 and "Level ??" or ("Level " .. level))
    if levelText then reason=levelText .. (reason~="" and (" — " .. reason) or "") end
    say((test and "TEST: " or "Spotted: ") .. ForeverKoS.ClassColoredName(name,classToken or (sighting and sighting.classToken))
        .. " spotted by " .. displayName(sighting and sighting.spotter or me or unitName("player") or "you")
        .. (reason ~= "" and (" — " .. clean(reason)) or "") .. location
        .. ((not sighting or key(sighting.spotter)==key(me)) and (" " .. muteLink(name)) or ""))
    if db and db.sound ~= false and (test or not localOnly) then ForeverKoS.PlaySightingSound() end
    local wa = ForeverAuras or WeakAuras
    local zone=sighting and ForeverKoS.SightingZone and ForeverKoS.SightingZone(sighting) or GetZoneText() or ""
    if wa and wa.ScanEvents then wa.ScanEvents("FOREVER_KOS_SPOTTED", name, reason, zone,
        sighting and sighting.spotter or me,level) end
end
function ForeverKoS.NotifyGuildSighting(sighting)
    if not db or db.enabled==false then return end
    local r=ForeverKoS.MatchRecord(sighting.name,sighting.guildName)
    if r and not r.deleted then alert(sighting.name,ForeverKoS.MatchReason(r),false,sighting,r) end
end
local function check(unit)
    local function explain(message)
        if debugEnabled then
            local tag=unit .. ": " .. message
            if not debugSeen[tag] or GetTime()-debugSeen[tag]>=10 then
                debugSeen[tag]=GetTime();say("DEBUG " .. tag)
            end
        end
    end
    if not db then explain("No active guild list.");return end
    if not UnitExists(unit) then explain("No unit available.");return end
    if not UnitIsPlayer(unit) then explain("Unit is not a player.");return end
    local faction, own = UnitFactionGroup(unit), UnitFactionGroup("player")
    if not faction or not own then explain("Faction unavailable.");return end
    if faction == own then explain("Same faction.");return end
    local name = unitName(unit)
    local k = key(name)
    local enemyGuild
    if ForeverKoS.NormalizeGuildName then
        local ok,value=pcall(function() return ForeverKoS.NormalizeGuildName(GetGuildInfo(unit)) end)
        if ok then enemyGuild=value end
    end
    local r = ForeverKoS.MatchRecord(name,enemyGuild)
    if not name then explain("Player name unavailable.");return end
    if not r or r.deleted then explain("Not on this list: " .. name);return end
    if ForeverKoS.IsSightingMuted(name) then explain("Your sightings of this player are muted.");return end
    if seen[k] and GetTime()-seen[k]<60 then explain("Sighting cooldown: " .. math.ceil(60-(GetTime()-seen[k])) .. "s");return end
    explain("Matched " .. name .. "; recording and sending sighting.")
    seen[k] = GetTime()
    local level
    if UnitLevel then
        local ok,value=pcall(UnitLevel,unit)
        if ok and type(value)=="number" and (value==-1 or (value>=1 and value<=1000 and value==math.floor(value))) then level=value end
    end
    local classToken
    if UnitClass then
        local ok,_,token=pcall(UnitClass,unit)
        if ok and (not issecretvalue or not issecretvalue(token)) then classToken=ForeverKoS.ValidClassToken(token) end
    end
    if ForeverKoS.RecordSighting then ForeverKoS.RecordSighting(name,enemyGuild,level,classToken) end
    if db.enabled ~= false then alert(name, ForeverKoS.MatchReason(r), false,nil,r,level,classToken) end
end
local function guardedCheck(unit)
    if ForeverKoS.CheckPersonal then pcall(ForeverKoS.CheckPersonal,unit) end
    -- A restricted/secret unit value must never break the rest of the addon.
    local ok,err=pcall(check, unit)
    if not ok and debugEnabled then
        local tag=tostring(err)
        if not debugSeen[tag] or GetTime()-debugSeen[tag]>=10 then debugSeen[tag]=GetTime();say("DEBUG error: " .. tag) end
    end
end
-- Small UI interface; all changes still go through the same permission checks.
function ForeverKoS.GetState()
    local rows = {}
    if db then
        for _, r in pairs(db.records) do
            if not r.deleted then rows[#rows+1] = {name=r.name, reason=r.reason, editor=r.editor,
                sighting=ForeverKoS.GetSighting and ForeverKoS.GetSighting(r.name)} end
        end
    end
    table.sort(rows, function(a,b) return a.name < b.name end)
    return rows, db ~= nil and permitted(me), guild or "No guild", db and db.sound ~= false, db and db.enabled ~= false
end
function ForeverKoS.Settings()
    ForeverKoSDB.ui = ForeverKoSDB.ui or {angle=220}
    return ForeverKoSDB.ui
end
function ForeverKoS.GetRankLabel()
    local guildName,rankName=GetGuildInfo("player")
    if not guildName then return "Not in a guild" end
    return "Rank: " .. clean(rankName or "Loading...")
end
function ForeverKoS.MatchRecord(name)
    local k=key(name);local r=db and k and db.records[k]
    return r and not r.deleted and r or nil
end
function ForeverKoS.MatchReason(r) return r.reason end
function ForeverKoS.CanEditShared() return db~=nil and permitted(me) end
function ForeverKoS.SharedAccessLabel(name)
    if isNamedAdmin(name) then return "Addon administrator" end
    if isOfficer(name) then return "Officer" end
    return permitted(name) and "Granted editor" or "Member"
end
function ForeverKoS.QueuePresence(message) if db then enqueue(message) end end
function ForeverKoS.IsCurrentGuildMember(name) local k=key(name);return k~=nil and roster[k]~=nil end
function ForeverKoS.QueueGuildTarget(message,target) enqueue(message,target and "WHISPER" or "GUILD",target) end
function ForeverKoS.SightingContext() return db, me end
function ForeverKoS.NameKey(name) return key(name) end
function ForeverKoS.NormalizeName(name) return full(name) end
function ForeverKoS.QueueSighting(message, target)
    if GetGuildInfo("player") then enqueue(message, target and "WHISPER" or "GUILD", target) end
end
function ForeverKoS.Edit(name, reason, deleted) edit(name, reason, deleted) end
function ForeverKoS.EditSharedCharacter(name,reason) return edit(name,reason,false) end
function ForeverKoS.EditSharedCharacterRecord(name,reason,deleted) return edit(name,reason,deleted) end
function ForeverKoS.AddTarget(reason)
    if not UnitIsPlayer("target") then say("Target a player first."); return end
    edit(unitName("target"), reason or "", false)
end
function ForeverKoS.Test() alert("Example", "Test alert", true) end
function ForeverKoS.Sync() request() end
function ForeverKoS.SetSound(value) if db then db.sound = value end end
function ForeverKoS.SetAlerts(value) if db then db.enabled = value end end
SLASH_FOREVERKOS1 = "/kos"
SlashCmdList.FOREVERKOS = function(input)
    local command, rest = input:match("^(%S*)%s*(.-)$")
    command = string.lower(command or "")
    if command == "" or command == "ui" then
        if ForeverKoS.ToggleUI then ForeverKoS.ToggleUI() end
    elseif command == "add" or command == "remove" then
        local name, reason, problem = parseNameReason(rest)
        if problem then say(problem); return end
        if not name or name == "target" then
            if not UnitIsPlayer("target") then say("Target a player first."); return end
            name = unitName("target")
        end
        edit(name, reason or "", command == "remove")
    elseif command == "debug" then
        debugEnabled=rest~="off";debugSeen={};say("Detection diagnostics " .. (debugEnabled and "on. Hover the enemy and copy the DEBUG line." or "off."))
    elseif command == "sync" then request(); say("Requested cached list from online guild members (30-second cooldown).")
    elseif command == "publish" then publish(); say("Publish requested; officer permission is required.")
    elseif command == "test" then alert("Example", "Test alert", true)
    elseif command == "sound" and db then db.sound = rest ~= "off"; say("Sound " .. (db.sound and "on" or "off"))
    elseif command == "alerts" and db then db.enabled = rest ~= "off"; say("Alerts " .. (db.enabled and "on" or "off"))
    elseif command == "list" and db then
        local names = {}
        for _, r in pairs(db.records) do if not r.deleted then names[#names+1] = displayName(r.name) .. " — " .. r.reason .. " (" .. displayName(r.editor) .. ")" end end
        table.sort(names)
        say(#names .. " active entries.")
        for _, n in ipairs(names) do say(clean(n)) end
    elseif command == "accessdebug" then
        accessDebug=rest~="off"
        say("Access diagnostics " .. (accessDebug and "on. Ask the officer to grant access again; copy ACCESS lines." or "off."))
        if accessDebug then
            local n,r=UnitFullName("player")
            accessTrace("UnitFullName=[" .. tostring(n) .. "]; surname/realm=[" .. tostring(r) .. "]; identity=[" .. tostring(me) .. "]")
            accessTrace("Guild roster rows=" .. tostring(GetNumGuildMembers()))
            local matches=0
            for i=1,GetNumGuildMembers() do
                local name,rankName,rank=GetGuildRosterInfo(i)
                if key(name)==key(me) or (name and name:lower():find("oven",1,true)) or i<=3 then
                    if matches<8 then
                        accessTrace("Row " .. i .. ": name=[" .. tostring(name) .. "]; key=[" .. tostring(key(name))
                            .. "]; rank=[" .. tostring(rankName) .. "]; index=" .. tostring(rank))
                        matches=matches+1
                    end
                end
            end
        end
    elseif command == "status" then
        say("Addon version: " .. ((C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("InTheBinKoS","Version")) or (GetAddOnMetadata and GetAddOnMetadata("InTheBinKoS","Version")) or "0.6.5"))
        say("Guild: " .. (guild or "none") .. "; editing: " .. (permitted(me) and "allowed" or "unavailable") .. "; queued messages: " .. #queue)
        local order=rankOrder(me);local flags=rankFlags(order)
        say("Permissions: native officer=" .. tostring(nativeOfficer()) .. "; roster rank=" .. tostring(roster[key(me)])
            .. "; rank order=" .. tostring(order) .. "; officer-chat speak=" .. tostring(flags and flags[4]))
    else
        say("/kos add [Name|target] [reason] (quote names with spaces); /kos remove [Name|target]; /kos list; /kos sync; /kos publish; /kos test; /kos status; /kos sound on|off; /kos alerts on|off; /kos backup (officers)")
    end
end
frame:SetScript("OnEvent", function(_, event, ...)
    if event=="CHAT_MSG_SYSTEM" then ForeverKoS.HandleOfflineSystemMessage(...);return end
    if event == "ADDON_LOADED" then
        if ... ~= "InTheBinKoS" and ... ~= "ForeverKoS" then return end
        ForeverKoSDB = ForeverKoSDB or {guilds={}}
        ForeverKoSDB.guilds = ForeverKoSDB.guilds or {}
        if C_ChatInfo then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX);C_ChatInfo.RegisterAddonMessagePrefix(LEGACY_PREFIX) end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_GUILD_UPDATE" or event == "GUILD_ROSTER_UPDATE" or event == "GUILD_RANKS_UPDATE" then
        rebuild()
        if event ~= "GUILD_ROSTER_UPDATE" and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        request()
        if ForeverKoS.PresenceChanged then ForeverKoS.PresenceChanged() end
        if ForeverKoS.PvPStatsGuildChanged then ForeverKoS.PvPStatsGuildChanged() end
    elseif event == "CHAT_MSG_ADDON" then receive(...)
    elseif event == "NAME_PLATE_UNIT_ADDED" then guardedCheck(...)
    elseif event == "PLAYER_TARGET_CHANGED" then guardedCheck("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then guardedCheck("mouseover") end
end)
frame:SetScript("OnUpdate", function(_, delta)
    elapsed, refresh = elapsed + delta, refresh + delta
    if ForeverKoS.PresenceTick then ForeverKoS.PresenceTick(delta) end
    if ForeverKoS.PvPStatsTick then pcall(ForeverKoS.PvPStatsTick,delta) end
    if elapsed >= 0.2 then
        elapsed = 0
        -- Mouseover identity can become readable after the initial event. Retry
        -- while it exists; the per-enemy cooldown prevents duplicate reports.
        if UnitExists("mouseover") then guardedCheck("mouseover") end
        local item = nextMessage()
        if item and db and C_ChatInfo then
            local opcode=item[1]:sub(1,2)
            local officerOnly=opcode=="G\t" or opcode=="g\t" or opcode=="D\t" or opcode=="d\t" or opcode=="B\t" or opcode=="b\t"
            -- Recheck permissions at send time in case an officer was demoted.
            local cacheReply=item[2]=="WHISPER" and (item[1]:sub(1,2)=="C\t" or item[1]:sub(1,2)=="H\t" or item[1]:sub(1,2)=="U\t" or item[1]:sub(1,2)=="g\t" or item[1]:sub(1,2)=="d\t")
            if (not officerOnly or isOfficer(me)) and (item[1] == "Q" or item[1]=="P" or item[1]=="l" or item[1]:sub(1,2)=="K\t" or item[1]:sub(1,2)=="L\t" or item[1]:sub(1,2)=="W\t" or item[1]:sub(1,2)=="N\t" or item[1]:sub(1,2)=="V\t" or item[1]:sub(1,2)=="J\t" or item[1]:sub(1,2)=="I\t" or item[1]:sub(1,2) == "S\t" or (cacheReply and ((item[1]:sub(1,2)~="g\t" and item[1]:sub(1,2)~="d\t") or isOfficer(me))) or permitted(me)) then
                if item[2]=="WHISPER"then
                    local stamp=GetTime();for target,sentAt in pairs(recentWhispers)do if stamp-sentAt>20 then recentWhispers[target]=nil end end
                    recentWhispers[key(item[3])]=stamp
                end
                -- The client may refuse restricted transport or drop a message.
                -- Retry bounded durable messages; periodic sync reconciles later.
                local ok,result=pcall(C_ChatInfo.SendAddonMessage,item[7] or PREFIX,item[1],item[2],item[3])
                local successCode=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
                local failed=not ok or result==false or (successCode~=nil and result~=nil and result~=true and result~=successCode)
                if not failed and item[1]=="Q" then lastRequest=GetTime() end
                if failed and item[4]~=0 and item[8]<3 then
                    item[8]=item[8]+1;queue[#queue+1]=item;queuedMessages[item[6]]=item
                end
                if debugEnabled and not failed and item[1]:sub(1,2)=="S\t" then say("DEBUG sighting handed to guild transport; queued messages remaining: " .. #queue) end
            end
        end
    end
    if refresh >= 300 then
        refresh = 0
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        request()
    end
end)
for _, e in ipairs({"CHAT_MSG_SYSTEM", "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "GUILD_RANKS_UPDATE", "CHAT_MSG_ADDON", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT"}) do frame:RegisterEvent(e) end
