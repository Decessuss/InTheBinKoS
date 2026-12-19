from pathlib import Path
from lupa.lua51 import LuaRuntime
base=Path(__file__).resolve().parents[1]
r=LuaRuntime(unpack_returned_tuples=True)
r.execute('''
ERR_DECLINE_GROUP_S="%s declines your group invitation.";ERR_ALREADY_IN_GROUP_S="%s is already in a group.";ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%s' is currently playing.";clock=100;officer=true;player="Officer Name";grouped=false;israid=false;leader=true;assistant=false;size=0;combat=false
invites={};conversions=0;loots={};units={};members={};local db={}
ForeverKoS={NameKey=function(n)return type(n)=="string"and n:lower()or nil end,NormalizeName=function(n)if #n>100 or n:find("|",1,true)then return end;return n end,
 UnitCharacterName=function(u)return u=="player"and player or units[u]end,CanAdminGuildAccess=function()return officer end,SightingContext=function()return db,player end}
function GetTime()return clock end;function GetGuildInfo()return "Guild"end
function IsInGroup()return grouped end;function IsInRaid()return israid end
function GetNumGroupMembers()return size end;function GetNumSubgroupMembers()return math.max(0,size-1)end
function UnitIsGroupLeader()return leader end;function UnitIsGroupAssistant()return assistant end
function InCombatLockdown()return combat end
function GetNumGuildMembers()return #members end
function GetGuildRosterInfo(i)return members[i][1],nil,nil,nil,nil,nil,nil,nil,members[i][2]end
function CreateFrame()local f={};function f:RegisterEvent()end;function f:SetScript(k,v)self[k]=v end;engine=f;return f end
C_PartyInfo={InviteUnit=function(n)invites[#invites+1]=n end,ConvertToRaid=function()conversions=conversions+1;israid=true end,
 SetLootMethod=function(method,n)loots[#loots+1]={method,n};return true end,GetLootMethod=function()return lootMethod,nil,lootIndex end}
''')
r.execute((base/'RaidTeams.lua').read_text(encoding='utf-8-sig'))
r.execute('''
local raid=InTheBinKoSRaid
local parsed=raid.Parse("Up Big\\r\\n Oven Baked \\nUp Big\\n\\n");assert(#parsed==2 and parsed[2]=="Oven Baked")
assert(not raid.Parse("Bad|Name"));assert(not raid.Parse(""))
officer=false;assert(not raid.Allowed());player="Decbank Reaper";assert(raid.Allowed());player="Decbank Other";assert(not raid.Allowed());player="Decessuss Reaper";assert(raid.Allowed());player="Officer Name";officer=true
assert(not raid.Save("Raid","Up Big\\nOven Baked","Not Rostered",true))
assert(raid.Save("Raid","Up Big\\nOven Baked\\nOffline Player","Oven Baked",true))
members={{"Offline Player",false}}
assert(raid.Start(raid.Team()));assert(#invites==1 and invites[1]=="Up Big")
clock=101;raid.Tick();assert(#invites==1,"Solo queue did not wait")
grouped=true;size=2;units.party1="Up Big";units.raid1=player;units.raid2="Up Big"
clock=102;raid.Tick();assert(conversions==0 and raid.NeedsConversion());assert(raid.Convert());assert(conversions==1)
clock=103;raid.Tick();assert(#invites==2 and invites[2]=="Oven Baked");assert(#loots==0)
size=3;units.raid3="Oven Baked";clock=104;raid.Tick();assert(#loots==1 and loots[1][2]=="Oven Baked")
lootMethod=2;lootIndex=3;clock=105;raid.Tick();assert(not raid.Running());assert(raid.Status("Offline Player")=="Offline")
-- Repeat the one button: already grouped players and offline names are skipped.
assert(raid.Start(raid.Team()));assert(#invites==2);clock=106;raid.Tick();assert(not raid.Running())
-- Stop, permission loss, combat, pending dedupe, timeout and client rejection.
assert(raid.Save("Other","New Player",nil,false));combat=true;assert(not raid.Start(raid.Team()));combat=false
assert(raid.Start(raid.Team()));local sent=#invites;raid.Stop();assert(raid.Start(raid.Team()));assert(#invites==sent)
officer=false;raid.Tick();assert(not raid.Running());officer=true
clock=200;assert(raid.Start(raid.Team()));grouped=false;israid=false;size=0;clock=201;raid.Tick();assert(not raid.Running())
grouped=true;israid=true;size=3;leader=false;assistant=false;assert(not raid.Start(raid.Team()))
leader=true;clock=300;C_PartyInfo.InviteUnit=function()return false end
assert(raid.Start(raid.Team()));assert(not raid.Running())
C_PartyInfo.InviteUnit=function(n)invites[#invites+1]=n end;clock=400;assert(raid.Start(raid.Team()))
engine.OnEvent(engine,"ADDON_ACTION_FORBIDDEN","InTheBinKoS");assert(not raid.Running())
-- Conversion is attempted once, then times out instead of retrying forever.
clock=500;grouped=true;israid=false;C_PartyInfo.ConvertToRaid=function()conversions=conversions+1 end
assert(raid.Start(raid.Team()));assert(raid.NeedsConversion());assert(raid.Convert());local attempted=conversions
clock=501;raid.Tick();assert(conversions==attempted)
clock=512;raid.Tick();assert(raid.Running()and raid.NeedsConversion());raid.Stop()
clock=600;grouped=false;israid=false;size=0;members={};assert(raid.Save("Decline Test","Declining Player",nil,false))
assert(raid.Start(raid.Team()));local sent=#invites
engine.OnEvent(engine,"CHAT_MSG_SYSTEM","Declining Player declines your group invitation.")
assert(raid.Status("Declining Player")=="Declined"and not raid.Running())
clock=601;raid.Tick();assert(not raid.Running())
assert(raid.Start(raid.Team()));assert(#invites==sent+1,"Declined player remained pending")
engine.OnEvent(engine,"CHAT_MSG_SYSTEM","Somebody Else declines your group invitation.");assert(raid.Status("Declining Player")=="Invite pending")
raid.Stop();clock=700
C_PartyInfo.InviteUnit=function(name)invites[#invites+1]=name;engine.OnEvent(engine,"CHAT_MSG_SYSTEM",name.." declines your group invitation.")end
assert(raid.Start(raid.Team()));assert(raid.Status("Declining Player")=="Declined","Synchronous decline got stuck pending")
clock=701;raid.Tick();assert(not raid.Running())
assert(not raid.HandleInviteResult("Unrelated system message"))
''')
print('PASS: decline/reinvite, unrelated-message isolation, synchronous decline, full-name import/dedupe, officer-only access, solo acceptance, conversion, late Master Looter verification, repeat-click dedupe, offline skip, combat/permission/disband guards, client rejection and conversion timeout.')

r.execute("""
local raid=InTheBinKoSRaid
clock=800;grouped=false;israid=false;size=0
C_PartyInfo.InviteUnit=function(name)invites[#invites+1]=name end
assert(raid.Start(raid.Team()))
local restricted="Declining Player declines your group invitation."
function issecretvalue(value)return value==restricted end
assert(not raid.HandleInviteResult(restricted))
engine.OnEvent(engine,"CHAT_MSG_SYSTEM",restricted)
engine.OnEvent(engine,"UI_INFO_MESSAGE",123,restricted)
assert(raid.Status("Declining Player")=="Invite pending")
-- The same readable message still clears pending state on an unrestricted event.
issecretvalue=function()return false end
engine.OnEvent(engine,"CHAT_MSG_SYSTEM",restricted)
assert(raid.Status("Declining Player")=="Declined")
-- A restricted localized template must not be parsed either.
raid.Stop();clock=801;assert(raid.Start(raid.Team()))
issecretvalue=function(value)return value==ERR_DECLINE_GROUP_S end
assert(not raid.HandleInviteResult(restricted))
assert(raid.Status("Declining Player")=="Invite pending")
""")
print('PASS: restricted chat/info messages and templates are skipped without changing pending invites; readable declines still work.')
