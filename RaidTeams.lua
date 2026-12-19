-- Local raid roster tools. No addon messages; the normal game invite APIs are used.
local api=ForeverKoS
local raid={};InTheBinKoSRaid=raid
local pending,statuses={},{}
local session,notice=nil,"Paste an OXM roster and save a team."
local function now()return GetTime()end
local function key(name)return api.NameKey(name)end
local function me()return api.UnitCharacterName("player")end
local function scope()
 local db=api.SightingContext()
 return db or (GetGuildInfo("player")or"No guild")
end
local function scopeName()return (GetGuildInfo("player")or"No guild")..":"..(me()or"Unknown")end
function raid.Allowed()
 local name=key(me())
 return name=="decessuss reaper"or name=="decbank reaper"or api.CanAdminGuildAccess()==true
end
local function saved()
 if type(InTheBinKoSRaidDB)~="table"then InTheBinKoSRaidDB={}end
 local id=scopeName();InTheBinKoSRaidDB[id]=InTheBinKoSRaidDB[id]or{teams={}}
 return InTheBinKoSRaidDB[id]
end
local function update(message)
 if message then notice=message end
 if InTheBinKoSRaidUI and InTheBinKoSRaidUI.Refresh then InTheBinKoSRaidUI.Refresh()end
end
function raid.Parse(text)
 if type(text)~="string"or #text>16000 then return nil,"Paste up to 40 player names, one per line."end
 local result,seen={},{}
 for line in (text.."\n"):gmatch("([^\n]*)\n")do
  line=line:gsub("\r$",""):match("^%s*(.-)%s*$"):gsub(" +"," ")
  if line~=""then
   local name=api.NormalizeName(line)
   if not name or line:find("[%c|]")then return nil,"Invalid player name: "..line:gsub("[%c|]"," "):sub(1,60)end
   local k=key(name)
   if not seen[k]then seen[k]=true;result[#result+1]=name end
  end
 end
 if #result==0 or #result>40 then return nil,"A team must contain 1 to 40 unique players."end
 return result
end
function raid.Save(name,text,master,enabled)
 if not raid.Allowed()then return false,"Officer access is required."end
 if session then return false,"Stop invites before editing a team."end
 name=type(name)=="string"and name:match("^%s*(.-)%s*$")or""
 if name==""or #name>50 or name:find("[%c|]")then return false,"Enter a team name (up to 50 characters)."end
 local names,problem=raid.Parse(text);if not names then return false,problem end
 local selected
 for _,n in ipairs(names)do if key(n)==key(master)then selected=n end end
 if enabled and not selected then return false,"Choose a Master Looter from this roster."end
 local d=saved();d.teams[name]={name=name,names=names,master=selected,loot=not not enabled};d.selected=name
 update("Saved "..name.." / "..#names.." players.");return true
end
function raid.Teams()
 if not raid.Allowed()then return {}end
 local result={};for name in pairs(saved().teams)do result[#result+1]=name end;table.sort(result);return result
end
function raid.Team(name)
 if not raid.Allowed()then return end
 local d=saved();return d.teams[name or d.selected]
end
local function grouped()return IsInGroup and IsInGroup()or(GetNumGroupMembers and GetNumGroupMembers()>0)end
local function inRaid()return IsInRaid and IsInRaid()end
local function count()return GetNumGroupMembers and GetNumGroupMembers()or 0 end
local function leader()return not grouped()or(UnitIsGroupLeader and UnitIsGroupLeader("player"))end
local function canInvite()return leader()or(inRaid()and UnitIsGroupAssistant and UnitIsGroupAssistant("player"))end
local function groupNames()
 local result={};local mine=me();if mine then result[key(mine)]=mine end
 if inRaid()then
  for i=1,count()do local n=api.UnitCharacterName("raid"..i);if n then result[key(n)]=n end end
 else
  for i=1,GetNumSubgroupMembers and GetNumSubgroupMembers()or math.max(0,count()-1)do
   local n=api.UnitCharacterName("party"..i);if n then result[key(n)]=n end
  end
 end
 return result
end
local function onlineNames()
 local result={}
 for i=1,GetNumGuildMembers and GetNumGuildMembers()or 0 do
  local n,_,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
  if n and online~=nil then result[key(n)]=online==true or online==1 end
 end
 return result
end
function raid.Stop(message)
 session=nil;update(message or"Invites stopped.")
end
function raid.Running()return session~=nil end
function raid.NeedsConversion()return session and session.needsConversion==true end
function raid.Convert()
 local s=session
 if not s or not s.needsConversion then return false,"No raid conversion is pending."end
 if not raid.Allowed()or s.scope~=scope()then raid.Stop("Guild or permissions changed.");return false,raid.Notice()end
 if InCombatLockdown and InCombatLockdown()then return false,"Convert after combat."end
 if not leader()then return false,"Only the party leader can convert to raid."end
 if C_PartyInfo and C_PartyInfo.AllowedToDoPartyConversion and not C_PartyInfo.AllowedToDoPartyConversion(true)then return false,"The game does not currently allow raid conversion."end
 local convert=C_PartyInfo and C_PartyInfo.ConvertToRaid or ConvertToRaid
 if type(convert)~="function"then return false,"Raid conversion API is unavailable."end
 s.needsConversion=false;s.converting=now()
 local ok,result=pcall(convert)
 if not ok or result==false then s.needsConversion=true;s.converting=nil;update("Raid conversion was refused. Check game messages.");return false,raid.Notice()end
 if session~=s then return false,raid.Notice()end
 update("Raid conversion requested. Accept any game confirmation.")
 return true
end
function raid.Notice()return notice end
function raid.Status(name)
 local k=key(name);local group=groupNames()
 if group[k]then return k==key(me())and"You"or"In raid / party"end
 if pending[k]and pending[k]>now()then return "Invite pending"end
 if onlineNames()[k]==false then return "Offline"end
 return statuses[k]or"Not grouped"
end
local function call(fn,...)
 if type(fn)~="function"then return false,"Required game API is unavailable."end
 local ok,result=pcall(fn,...)
 if not ok or result==false then return false,"The client did not allow that action. Check game messages."end
 return true
end
function raid.Start(team,fromClick)
 if not raid.Allowed()then return false,"Officer access is required."end
 if session then raid.Stop();return true end
 if not team or type(team.names)~="table"then return false,"Save a roster first."end
 if InCombatLockdown and InCombatLockdown()then return false,"Start invites after combat."end
 if not canInvite()then return false,"You need group leader or raid assistant permission."end
 if team.loot and not leader()then return false,"Only the group leader can assign Master Looter."end
 if grouped()and not inRaid()and not leader()then return false,"The party leader must convert the group to a raid."end
 local names={};for i,n in ipairs(team.names)do names[i]=n end
 session={names=names,master=team.master,loot=team.loot,index=1,scope=scope(),started=now(),last=-100,lootDone=not team.loot,wasGrouped=grouped()}
 statuses={};update("Inviting "..team.name.."...");raid.Tick();if fromClick and raid.NeedsConversion()then return raid.Convert()end;return true
end
function raid.Tick()
 local s=session;if not s then return end
 if not raid.Allowed()or s.scope~=scope()then raid.Stop("Invites stopped: guild or permissions changed.");return end
 if not canInvite()then raid.Stop("Invites stopped: group invite permission was lost.");return end
 if now()-s.started>300 then raid.Stop("Invite session ended. Click Invite Team again for missing players.");return end
 if InCombatLockdown and InCombatLockdown()then update("Invites paused during combat.");return end
 if s.wasGrouped and not grouped()then raid.Stop("Group disbanded. Invitations stopped.");return end
 if grouped()then s.wasGrouped=true end
 local group=groupNames()
 for k,expires in pairs(pending)do if group[k]or expires<=now()then pending[k]=nil;if not group[k]then statuses[k]="No response"end end end
 if grouped()and not inRaid()then
  if not leader()then raid.Stop("Only the party leader can convert to raid.");return end
  if not s.converting then
   s.needsConversion=true
   update("Click Convert & Continue to form the raid and resume invites.")
  elseif now()-s.converting>10 then
   s.converting=nil;s.needsConversion=true
   update("Raid conversion was not confirmed. Check game messages, then click Convert & Continue.")
  end
  return
 end
 s.needsConversion=false
 if s.loot and not s.lootDone then
  if not leader()then raid.Stop("Master Looter requires the group leader.");return end
  local master=s.master and group[key(s.master)]
  if s.lootRequested then
   local getter=C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
   if getter then
    local method,partyIndex,raidIndex=getter()
    local unit=raidIndex and("raid"..raidIndex)or(partyIndex==0 and"player"or partyIndex and("party"..partyIndex))
    local assigned=unit and api.UnitCharacterName(unit)
    if(method=="master"or method==2)and assigned and key(assigned)==key(s.master)then s.lootDone=true
    elseif now()-s.lootRequested>10 then raid.Stop("Master Looter was not confirmed. Check the raid loot settings.");return end
   else s.lootDone=true end
  elseif master and grouped()then
   local ok,problem
   if C_PartyInfo and C_PartyInfo.SetLootMethod then ok,problem=call(C_PartyInfo.SetLootMethod,Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2,master)
   else ok,problem=call(SetLootMethod,"master",master)end
   if not ok then raid.Stop(problem);return end
   if session~=s then return end
   s.lootRequested=now();update("Master Looter requested: "..master..".")
  end
 end
 if now()-s.last<.8 then return end
 if count()>=40 then raid.Stop("Raid is full. No more invitations sent.");return end
 local reserved=0;for k,expires in pairs(pending)do if expires>now()and not group[k]then reserved=reserved+1 end end
 if count()+reserved>=40 then update("Waiting for pending invitations before sending more...");return end
 -- While solo, issue one invite and wait for acceptance before converting.
 if not grouped()then for _,expires in pairs(pending)do if expires>now()then update("Waiting for the first player to accept...");return end end end
 local online=onlineNames()
 while s.index<=#s.names do
  local name=s.names[s.index];s.index=s.index+1;local k=key(name)
  if not group[k]and not(pending[k]and pending[k]>now())then
   if online[k]==false then statuses[k]="Offline"
   else
    pending[k]=now()+60;s.last=now()
    local ok,problem=call(C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit,name)
    if not ok then pending[k]=nil;raid.Stop(problem);return end
    if session~=s then pending[k]=nil;return end
    if pending[k]then update("Invited "..name..".")end;return
   end
  end
 end
 local waiting=false;for _,expires in pairs(pending)do if expires>now()then waiting=true end end
 if waiting then update("Invites sent. Waiting for responses...")
 elseif not s.lootDone then update("Waiting for "..(s.master or"Master Looter").." to join. Stop to leave loot unchanged.")
 else raid.Stop("Invite pass complete. Click Invite Team again for anyone still missing.")end
end
local function messageName(message,template)
 -- Restricted system messages cannot be inspected, even with string methods.
 if issecretvalue and(issecretvalue(message)or issecretvalue(template))then return end
 if type(message)~="string"or type(template)~="string"then return end
 local marker="\001";local format=template:gsub("%%1%$s",marker):gsub("%%s",marker)
 if not format:find(marker,1,true)then return end
 format=format:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1"):gsub(marker,"(.+)")
 local name=message:match("^"..format.."$")
 if name then return api.NormalizeName(name)end
end
function raid.HandleInviteResult(message)
 if issecretvalue and issecretvalue(message)then return false end
 for _,rule in ipairs({{ERR_DECLINE_GROUP_S,"Declined"},{ERR_ALREADY_IN_GROUP_S,"Already in another group"},{ERR_CHAT_PLAYER_NOT_FOUND_S,"Unavailable"}})do
  local name=messageName(message,rule[1]);local k=name and key(name)
  if k and pending[k]then
   pending[k]=nil;statuses[k]=rule[2]
   raid.Tick()
   if session and session.index>#session.names then
    local waiting=false;for _,expires in pairs(pending)do if expires>now()then waiting=true end end
    if not waiting and(session.lootDone or(session.master and key(session.master)==k))then raid.Stop("Invite pass ended.")end
   end
   update(name..": "..rule[2]..". You can invite them again with Invite Team.")
   return true
  end
 end
 return false
end
local event=CreateFrame("Frame")
event:RegisterEvent("PARTY_LOOT_METHOD_CHANGED");event:RegisterEvent("GROUP_ROSTER_UPDATE");event:RegisterEvent("PARTY_LEADER_CHANGED");event:RegisterEvent("PLAYER_GUILD_UPDATE")
event:RegisterEvent("ADDON_ACTION_FORBIDDEN");event:RegisterEvent("CHAT_MSG_SYSTEM");event:RegisterEvent("UI_INFO_MESSAGE")
event:SetScript("OnEvent",function(_,kind,addon,message)
 if kind=="CHAT_MSG_SYSTEM"then raid.HandleInviteResult(addon);return end
 if kind=="UI_INFO_MESSAGE"then raid.HandleInviteResult(message);return end
 if kind=="ADDON_ACTION_FORBIDDEN"and addon=="InTheBinKoS"and session then raid.Stop("The client blocked raid automation. No automatic retries.");return end
 if kind~="ADDON_ACTION_FORBIDDEN"then raid.Tick();update()end
end)
local elapsed=0
event:SetScript("OnUpdate",function(_,delta)elapsed=elapsed+delta;if elapsed>=.5 then elapsed=0;raid.Tick()end end)
