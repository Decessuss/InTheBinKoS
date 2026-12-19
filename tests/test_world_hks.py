from pathlib import Path
from lupa.lua51 import LuaRuntime
source=Path('WorldHKs.lua').read_text(encoding='utf-8-sig')
def client(name,value):
 r=LuaRuntime(unpack_returned_tuples=True)
 r.execute('''
player,stat=...;clock=100;stamp=1800000000;outgoing={};reads=0;combat=false;instance=false;skip=false
local db={records={},pvpLeaderboard={}};local originals={{name=player,wins=131,losses=4,blows=100,assists=31,topName="Enemy",topCount=3}}
ForeverKoSDB={};ForeverKoS={NameKey=function(n)return type(n)=="string"and n:lower()or nil end,
 SightingContext=function()return db,player end,NormalizeName=function(n)return n end,UnitCharacterName=function()return player end,
 IsCurrentGuildMember=function(n)return n=="Decessuss Reaper"or n=="Oven Baked"end,
 QueuePresence=function(p)outgoing[#outgoing+1]=p end,ReceivePvPStats=function(m)return m=="l"end,
 PvPStatsTick=function()end,RequestPvPLeaderboard=function()end,
 GetPvPStatsRows=function()return originals end,GetPersonalPvPRows=function()return {{wins=131}}end}
function GetTime()return clock end;function GetServerTime()return stamp end
function GetStatistic(id)assert(id==381);reads=reads+1;return stat,skip end
function InCombatLockdown()return combat end;function IsInInstance()return instance end
function dbForTest()return db end;function originalsForTest()return originals end
''',name,value)
 r.execute(source);return r
a=client('Decessuss Reaper','331');b=client('Oven Baked','450')
a.execute('''
local api=ForeverKoS
assert(api.GetWorldHKTotal(player)==331);assert(api.GetOwnTrackedPvPKills()==131)
assert(api.WorldPvPTotalsText():find("131",1,true)and api.WorldPvPTotalsText():find("331",1,true))
assert(api.GetWorldHKTotal("Oven Baked")==nil)
assert(api.ParseWorldHKStatistic("1,234")==1234)
assert(api.ParseWorldHKStatistic("1.234")==1234)
assert(api.ParseWorldHKStatistic("1.5")==nil and api.ParseWorldHKStatistic("--")==nil)
assert(api.ParseWorldHKStatistic(0)==0)
api.PvPStatsTick(5);assert(#outgoing==1 and outgoing[1]:find("W\\t381\\t",1,true)==1)
assert(originalsForTest()[1].worldHKs==nil);assert(api.GetPvPStatsRows("guild")[1].worldHKs==331)
stat="--";clock=106;stamp=stamp+6;assert(api.GetWorldHKTotal(player)==331)
stat=0;clock=112;stamp=stamp+6;assert(api.GetWorldHKTotal(player)==0)
stat="9";skip=true;clock=118;assert(api.GetWorldHKTotal(player)==0)
combat=true;skip=false;clock=124;local before=reads;assert(api.GetWorldHKTotal(player)==0 and reads==before)
combat=false;stat="331";clock=130;stamp=stamp+18;api.RequestPvPLeaderboard()
''')
packet=a.globals().outgoing[len(a.globals().outgoing)]
b.globals().ForeverKoS.ReceivePvPStats(packet,'Decessuss Reaper')
b.execute('''
local api=ForeverKoS
assert(api.GetWorldHKTotal("Decessuss Reaper")==331)
local old=dbForTest().worldHKs["decessuss reaper"].stamp
api.ReceivePvPStats("W\\t381\\t1\\t999","Decessuss Reaper");assert(api.GetWorldHKTotal("Decessuss Reaper")==331)
api.ReceivePvPStats("W\\t381\\t9999999999\\t999","Decessuss Reaper");assert(api.GetWorldHKTotal("Decessuss Reaper")==331)
api.ReceivePvPStats("W\\t381\\t1800000999\\t999","Stranger");assert(dbForTest().worldHKs.stranger==nil)
assert(api.ReceivePvPStats("l","Decessuss Reaper"));assert(api.GetWorldHKTotal(player)==450)
''')
# Tooltip's two separate labels and unknown-field hiding.
ns={};exec(compile(Path('tests/test_guild_tooltip.py').read_text(encoding='utf-8-sig'),'tooltip-test','exec'),ns)
r=ns['r'];r.execute('''
local prior=ForeverKoS.GetWorldHKTotal
ForeverKoS.GetWorldHKTotal=function(n)if n=="Oven Baked"then return 331 end end
GuildFrame={IsShown=function()return true end};setOwner({GetName=function()return "UIParent"end})
GameTooltip.scripts.OnTooltipCleared(GameTooltip);title="Oven Baked";local before=#lines;GameTooltip:Show()
assert(#lines==before+2)
assert(lines[before+1][1]=="PvP kills (tracked)"and lines[before+1][2]=="42")
assert(lines[before+2][1]=="World HKs"and lines[before+2][2]=="331")
GameTooltip:Show();assert(#lines==before+2)
''')
print('PASS: official 331 vs tracked 131, independent counters, new peer sync, zero/unknown/restricted statistics, timestamp validation, locale parsing, duplicate-free two-value tooltips and unchanged tracked summaries.')

