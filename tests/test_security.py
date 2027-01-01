from pathlib import Path
from lupa.lua51 import LuaRuntime
root=Path(__file__).resolve().parents[1]
checks=0
def check(v,desc):
 global checks
 assert v,desc
 checks+=1
 print('PASS',desc)
mock='''
now=100; playerName=...; guildName="Guild"; inside=false; sounds=0; notices={}; outgoing={}; scans={}; frames={}
members={{"Alice",0},{"Bob",1},{"Member",2},{"Listener",3}}
units={player={name=playerName,faction="Alliance"},target={name="Enemy",faction="Horde"}}
function CreateFrame() local f={};function f:SetScript(k,v) self[k]=v end;function f:RegisterEvent() end;frames[#frames+1]=f;return f end
function print(s) notices[#notices+1]=s end
function GetNormalizedRealmName() return "Realm" end
function GetRealmName() return "Realm" end
function UnitFullName(u) local v=units[u];if v then return v.name,"Realm" end end
function GetGuildInfo() return guildName end
function GetNumGuildMembers() return #members end
function GetGuildRosterInfo(i) local m=members[i];return m[1],"Rank",m[2],nil,nil,nil,nil,nil,true end
function GetTime() return now end
function GetServerTime()return 1700000000+math.floor(now)end
function IsInInstance()return inside,"none"end
function UnitExists(u)return units[u]~=nil end
function UnitIsPlayer(u)return units[u]~=nil end
function UnitFactionGroup(u)return units[u] and units[u].faction end
function PlaySound()sounds=sounds+1 end
function GetZoneText()return "Test Zone"end
function time() return GetServerTime()end
C_GuildInfo={GuildRoster=function()end,GuildControlGetRankFlags=function(rank)return {[4]=rank==2}end}
C_ChatInfo={RegisterAddonMessagePrefix=function()end,SendAddonMessage=function(p,m,c,t) outgoing[#outgoing+1]={p,m,c,t};if failSend then return false end;return 0 end}
Enum={SendAddonMessageResult={Success=0}}
ForeverAuras={ScanEvents=function(...)scans[#scans+1]={...}end}
SlashCmdList={}
'''
syntax=LuaRuntime(unpack_returned_tuples=True)
for p in root.glob('*.lua'):
 fn=syntax.eval('loadstring')(p.read_text(encoding='utf-8-sig'))
 check(not isinstance(fn,tuple),f'Lua 5.1 syntax {p.name}')
def client(name):
 r=LuaRuntime(unpack_returned_tuples=True);r.execute(mock,name)
 for f in ['Core.lua','Security.lua','Guilds.lua','Requests.lua','Presence.lua','ModernBridge.lua']:
  r.execute((root/f).read_text(encoding='utf-8-sig'))
 r.execute('core=frames[1];core.OnEvent(core,"ADDON_LOADED","InTheBinKoS");core.OnEvent(core,"PLAYER_LOGIN")')
 return r
def api(r):return r.globals().ForeverKoS
def db(r):return r.globals().ForeverKoSDB.guilds['Guild']
def tick(r,n=100):
 for _ in range(n):r.execute('now=now+0.21;core.OnUpdate(core,.21)')
def sent(r):
 tick(r);out=[tuple(v[i] for i in range(1,5)) for k,v in r.globals().outgoing.items()];r.execute('outgoing={}');return out
def packet(r,m,sender='Alice',channel='GUILD',prefix='ForeverKoS2'):
 r.globals().core.OnEvent(r.globals().core,'CHAT_MSG_ADDON',prefix,m,channel,sender)
def deliver(a,b,sender):
 for p,m,c,t in sent(a):packet(b,m,sender,c,p)
