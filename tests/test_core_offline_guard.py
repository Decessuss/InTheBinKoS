from pathlib import Path
import ast
from lupa.lua51 import LuaRuntime
source=Path('Core.lua').read_text(encoding='utf-8-sig')
tree=ast.parse((Path('tests/test_kos.py')).read_text(encoding='utf-8-sig'));mock=next(ast.literal_eval(n.value)for n in tree.body if isinstance(n,ast.Assign)and any(isinstance(t,ast.Name)and t.id=='mock'for t in n.targets))
r=LuaRuntime(unpack_returned_tuples=True);r.execute(mock,'Alice')
r.execute('''
onlineFlags={Alice=true,Bob=true,Member=true,Listener=true}
local old=GetGuildRosterInfo
function GetGuildRosterInfo(i)local n,r,k=old(i);return n,r,k,nil,nil,nil,nil,nil,onlineFlags[n]end
ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%s' is currently playing."
ERR_FRIEND_OFFLINE_S="%s has gone offline."
''')
r.execute(source);r.execute('core=testFrame;core.OnEvent(core,"ADDON_LOADED","InTheBinKoS");core.OnEvent(core,"PLAYER_LOGIN");for i=1,300 do core.OnUpdate(core,.21)end;outgoing={}')
r.execute('''
local api=ForeverKoS
-- Unknown/offline flags cannot queue a direct reply.
onlineFlags.Member=nil
api.QueueGuildTarget("C\\t1\\tAlice\\t0\\tEnemy\\tNote","Member")
core.OnUpdate(core,.21);assert(#outgoing==0)
onlineFlags.Member=true
for i=1,30 do api.QueueGuildTarget("C\\t"..i.."\\tAlice\\t0\\tEnemy "..i.."\\tNote","Member")end
api.QueueGuildTarget("C\\t99\\tAlice\\t0\\tOther\\tNote","Listener")
core.OnEvent(core,"CHAT_MSG_SYSTEM","Member has gone offline.")
for i=1,100 do core.OnUpdate(core,.21)end
assert(#outgoing==1 and outgoing[1][4]=="Listener")
-- Errors for an earlier recipient are still acted on after a later send.
now=200;outgoing={}
api.QueueGuildTarget("C\\t1\\tAlice\\t0\\tOne\\tNote","Member");core.OnUpdate(core,.21)
api.QueueGuildTarget("C\\t1\\tAlice\\t0\\tTwo\\tNote","Listener");core.OnUpdate(core,.21)
assert(#outgoing==2)
now=212;core.OnEvent(core,"CHAT_MSG_SYSTEM","No player named 'Member' is currently playing.")
api.QueueGuildTarget("C\\t2\\tAlice\\t0\\tThree\\tNote","Member");core.OnUpdate(core,.21)
assert(#outgoing==2)
-- Positional localized format and the same full first/last name survive parsing.
now=280;members[#members+1]={"Chain Ske",2};onlineFlags["Chain Ske"]=true
core.OnEvent(core,"GUILD_ROSTER_UPDATE")
api.QueueGuildTarget("C\\t3\\tAlice\\t0\\tEnemy\\tNote","Chain Ske");core.OnUpdate(core,.21)
local before=#outgoing;ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%1$s' is currently playing."
core.OnEvent(core,"CHAT_MSG_SYSTEM","No player named 'Chain Ske' is currently playing.")
api.QueueGuildTarget("C\\t4\\tAlice\\t0\\tEnemy\\tNote","Chain Ske");for i=1,10 do core.OnUpdate(core,.21)end
for i=before+1,#outgoing do assert(outgoing[i][4]~="Chain Ske")end
-- Other guild traffic remains available; unrelated failures do not blacklist peers.
api.HandleOfflineSystemMessage("No player named 'Stranger' is currently playing.")
api.QueuePresence("V\\t0.6.5");core.OnUpdate(core,.21)
assert(outgoing[#outgoing][3]=="GUILD")
''')
print('PASS: unknown-online suppression, proactive offline cancellation, per-recipient delayed failures, full surnames/positional formats, backoff and uninterrupted guild traffic.')
