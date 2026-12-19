-- Official World Honorable Kills, kept separate from tracked encounters.
local api=ForeverKoS
local STAT=381
local scope,lastSent,lastRead,elapsed=nil,-1000,-1000,0
local lastValue
local function now()return GetServerTime and GetServerTime()or time()end
local function valid(value)return type(value)=="number"and value==value and value>=0 and value<=1000000000 and value==math.floor(value)end
local function secret(value)return type(issecretvalue)=="function"and issecretvalue(value)end
local function parse(raw)
 if secret(raw)then return end
 if valid(raw)then return raw end
 if type(raw)~="string"or #raw>80 then return end
 raw=raw:gsub("\194\160"," "):gsub("\226\128\175"," "):match("^%s*(.-)%s*$")
 if raw:match("^%d+$")then local n=tonumber(raw);if valid(n)then return n end;return end
 local first,separator,rest=raw:match("^(%d%d?%d?)([,. ])(.*)$")
 if not first then return end
 local digits=first
 while true do
  local group=rest:sub(1,3);if not group:match("^%d%d%d$")then return end
  digits=digits..group
  if #rest==3 then local n=tonumber(digits);if valid(n)then return n end;return end
  if rest:sub(4,4)~=separator then return end;rest=rest:sub(5)
 end
end
api.ParseWorldHKStatistic=parse
local function context()
 local db,me=api.SightingContext()
 me=me or(api.UnitCharacterName and api.UnitCharacterName("player"))
 if scope~=db then scope=db;lastSent=-1000;lastRead=-1000;lastValue=nil end
 return db,me
end
local function ownCache()
 ForeverKoSDB=ForeverKoSDB or {};ForeverKoSDB.worldHKCharacters=ForeverKoSDB.worldHKCharacters or {};return ForeverKoSDB.worldHKCharacters
end
local function readSelf()
 local db,me=context();if not me then return end
 local k=api.NameKey(me);if not k then return end
 local cache=ownCache()
 if GetTime()-lastRead>=5 then
  lastRead=GetTime()
  local permitted=not(InCombatLockdown and InCombatLockdown())and not(IsInInstance and IsInInstance())
  if permitted and type(GetStatistic)=="function"then
   local ok,raw,skip=pcall(GetStatistic,STAT)
   if ok and not secret(skip)and not skip then
    local value=parse(raw)
    if value~=nil then cache[k]={name=me,count=value,stamp=now()}end
   end
  end
 end
 local row=cache[k]
 if type(row)=="table"and valid(row.count)then return row.count,row.stamp end
end
function api.GetWorldHKTotal(name)
 local db,me=context();local k=api.NameKey(name)
 if not k then return end
 if k==api.NameKey(me)then return readSelf()end
 if not db or not api.IsCurrentGuildMember(name)then return end
 local row=db.worldHKs and db.worldHKs[k]
 if type(row)=="table"and valid(row.count)then return row.count,row.stamp end
end
local function publish(force)
 local db,me=context();local value,stamp=readSelf()
 if not db or not me or value==nil then return end
 if GetTime()-lastSent<(force and 30 or 10)or(not force and value==lastValue and GetTime()-lastSent<300)then return end
 db.worldHKs=db.worldHKs or {};db.worldHKs[api.NameKey(me)]={name=me,count=value,stamp=stamp}
 api.QueuePresence(table.concat({"W","381",stamp,value},"\t"));lastSent=GetTime();lastValue=value
end
local receive=api.ReceivePvPStats
function api.ReceivePvPStats(message,sender)
 if message:sub(1,2)=="W\t"then
  local stamp,value=message:match("^W\t381\t(%d+)\t(%d+)$");stamp,value=tonumber(stamp),tonumber(value)
  local db,me=context()
  if db and stamp and stamp<=now()+120 and valid(value)and api.IsCurrentGuildMember(sender)and api.NameKey(sender)~=api.NameKey(me)then
   db.worldHKs=db.worldHKs or {};local k=api.NameKey(sender);local old=db.worldHKs[k]
   if not old or stamp>old.stamp then db.worldHKs[k]={name=api.NormalizeName(sender),count=value,stamp=stamp}end
  end
  return true
 end
 local result=receive(message,sender)
 if message=="l"then publish(true)end
 return result
end
local tick=api.PvPStatsTick
function api.PvPStatsTick(delta)
 tick(delta);elapsed=elapsed+delta;if elapsed>=5 then elapsed=0;publish()end
end
local request=api.RequestPvPLeaderboard
function api.RequestPvPLeaderboard()request();publish(true)end
local rows=api.GetPvPStatsRows
function api.GetPvPStatsRows(mode)
 local result=rows(mode)
 if mode=="guild"then
  local copy={}
  for _,original in ipairs(result)do
   local row={};for k,v in pairs(original)do row[k]=v end
   row.worldHKs,row.worldHKStamp=api.GetWorldHKTotal(row.name);copy[#copy+1]=row
  end
  return copy
 end
 return result
end
function api.GetOwnTrackedPvPKills()
 local total=0;for _,row in ipairs(api.GetPersonalPvPRows())do total=total+(row.wins or 0)end;return total
end
function api.WorldPvPTotalsText()
 local _,me=context();local hk=me and api.GetWorldHKTotal(me)
 return "Your PvP kills (tracked): "..api.GetOwnTrackedPvPKills()..(hk~=nil and(" | World HKs: "..hk)or"")
end
