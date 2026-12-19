from pathlib import Path
import ast
from lupa.lua51 import LuaRuntime
base=Path(__file__).resolve().parents[1];stage=base
oldtests=base/'tests/test_kos.py'
module=ast.parse(oldtests.read_text(encoding='utf-8-sig'));mock=next(ast.literal_eval(node.value)for node in module.body if isinstance(node,ast.Assign)and any(isinstance(t,ast.Name)and t.id=='mock'for t in node.targets))
def client(name,modern):
 r=LuaRuntime(unpack_returned_tuples=True);r.execute(mock,name);r.execute("function GetServerTime()return 1800000000 end;local original=GetGuildRosterInfo;function GetGuildRosterInfo(i)local n,r,k=original(i);return n,r,k,nil,nil,nil,nil,nil,true end")
 if name=="Decbank Reaper":r.execute('members[#members+1]={"Decbank Reaper",2}')
 r.execute((stage/'Core.lua').read_text(encoding='utf-8-sig'))
 r.execute('coreFrame=testFrame;coreFrame.OnEvent(coreFrame,"ADDON_LOADED","InTheBinKoS");coreFrame.OnEvent(coreFrame,"PLAYER_LOGIN")')
 for file in ['Guilds.lua','Personal.lua','Requests.lua','Presence.lua']:
  r.execute((stage/file).read_text(encoding='utf-8-sig'))
 if modern:r.execute((stage/'ModernActions.lua').read_text(encoding='utf-8-sig'))
 return r
def drain(r):
 r.execute('for i=1,300 do coreFrame.OnUpdate(coreFrame,.21)end')
 result=[tuple(v[i]for i in range(1,5))for _,v in r.globals().outgoing.items()];r.execute('outgoing={}')
 return result
def deliver(a,b,sender):
 for p,m,c,t in drain(a):b.globals().coreFrame.OnEvent(b.globals().coreFrame,'CHAT_MSG_ADDON',p,m,c,sender)
a=client('Alice',True);m=client('Member',False)
drain(a);drain(m)
a.execute('''
local actions=InTheBinKoSModernActions
assert(actions.CanEdit("Guild List"))
assert(actions.Save("Guild List","Modern Enemy","Testing same protocol"))
assert(actions.Save("KoS Guilds","Enemy Guild","Guild reason"))
ForeverKoS.SetPersonalMode(true)
assert(actions.Save("Guild List","Mode Safe","Shared, not private"))
assert(ForeverKoS.IsPersonalMode())
assert(actions.Save("Personal List","Private Friend","Only for me"))
assert(ForeverKoSDB.personal.Alice.records["private friend"])
assert(not ForeverKoSDB.guilds.Guild.records["private friend"])
ForeverKoS.SetPersonalMode(false)
local options=actions.Options
options.sound=false;options.alerts=false;options.sameZone=true;options.autoFade=false;options.nearbyOpacity=35;options.tooltips=false
assert(ForeverKoSDB.guilds.Guild.sound==false and ForeverKoSDB.guilds.Guild.enabled==false)
assert(ForeverKoS.Settings().nearby.opacity==.35 and ForeverKoS.Settings().sightingSoundSameZoneOnly)
''')
deliver(a,m,'Alice')
m.execute('assert(ForeverKoS.MatchRecord("Modern Enemy").reason=="Testing same protocol");assert(ForeverKoS.MatchRecord("Mode Safe"));assert(not ForeverKoS.MatchRecord("Private Friend"))')
a.execute('assert(InTheBinKoSModernActions.Save("Requests","Requested Enemy","Review me"));local r=ForeverKoS.GetRequests()[1];assert(InTheBinKoSModernActions.Review(r,true))')
deliver(a,m,'Alice');m.execute('assert(ForeverKoS.MatchRecord("Requested Enemy"))')
a.execute('assert(InTheBinKoSModernActions.Access({name="Member",access="Member"}))')
deliver(a,m,'Alice');m.execute('assert(ForeverKoS.CanEditShared())')
a.execute('assert(InTheBinKoSModernActions.Save("Guild List","Renamed Enemy","Renamed",{name="Modern Enemy"}));assert(ForeverKoSDB.guilds.Guild.records["modern enemy"].deleted)')
deliver(a,m,'Alice');m.execute('assert(ForeverKoS.MatchRecord("Renamed Enemy"));assert(not ForeverKoS.MatchRecord("Modern Enemy"))')
b=client('Member',True);b.execute('assert(not InTheBinKoSModernActions.CanEdit("Guild List"));assert(not InTheBinKoSModernActions.Save("Guild List","Denied","No rights"))')
print('PASS: actual installed core APIs, private isolation, settings, request approval, member restrictions and shared edits received by an unchanged client.')
# UI harness uses the preview frame mock but runs the integrated interface/actions.
init=(base/'tests/modern_frame_mock.lua').read_text(encoding='utf-8')
ui=LuaRuntime(unpack_returned_tuples=True);ui.execute(init)
# Reuse the real core state through a separate UI-oriented bridge fixture.
ui.execute('''
local db={records={},guildTargets={},sightings={}}
local personal=false;local guild=false;local allowed=true
ForeverKoS.SightingContext=function()return db,"Alice"end
ForeverKoS.IsPersonalMode=function()return personal end;ForeverKoS.IsGuildMode=function()return guild end
ForeverKoS.SetPersonalMode=function(v)personal=v;guild=false end;ForeverKoS.SetGuildMode=function(v)guild=v end
ForeverKoS.CanEditShared=function()return allowed end;ForeverKoS.CanAdminGuildAccess=function()return allowed end
ForeverKoS.GetRankLabel=function()return "Rank: Ibis"end
ForeverKoS.UnitCharacterName=function()return "Alice"end
function GetGuildInfo()return "Guild"end
ForeverKoS.Settings=function()ForeverKoSDB.ui=ForeverKoSDB.ui or {};return ForeverKoSDB.ui end
ForeverKoS.NameKey=function(n)return type(n)=="string"and n:lower()or nil end;ForeverKoS.NormalizeName=function(n)return n end
ForeverKoS.NormalizeGuildName=function(n)return n end
ForeverKoS.Edit=function(n,reason,deleted)db.records[n:lower()]={name=n,reason=reason,deleted=deleted}end
ForeverKoS.GetRequests=function()return {}end;ForeverKoS.RequestAddonUsers=function()end
ForeverKoS.GetAddonUsers=function()return {}end;ForeverKoS.RequestPvPLeaderboard=function()end
ForeverKoS.Sync=function()end;ForeverKoS.ToggleNearby=function()end;ForeverKoS.ToggleUI=function()end
ForeverKoS.GetSighting=function()return nil end
ForeverKoS.GetPersonalPvPRows=function()return {{wins=131}}end
ForeverKoS.GetPvPStatsRows=function()return {}end
ForeverKoS.ReceivePvPStats=function()return false end
ForeverKoS.PvPStatsTick=function()end
ForeverKoS.QueuePresence=function()end
function GetTime()return 100 end;function GetServerTime()return 1800000000 end
function GetStatistic(id)assert(id==381);return "331",false end
''')
for name in ['WorldHKs.lua','ModernBridge.lua','ModernActions.lua','ModernRig.lua','RaidTeams.lua','RaidTeamsUI.lua','ModernUI.lua','ModernBoot.lua']:ui.execute((stage/name).read_text(encoding='utf-8-sig'))
ui.execute('''
ForeverKoS.ToggleUI()
for _,f in ipairs(frames)do if f.scripts.OnClick and f.scripts.OnUpdate and f~=InTheBinKoSModernModernUI then f.scripts.OnClick()end end
local function button(value)
 for _,f in ipairs(frames)do local l=rawget(f,"label");if l and l.text==value then return f end end
end
button("Add entry").scripts.OnClick()
local editor=InTheBinKoSModernModernUI.editor
editor.name:SetText("UI Enemy");editor.reason:SetText("Real action")
editor.save.scripts.OnClick()
assert(ForeverKoS.SightingContext().records["ui enemy"].reason=="Real action")
assert(not editor:IsShown())
button("Remove entry").scripts.OnClick()
assert(ForeverKoS.SightingContext().records["ui enemy"].deleted)
ForeverKoS.ShowSettings();assert(InTheBinKoSModernUI.State()=="Settings")
''')
print('PASS: integrated /kos entry point, actual add/save/remove button callbacks and Settings navigation.')


