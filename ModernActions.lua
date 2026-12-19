-- Local UI adapter. All shared edits use existing permission-checked APIs.
local api=ForeverKoS
local actions={};InTheBinKoSModernActions=actions
local function scoped(personal,fn)
 local oldPersonal=api.IsPersonalMode();local oldGuild=api.IsGuildMode()
 api.SetPersonalMode(personal);api.SetGuildMode(false)
 local ok,a,b=pcall(fn)
 api.SetPersonalMode(oldPersonal);api.SetGuildMode(oldGuild)
 if not ok then error(a,0)end
 return a,b
end
function actions.CanEdit(page)
 return page=="Personal List"or((page=="Guild List"or page=="KoS Guilds")and api.CanEditShared())or false
end
local function stored(page,name)
 local db,me=api.SightingContext()
 if page=="Personal List"then
  me=me or api.UnitCharacterName("player")
  local private=ForeverKoSDB and ForeverKoSDB.personal and ForeverKoSDB.personal[me]
  return private and private.records and private.records[api.NameKey(name)]
 end
 local map=page=="KoS Guilds"and db and db.guildTargets or db and db.records
 return map and map[page=="KoS Guilds"and name:lower()or api.NameKey(name)]
end
function actions.Save(page,name,reason,previous)
 if page=="Requests"then return api.SubmitRequest(name,reason),"Request submission handled by the addon; check chat for any validation message."end
 if not actions.CanEdit(page)then return false,"You do not have permission to edit this list."end
 name=page=="KoS Guilds"and api.NormalizeGuildName(name)or api.NormalizeName(name)
 if not name then return false,"Enter a valid full name."end
 if page=="KoS Guilds"then api.EditGuildTarget(name,reason,false)
 else scoped(page=="Personal List",function()api.Edit(name,reason,false)end)end
 local saved=stored(page,name)
 if not saved or saved.deleted or saved.reason~=reason then return false,"Entry was not saved. Check the addon chat message."end
 if previous and previous.name:lower()~=name:lower()then
  if not actions.Remove(page,previous)then return false,"New entry saved; the previous name could not be removed."end
 end
 return true,"Entry saved."
end
function actions.Remove(page,record)
 if not actions.CanEdit(page)then return false end
 if page=="KoS Guilds"then api.EditGuildTarget(record.name,"",true)
 else scoped(page=="Personal List",function()api.Edit(record.name,"",true)end)end
 local current=stored(page,record.name)
 return not current or current.deleted==true
end
function actions.Access(record)
 if not api.CanAdminGuildAccess()or not api.IsCurrentGuildMember(record.name)then return false end
 local access=type(api.SharedAccessLabel)=="function"and api.SharedAccessLabel(record.name)or record.access
 if access~="Member"and access~="Granted editor"then return false end
 api.SetEditor(record.name,access=="Member");return true
end
function actions.Review(record,approve)
 if not api.CanAdminGuildAccess()then return false end
 local pending
 for _,r in ipairs(api.GetRequests())do if r.id==record.id and r.status=="Pending"then pending=true end end
 if not pending then return false end
 api.ReviewRequest(record.id,approve)
 for _,r in ipairs(api.GetRequests())do if r.id==record.id then return r.status==(approve and"Approved"or"Declined")end end
 return false
end
function actions.Pin(page,name)
 local s=page=="KoS Guilds"and api.GetGuildSighting(name)or api.GetSighting(name)
 if type(s)~="table"or not s.map or s.map<=0 then return false end
 api.PinSighting(s.name);return true
end
function actions.Target(page)
 if not UnitExists("target")or not UnitIsPlayer("target")then return end
 if page=="KoS Guilds"then return api.GetTargetGuildName()end
 return api.UnitCharacterName("target")
end
local function options()
 local s=api.Settings();s.nearby=s.nearby or {};return s,s.nearby
end
local function db()local d=api.SightingContext();return d end
local proxy={}
setmetatable(proxy,{
 __index=function(_,key)
  local s,n=options();local d=db()
  if key=="sound"then return not d or d.sound~=false
  elseif key=="alerts"then return not d or d.enabled~=false
  elseif key=="sameZone"then return s.sightingSoundSameZoneOnly==true
  elseif key=="autoFade"then return n.autoFade~=false
  elseif key=="tooltips"then return s.showPvPRecordTooltip~=false
  elseif key=="nearbyOpacity"then return (n.opacity or .2)*100 end
 end,
 __newindex=function(_,key,value)
  local s,n=options()
  if key=="sound"then scoped(false,function()api.SetSound(value)end)
  elseif key=="alerts"then scoped(false,function()api.SetAlerts(value)end)
  elseif key=="sameZone"then s.sightingSoundSameZoneOnly=value
  elseif key=="autoFade"then n.autoFade=value
  elseif key=="tooltips"then s.showPvPRecordTooltip=value
  elseif key=="nearbyOpacity"then n.opacity=math.max(.05,math.min(1,value/100))end
  if api.RefreshNearby then api.RefreshNearby()end
 end
})
actions.Options=proxy