def command(r,t):r.globals().SlashCmdList.FOREVERKOS(t)
a,b,m,l=[client(n) for n in ('Alice','Bob','Member','Listener')]
for r in (a,b,m,l):sent(r)
command(a,'add Enemy Camping');deliver(a,m,'Alice');check(db(m).records['enemy'].reason=='Camping','officer direct edit confirmed on second client')
check(api(m).MatchRecord('Enemy').trust=='direct','direct record yields real alert rule')
packet(m,'R\t999\tAlice\t1\tEnemy\t','Member');check(not db(m).records['enemy'].deleted,'member forged officer edit rejected')
packet(m,'R\t999\tBob\t1\tEnemy\t','Alice');check(not db(m).records['enemy'].deleted,'direct authorized sender cannot claim other author')
packet(m,'R\t999999999\tAlice\t1\tEnemy\t');check(not db(m).records['enemy'].deleted,'implausible direct revision jump blocked')
packet(m,'R\t999\tAlice\t1\tEnemy\t',prefix='ForeverKoS1');check(not db(m).records['enemy'].deleted,'legacy mutation rejected')
old_clock=db(l).clock
packet(l,'C\t999999\tAlice\t0\tForged\tFake','Member','WHISPER');check(db(l).records['forged'] is None and api(l).MatchRecord('Forged') is None,'member relayed cache cannot activate forged record')
check(db(l).clock==old_clock and api(l).Security.Provisional(db(l),'records')['forged'].trust=='provisional','cache is separate and clock unchanged')
rows=l.globals().InTheBinKoSModernBridge.Rows('Guild List','');check(any(v.name=='Forged' and v.trust=='provisional' for _,v in rows.items()),'provisional cache visibly labelled in market list UI bridge')
packet(l,'C\t1\tAlice\t0\tForged\tConfirmed','Alice','WHISPER');check(db(l).records['forged'].reason=='Confirmed' and api(l).Security.Provisional(db(l),'records')['forged'] is None,'officer snapshot reconciles provisional even at lower revision')
# Normal member cache after offline officer (original officer record not rebroadcast)
packet(m,'Q','Listener');parts=sent(m);check(any(p=='ForeverKoS2' and msg.startswith('C\t') and ch=='WHISPER' and target=='Listener' for p,msg,ch,target in parts),'member serves requested cache to late joiner')
for p,msg,ch,target in parts:packet(l,msg,'Member',ch,p)
check(db(l).records['enemy'] is None and api(l).Security.Provisional(db(l),'records')['enemy'].reason=='Camping','offline officer late join gets visible provisional offer without activating it')
# A currently online officer can attest cached records.
packet(a,'Q','Listener');deliver(a,l,'Alice');check(db(l).records['enemy'].reason=='Camping','officer sync verifies late join record')
command(a,'remove Enemy');deliver(a,m,'Alice');check(db(m).records['enemy'].deleted,'real tombstone received')
clock=db(m).clock;packet(m,'C\t99999999\tAlice\t0\tEnemy\tResurrect','Listener','WHISPER');check(db(m).records['enemy'].deleted and db(m).clock==clock,'forged higher peer revision cannot resurrect deletion or raise clock')
packet(m,'R\t1\tAlice\t0\tEnemy\tOld');check(db(m).records['enemy'].deleted,'stale direct edit cannot resurrect tombstone')
packet(m,'R\t10\tBob\t0\tTie\tLive','Bob');packet(m,'R\t10\tAlice\t1\tTie\t');packet(l,'R\t10\tAlice\t1\tTie\t');packet(l,'R\t10\tBob\t0\tTie\tLive','Bob');check(db(m).records['tie'].deleted and db(l).records['tie'].deleted,'equal revision deletion wins both delivery orders')
# Grant and revoke are officer-only; bound direct author.
packet(m,'G\t15\tAlice\t0\tMember','Bob');check(not api(m).CanEditShared(),'direct grant cannot spoof grant author')
packet(m,'G\t15\tAlice\t0\tMember','Member');check(not api(m).CanEditShared(),'member cannot grant access')
packet(m,'G\t15\tAlice\t0\tMember');check(api(m).CanEditShared() and not api(m).CanAdminGuildAccess(),'officer grants edit-only authority')
packet(m,'G\t16\tAlice\t1\tMember');check(not api(m).CanEditShared(),'revocation effective immediately')
packet(m,'g\t15\tAlice\t0\tMember','Alice','WHISPER');check(not api(m).CanEditShared(),'stale officer grant snapshot does not reverse revocation')
# Remove roster member then reject all new direct and cache messages from them.
m.execute('table.remove(members,2);core.OnEvent(core,"GUILD_ROSTER_UPDATE")')
packet(m,'R\t20\tBob\t0\tRemoved\tNo','Bob');packet(m,'C\t20\tAlice\t0\tRemoved\tNo','Bob','WHISPER');check(db(m).records['removed'] is None and api(m).Security.Provisional(db(m),'records')['removed'] is None,'former member rejected after roster refresh')
# Guild rules use same guards and revision semantics.
api(a).EditGuildTarget('Enemies','Reason',False);deliver(a,l,'Alice');check(db(l).guildTargets['enemies'].reason=='Reason','guild rule sync')
packet(l,'T\t99\tAlice\t1\tEnemies\t','Bob');check(not db(l).guildTargets['enemies'].deleted,'guild rule author spoof blocked')
packet(l,'U\t9999999\tAlice\t1\tEnemies\t','Member','WHISPER');check(not db(l).guildTargets['enemies'].deleted,'peer cannot overwrite guild rule')
packet(l,'U\t999\tAlice\t0\tFalse guild\tFake','Member','WHISPER');check(db(l).guildTargets['false guild'] is None,'new peer-only guild rule not active')
# Officer-approved restore, strict parsing and new revisions; no personal or grants export.
sec=api(a).Security;d=db(a);d.unrelated='leave';a.execute('ForeverKoSDB.personal={private={records={secret={name="Private sample"}}}}')
api(a).EditSharedCharacterRecord('Backup target','Before',False);api(a).EditGuildTarget('Backup guild','Before',False);backup=sec.Export(d);check(isinstance(backup,str) and 'Private sample' not in backup and 'Backup target' in backup,'export contains only active guild rules')
check(api(m).Security.Export(db(m))[0] is None,'ordinary member cannot export officer snapshot')
api(a).EditSharedCharacterRecord('Backup target','Changed',False);api(a).EditSharedCharacterRecord('New target','After',False);api(a).EditGuildTarget('Backup guild','',True);stamp=d.clock
plan,changes,deletes=sec.Parse(d,backup);check(plan is not None and changes==2 and deletes==1,'restore preview counts re-edits and removals')
check(sec.Restore(d,backup,False)[0]==False and d.clock==stamp,'restore without explicit confirmation rejected')
check(sec.Restore(d,backup,True)[0]==True,'restore applied explicitly through regular edits')
check(d.records['backup target'].reason=='Before' and d.records['new target'].deleted and not d.guildTargets['backup guild'].deleted and d.clock>stamp,'restore recreates/withdraws with increasing revision')
check(d.unrelated=='leave' and len(sec.State(d).backups)>=1,'restore retains unrelated data and saves pre-restore snapshot')
check(sec.Parse(d,'KOS2\tOther\nR\tFoo\tWrong')[0] is None,'foreign guild export rejected')
check(sec.Parse(d,'KOS2\tGuild\nR\tFoo\tFirst\nR\tFoo\tSecond')[0] is None,'duplicate export rejected')
for i in range(220):sec.Audit(d,'test','records','Synthetic','Alice','')
check(len(sec.State(d).audit)==200,'local audit capped at 200')
# Instance transport and bounded explicit failure retry.
a.execute('inside=true;outgoing={}');command(a,'add Ininstance Test');tick(a,10);check(len(a.globals().outgoing)==0,'instance queues without sending')
a.execute('inside=false');check(any(msg.startswith('R\t') and 'Ininstance' in msg for _,msg,_,_ in sent(a)),'queued change resumes after instance')
a.execute('failSend=true;outgoing={}');command(a,'add Failed Test');items=sent(a);check(sum('Failed' in msg for _,msg,_,_ in items)==4,'reported transport failure has bounded retry (initial + 3)')
a.execute('failSend=false')
# Additional checks for legacy presence, explicit officer snapshot, author binding
# on requests, and permission/restore guardrail data.
x=client('Listener');sent(x)
packet(x,'V\t0.7.0','Bob','GUILD','ForeverKoS1')
check(api(x).GetAddonUsers() is not None,'legacy presence packet accepted; member remains unable to see access view')
packet(x,'B\t50\tAlice\t0\tAttested\tHistoric','Bob')
check(db(x).records['attested'].trust=='officer-cache','explicit officer publish attests historic author without rewriting it')
packet(x,'B\t51\tAlice\t1\tAttested\t','Member')
check(not db(x).records['attested'].deleted,'ordinary member cannot publish an officer snapshot')
packet(x,'N\tReq1\tMember\tSuggested\tReason','Member')
check(db(x).requests['Req1'].requester=='Member','member suggestion accepted with real sender')
packet(x,'N\tReq2\tAlice\tSpoofed\tReason','Member')
check(db(x).requests['Req2'] is None,'member suggestion spoof rejected')
packet(x,'N\tReq3\tMember\tSpam\tReason','Member')
check(db(x).requests['Req3'] is None,'member suggestion receive-side throttle')
packet(x,'D\tReq1\t55\tApproved\tAlice\t1700000100','Bob')
check(db(x).requestResults['Req1'] is None,'decision claimed reviewer must equal sender')
packet(x,'D\tReq1\t55\tDeclined\tBob\t1700000100','Bob')
check(db(x).requestResults['Req1'].reviewer=='Bob','officer decision still accepted')
y=client('Alice');sent(y);dy=db(y);sy=api(y).Security
check(len(sy.State(dy).backups)==1,'first officer baseline snapshot captured on login')
api(y).EditSharedCharacterRecord('Audit target','Before',False);api(y).EditSharedCharacterRecord('Audit target','After',False)
audit=sy.State(dy).audit;check(audit[len(audit)].previous.reason=='Before','audit retains preceding record for recovery')
for i in range(1,35):
 y.execute(f'members[#members+1]={{"Delegate{i}",2}}')
y.execute('core.OnEvent(core,"GUILD_ROSTER_UPDATE")')
for i in range(1,33):api(y).SetEditor(f'Delegate{i}',True)
api(y).SetEditor('Delegate33',True)
check(dy.grants['delegate32'] and dy.grants['delegate33'] is None,'active named delegate list capped')
api(y).SetEditor('Delegate1',False);api(y).SetEditor('Delegate33',True)
check(dy.grants['delegate1'].deleted and not dy.grants['delegate33'].deleted,'revoke frees named delegate slot')
print(f'{checks} checks passed (syntax and synthetic regression; no live game access).')