ui.execute("""
assert(InTheBinKoSModernUI.Navigate("Raid Teams"))
local fields={}
for _,f in ipairs(frames)do if f.kind=="EditBox"then fields[#fields+1]=f end end
-- Locate the raid team name and multiline paste field via their live callbacks.
local nameInput,pasteInput
for _,f in ipairs(fields)do
 if f:GetText()=="Raid Team"then nameInput=f end
 if f.scripts.OnTextChanged and f~=InTheBinKoSModernModernUI.editor.name and f.width==340 then pasteInput=f end
end
assert(nameInput and pasteInput)
assert(pasteInput.mouseEnabled and pasteInput.keyboardEnabled)
pasteInput.scripts.OnMouseDown();assert(pasteInput.focused,"Roster click did not focus input")
local scroll=pasteInput.parent;pasteInput:ClearFocus();scroll.scripts.OnMouseDown();assert(pasteInput.focused,"Blank viewport click did not focus input")
pasteInput:ClearFocus();scroll.parent.scripts.OnMouseDown();assert(pasteInput.focused,"Blank border click did not focus input")
nameInput:SetText("Test Team");pasteInput:SetText("Up Big\\nOven Baked\\nUp Big")
local save
for _,f in ipairs(frames)do if f.kind=="Button"and f.text=="Save Team"then save=f end end
assert(save);save.scripts.OnClick(save)
assert(#InTheBinKoSRaid.Team("Test Team").names==2)
InTheBinKoSModernUI.Navigate("PvP");assert(InTheBinKoSModernUI.Search("hidden")==false)
""")
print('PASS: Raid Teams navigation and actual save button imports full names without duplicates.')

ui.execute("""
InTheBinKoSModernUI.Navigate("Raid Teams")
local paste,bar
for _,f in ipairs(frames)do
 if f.kind=="EditBox"and f.width==340 then paste=f end
end
local area=paste.parent.parent
for _,f in ipairs(frames)do if f.kind=="Slider"and f.parent==area then bar=f end end
assert(bar)
local names={};for i=1,40 do names[i]="Roster Player "..i end
paste:SetText(table.concat(names,"\\n"));assert(bar:IsShown())
bar:SetValue(90);assert(paste.parent.verticalScroll==90)
paste:SetText("Single Player");assert(not bar:IsShown()and paste.parent.verticalScroll==0)
""")
print('PASS: modern scrollbar expands for a full roster and resets for a short roster.')

decbank=client('Decbank Reaper',True)
decbank.execute('assert(ForeverKoS.CanAdminGuildAccess());assert(ForeverKoS.CanEditShared());assert(InTheBinKoSModernActions.Save("Guild List","Admin Test","Decbank access"))')
print('PASS: Decbank has the named administrator permissions on the local client.')