# Exercise the actual core message dispatcher against both updated and older peers.
import ast
integration=Path('tests/test_modern_integration.py').read_text(encoding='utf-8-sig');tree=ast.parse(integration)
# Load only the client factory/helpers, not its test bodies.
ns={"__file__":str(Path('tests/test_modern_integration.py').resolve())}
for node in tree.body:
 if isinstance(node,(ast.Import,ast.ImportFrom,ast.FunctionDef)) or (isinstance(node,ast.Assign)and any(isinstance(t,ast.Name)and t.id in {"base","stage","oldtests","module","mock"}for t in node.targets)):
  exec(compile(ast.Module(body=[node],type_ignores=[]),'core-fixture','exec'),ns)
def native(name,updated):
 r=ns['client'](name,False)
 r.execute('ForeverKoS.EnsurePvPRecordEpoch=function()end;ForeverKoS.GetPersonalPvPRows=function()return {{name="Enemy",wins=131,losses=0,blows=100,assists=31}}end;function GetStatistic()return "331",false end;function InCombatLockdown()return false end;function IsInInstance()return false end')
 r.execute(Path('PvPStats.lua').read_text(encoding='utf-8-sig'))
 if updated:r.execute(source)
 return r
new=native('Alice',True);peer=native('Member',True);old=native('Listener',False)
new.globals().ForeverKoS.RequestPvPLeaderboard()
packets=ns['drain'](new)
assert any(message.startswith('W\t381\t')for _,message,_,_ in packets)
for target in [peer,old]:
 for prefix,message,channel,dest in packets:target.globals().coreFrame.OnEvent(target.globals().coreFrame,'CHAT_MSG_ADDON',prefix,message,channel,'Alice')
assert peer.globals().ForeverKoS.GetWorldHKTotal('Alice')[0]==331
for target in [peer,old]:target.execute('local d=ForeverKoS.SightingContext();assert(d.pvpLeaderboard.alice.wins==131)')
print('PASS: native dispatcher delivers official HKs to updated peers; unchanged peers still receive the original 131-kill summary.')

a.execute(Path('ModernBridge.lua').read_text(encoding='utf-8-sig'))
a.execute("""
local row=InTheBinKoSModernBridge.Rows("PvP","Guild")[1]
assert(row.zone=="131 wins"and row.age=="4 losses")
assert(row.spotter:find("331 World HKs",1,true))
""")
print('PASS: guild rows retain wins and losses with official HKs in the additional column.')

member=native('Member',True)
member.globals().ForeverKoS.RequestPvPLeaderboard()
member_packets=ns['drain'](member)
assert any(message.startswith('W\t381\t')for _,message,_,_ in member_packets)
print('PASS: ordinary guild members can transmit official World HK updates.')
