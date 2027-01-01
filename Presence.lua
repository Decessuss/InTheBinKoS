-- Session-only guild addon discovery. Presence never confers edit permissions.
local api=ForeverKoS
local scope,users,lastAnnounce,lastQuery=nil,{},-1000,-1000
local elapsed,mode=0,false
local editorsOnly=false
local updateNotified=false
local loginQueried=false
local lastVersionReply=-1000
local function context()
    local db,me=api.SightingContext()
    if db~=scope then scope=db;users={};lastAnnounce=-1000;lastQuery=-1000 end
    return db,me
end
local function version()
    local query=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local value=query and query("InTheBinKoS","Version") or "0.5.8"
    return type(value)=="string" and value:match("^%d+%.%d+%.%d+[%w%.%-]*$") and value or "0.5.8"
end
local function newerRelease(remote,installed)
    -- Compare numeric components: 0.5.10 is newer than 0.5.9.
    -- Do not suggest moving from a stable release to a prerelease.
    local a,b,c=remote:match("^(%d+)%.(%d+)%.(%d+)$")
    local x,y,z,suffix=installed:match("^(%d+)%.(%d+)%.(%d+)(.*)$")
    if not a or not x then return false end
    a,b,c,x,y,z=tonumber(a),tonumber(b),tonumber(c),tonumber(x),tonumber(y),tonumber(z)
    if a~=x then return a>x end
    if b~=y then return b>y end
    if c~=z then return c>z end
    return suffix~=""
end
local function announce(force)
    local db,me=context();if not db or not me or (not force and GetTime()-lastAnnounce<30) then return end
    lastAnnounce=GetTime()
    users[api.NameKey(me)]={version=version(),stamp=GetTime()}
    api.QueuePresence("V\t" .. version())
end
function api.PresenceChanged()
    announce()
    -- Runs on login, or the first roster update if guild data was not ready.
    local db,me=context()
    if db and me and not loginQueried then
        loginQueried=true
        api.QueuePresence("P")
    end
end
function api.PresenceTick(delta)
    elapsed=elapsed+delta
    if elapsed>=300 then elapsed=0;announce() end
end
function api.ReceivePresence(message,sender,channel)
    if message=="P" then
        if GetTime()-lastVersionReply>=30 then
            lastVersionReply=GetTime();announce(true)
        end
        return true
    end
    if message:sub(1,2)~="V\t" then return false end
    local value=message:match("^V\t(%d+%.%d+%.%d+[%w%.%-]*)$")
    if not value or #value>32 then return true end
    local db=context()
    local k=api.NameKey(sender)
    if db and k then
        users[k]={version=value,stamp=GetTime()}
        local installed=version()
        if not updateNotified and newerRelease(value,installed) then
            updateNotified=true
            print("|cffffb45b<in the bin> KoS List:|r Update available: " .. value .. " detected from a guild member"
                .. " (you have " .. installed .. "). Update <in the bin> KoS List through CurseForge or WowUp.")
        end
    end
    return true
end
function api.RequestAddonUsers()
    if not api.CanAdminGuildAccess() then return end
    local db=context();if not db or GetTime()-lastQuery<30 then return end
    lastQuery=GetTime()
    announce();api.QueuePresence("P")
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
end
function api.GetAddonUsers()
    if not api.CanAdminGuildAccess() then return {} end
    local db,me=context();if not db then return {} end
    local rows={}
    for i=1,GetNumGuildMembers() do
        local name,rank,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
        name=api.NormalizeName(name)
        if name and (editorsOnly or online==true or online==1 or api.NameKey(name)==api.NameKey(me)) then
            local info=users[api.NameKey(name)]
            if api.NameKey(name)==api.NameKey(me) then info={version=version(),stamp=GetTime()} end
            local detected=info and GetTime()-info.stamp<=660
            local a,b,c;if detected then a,b,c=info.version:match("^(%d+)%.(%d+)%.(%d+)")end
            local outdated=detected and a and (tonumber(a)*1000000+tonumber(b)*1000+tonumber(c)<7001)
            local access=api.SharedAccessLabel(name)
            if (editorsOnly and access~="Member") or (not editorsOnly and detected) then rows[#rows+1]={name=name,editor=name,version=detected and info.version or nil,
                reason="KoS editing: " .. (access~="Member" and ("YES — " .. access) or "NO"),
                detail=(detected and ("Addon " .. info.version) or "Addon not detected") .. ((online==true or online==1) and " — Online" or " — Offline"),
                delivery=api.GetGrantDelivery(name),
                presence=true,rank=rank,detected=not not detected,access=access,protocolOutdated=not not outdated} end
        end
    end
    table.sort(rows,function(a,b)
        if a.detected~=b.detected then return a.detected end
        return a.name<b.name
    end)
    return rows
end
function api.AccessFilterIsEditors() return editorsOnly end
function api.ToggleAccessFilter() editorsOnly=not editorsOnly end
function api.IsUsersMode()
    if mode and not api.CanAdminGuildAccess() then mode=false end
    return mode
end
function api.SetUsersMode(value)
    if value and not api.CanAdminGuildAccess() then
        print("|cffff5555<in the bin> KoS List:|r Officer access is not recognized. Run /kos status for permission diagnostics.")
    end
    mode=value and api.CanAdminGuildAccess() or false
    if mode then
        api.SetPersonalMode(false);api.SetGuildMode(false)
        api.RequestAddonUsers()
    end
end
local state=api.GetState
function api.GetState()
    if not api.IsUsersMode() then return state() end
    local _,_,guild,sound,alerts=state()
    return api.GetAddonUsers(),false,guild,sound,alerts
end

local slash=SlashCmdList.FOREVERKOS
SlashCmdList.FOREVERKOS=function(input)
    local command=input:match("^(%S*)")
    if command=="guild" or command=="personal" then api.SetUsersMode(false) end
    return slash(input)
end
