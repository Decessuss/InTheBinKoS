-- Read-only adapter. Never changes the live addon's modes or sends messages.
local bridge={};InTheBinKoSModernBridge=bridge
function bridge.Available()
 return type(ForeverKoS)=="table" and type(ForeverKoS.SightingContext)=="function"
end
function bridge.CanManageAccess()
 return bridge.Available() and type(ForeverKoS.CanAdminGuildAccess)=="function" and ForeverKoS.CanAdminGuildAccess()or false
end
local function list(value)return type(value)=="table"and value or {}end
local function text(value,fallback)return type(value)=="string"and value or(fallback or "")end
local function number(value)
 value=tonumber(value);return value and value==value and value~=math.huge and value~=-math.huge and math.max(0,value)or 0
end
local function plural(value,singular,pluralText)
 local n=number(value);return tostring(n).." "..(n==1 and singular or pluralText)
end
local function mapID(value)
 return type(value)=="number"and value==value and value>=0 and value<math.huge and value==math.floor(value)
end
local function guildKey(value)
 return type(value)=="string"and value:match("^ *(.-) *$"):gsub(" +"," "):lower()or nil
end
local function valid(r)return type(r)=="table"and type(r.name)=="string"and r.name~=""end
function bridge.Rows(page,mode)
 if not bridge.Available() then return {} end
 local api=ForeverKoS
 local db,me=api.SightingContext();db=list(db);local result={}
 local records=page=="Guild List" and db and db.records or page=="KoS Guilds" and db and db.guildTargets
 if page=="Personal List" then
  local identity=me or(type(api.UnitCharacterName)=="function"and api.UnitCharacterName("player"))
  local private=list(list(list(ForeverKoSDB).personal)[identity])
  records=private.records
 end
 local guildSightings
 if page=="KoS Guilds"and type(db.sightings)=="table"then
  guildSightings={}
  for _,s in pairs(db.sightings)do
   if type(s)=="table"then
    local key=guildKey(s.guildName);local previous=key and guildSightings[key]
    if key and(not previous or number(s.stamp)>number(previous.stamp)or(number(s.stamp)==number(previous.stamp)and text(s.name)>text(previous.name)))then guildSightings[key]=s end
   end
  end
 end
 if records then
  for _,r in pairs(list(records))do
   if valid(r)and not r.deleted then
    local guild=page=="KoS Guilds"
    local s
    if guild then
     if guildSightings then s=guildSightings[guildKey(r.name)]
     elseif type(api.GetGuildSighting)=="function"then s=api.GetGuildSighting(r.name)end
    elseif page~="Personal List"and type(api.GetSighting)=="function"then s=api.GetSighting(r.name)end
    if type(s)~="table"then s=nil end
    result[#result+1]={name=r.name,reason=text(r.reason),trust=r.trust,guild=guild,class=not guild and s and text(s.classToken)or nil,level=not guild and s and type(s.level)=="number"and s.level or nil,
     zone=s and mapID(s.map)and type(api.SightingZone)=="function"and api.SightingZone and api.SightingZone(s)or(page=="Personal List"and"Private entry"or"Not seen yet"),
     age=s and number(s.stamp)>0 and type(api.SightingAge)=="function"and api.SightingAge({stamp=number(s.stamp)})or"",spotter=s and text(s.spotter)or(page=="Personal List"and"Only you"or""),stamp=s and number(s.stamp)or 0}
   end
  end
  if page~="Personal List" and api.Security then
   for k,r in pairs(api.Security.Provisional(db,page=="KoS Guilds" and "guildTargets" or "records"))do
    if valid(r) and not r.deleted and not records[k] then
     result[#result+1]={name=r.name,reason=text(r.reason),guild=page=="KoS Guilds",trust="provisional",zone="Unverified peer cache",age="",spotter=text(r.source,"Unknown source"),stamp=0}
    end
   end
  end
  table.sort(result,function(a,b)if a.stamp~=b.stamp then return a.stamp>b.stamp end;return a.name<b.name end)
 elseif page=="PvP" and type(api.GetPvPStatsRows)=="function"then
  local modes={["Top kills"]="kills",["Most deaths"]="deaths",["Recent"]="recent",["Guild"]="guild",["KoS slain"]="slain"}
  local key=modes[mode]or"kills"
  for _,r in ipairs(list(api.GetPvPStatsRows(key)))do
   if valid(r)and(key~="slain"or(type(r.enemy)=="string"and r.enemy~=""))then
   local stamp=math.max(number(r.stamp),number(r.lastKill),number(r.lastLoss))
   local age=stamp>0 and type(api.SightingAge)=="function"and api.SightingAge({stamp=stamp})or""
   if key=="slain"and type(r.enemy)=="string"then
    result[#result+1]={key=r.name..":"..r.enemy,name=r.enemy,reason="Slain by "..r.name,zone=tostring(number(r.count))..(number(r.count)==1 and" time"or" times"),age="",spotter=age}
   else
    local reason=key=="guild"and(number(r.topCount)>0 and("Top opponent: "..text(r.topName,"Unknown").." ("..number(r.topCount)..")")or"No tracked wins yet")or(plural(r.blows,"killing blow","killing blows").." / "..plural(r.assists,"assist","assists"))
    result[#result+1]={name=r.name,class=text(r.class),reason=reason,
     zone=plural(r.wins,"win","wins"),
     age=plural(r.losses,"loss","losses"),
     spotter=(key=="guild"and r.worldHKs~=nil and(tostring(r.worldHKs).." World HKs"..(age~=""and"\n"or""))or"")..age,wins=number(r.wins),losses=number(r.losses),worldHKs=r.worldHKs}
   end
  end
   end
 elseif page=="Users & Access" and bridge.CanManageAccess() and type(api.GetAddonUsers)=="function"then
  for _,r in ipairs(list(api.GetAddonUsers()))do
   if valid(r)then
   result[#result+1]={name=r.name,reason=text(r.rank,"Unknown rank"),rank=text(r.rank,"Unknown rank"),zone=text(r.version,"Not detected")..(r.protocolOutdated and " (old protocol)" or ""),age=text(r.detail):match("Online$")and"Online"or(text(r.detail):match("Offline$")and"Offline"or""),spotter=text(r.access,"Member"),access=text(r.access,"Member"),delivery=type(r.delivery)=="table"and text(r.delivery.status)or""}
  end
   end
 elseif page=="Requests" and type(api.GetRequests)=="function"then
  for _,r in ipairs(list(api.GetRequests()))do if valid(r)then result[#result+1]={id=r.id,name=r.name,reason=text(r.reason),requester=text(r.requester,"Unknown"),status=text(r.status,"Pending"),zone=text(r.requester,"Unknown"),age="",spotter=text(r.status,"Pending")}end end
 end
 return result
end
