from pathlib import Path
from lupa.lua51 import LuaRuntime
r=LuaRuntime(unpack_returned_tuples=True)
r.execute('''
SlashCmdList={};clock=100;query=0;lines={};members={["oven baked"]=true,["me reaper"]=true,["zero player"]=true,["missing player"]=true}
local db={pvpLeaderboard={["oven baked"]={wins=42},["zero player"]={wins=0}}}
ForeverKoS={NameKey=function(n)return type(n)=="string"and n:lower()or nil end,IsCurrentGuildMember=function(n)return type(n)=="string"and members[n:lower()]==true end,
 SightingContext=function()return db,"Me Reaper"end,GetPersonalPvPRows=function()return {{wins=5},{wins=7}}end,RequestPvPLeaderboard=function()query=query+1 end}
function GetTime()return clock end
local guild={GetName=function()return "GuildFrame"end,IsForbidden=function()return false end}
local row={GetParent=function()return guild end}
local owner=row
GameTooltip={scripts={},GetOwner=function()return owner end,GetName=function()return "GameTooltip"end,IsShown=function()return true end,
 HookScript=function(self,k,fn)self.scripts[k]=fn end,AddDoubleLine=function(_,a,b)lines[#lines+1]={a,b}end}
GameTooltipTextLeft1={GetText=function()return title end}
function GameTooltip:Show()if self.post then self.post(self)end end
function hooksecurefunc(t,k,fn)t.post=fn end
function CreateFrame()local f={};function f:RegisterEvent()end;function f:SetScript(k,fn)self[k]=fn;if k=="OnEvent"then self.event=fn end end;loader=f;return f end
function setOwner(v)owner=v end
''')
r.execute(Path('GuildPvPTooltip.lua').read_text(encoding='utf-8-sig'))
r.execute('''
loader.event()
local api=ForeverKoS
assert(api.GuildTooltipPvPKills("Oven Baked")==42)
assert(api.GuildTooltipPvPKills("Me Reaper")==12)
assert(api.GuildTooltipPvPKills("Zero Player")==0)
assert(api.GuildTooltipPvPKills("Missing Player")==nil)
assert(api.GuildTooltipPvPKills("Stranger")==nil)
title="|cffffff00Oven Baked|r";GameTooltip:Show();assert(#lines==1 and lines[1][2]=="42")
GameTooltip:Show();assert(#lines==1 and query==1)
GameTooltip.scripts.OnTooltipCleared(GameTooltip);title="Missing Player";GameTooltip:Show();assert(#lines==1 and query==1)
GameTooltip.scripts.OnTooltipCleared(GameTooltip)
GuildFrame={IsShown=function()return true end};setOwner({GetName=function()return "UIParent"end});title="Oven Baked";GameTooltip:Show();assert(#lines==2 and lines[2][2]=="42")
GuildFrame=nil
GameTooltip.scripts.OnTooltipCleared(GameTooltip);title="Stranger";GameTooltip:Show();assert(#lines==2)
setOwner({GetName=function()return "TargetFrame"end});title="Oven Baked";GameTooltip:Show();assert(#lines==2)
setOwner({IsForbidden=function()return true end,GetParent=function()error("Touched forbidden frame")end});GameTooltip:Show();assert(#lines==2)
''')
print('PASS: any guild member lookup, own total, known zero vs unknown, full surnames/color codes, duplicate prevention, query throttle and target/forbidden-frame exclusion.')
