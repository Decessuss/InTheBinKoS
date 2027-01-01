-- Bounded local audit, provisional peer caches and officer-only list recovery.
local api=ForeverKoS
local sec={};api.Security=sec
local MAX_RECORDS,MAX_AUDIT,MAX_BACKUPS=1500,200,5
local function now() return GetServerTime and GetServerTime() or time() end
local function count(t) local n=0;for _ in pairs(t or {}) do n=n+1 end;return n end
local function clean(s) return type(s)=="string" and not s:find("[%c|]") end
local function encode(s) return (s:gsub("([^%w%.%- ])",function(c)return string.format("%%%02X",c:byte())end)) end
local function decode(s) return (s:gsub("%%(%x%x)",function(c)return string.char(tonumber(c,16))end)) end
local function validNumber(v) return type(v)=="number" and v==math.floor(v) and v>=0 and v<=1000000000000 end
function sec.State(db)
 db.security=db.security or {audit={},backups={},provisional={records={},guildTargets={}}}
 local s=db.security;s.audit=s.audit or {};s.backups=s.backups or {};s.provisional=s.provisional or {};s.provisional.records=s.provisional.records or {};s.provisional.guildTargets=s.provisional.guildTargets or {};return s
end
function sec.Audit(db,action,field,name,actor,reason,previous)
 if not db then return end
 local s=sec.State(db);s.audit[#s.audit+1]={stamp=now(),action=action,field=field,name=name,actor=actor,reason=reason,previous=previous}
 while #s.audit>MAX_AUDIT do table.remove(s.audit,1) end
end
function sec.Migrate(db)
 local s=sec.State(db)
 if s.migrated then return end
 for _,field in ipairs({"records","guildTargets"}) do
  for _,r in pairs(db[field] or {}) do if type(r)=="table" then r.trust=r.trust or "legacy" end end
 end
 s.migrated=true
end
local function preferred(r,old)
 if not old then return true end
 if r.rev~=old.rev then return r.rev>old.rev end
 -- Removal wins a same-revision collision irrespective of claimed author.
 if (r.deleted==true)~=(old.deleted==true) then return r.deleted==true end
 return r.editor>old.editor
end
function sec.Merge(db,field,k,r,source,actor)
 if not db or not k or not validNumber(r.rev) then return false end
 sec.Migrate(db);local s=sec.State(db);db[field]=db[field] or {};local records=db[field];local old=records[k]
 if source=="peer" then
  -- A non-officer cache is evidence only, never authority. It cannot alter
  -- a current record, tombstone, alert, logical clock or active permission.
  if old then return false end
  local p=s.provisional[field];local previous=p[k]
  if not previous and count(p)>=MAX_RECORDS then return false end
  if previous and not preferred(r,previous) then return false end
  r.trust="provisional";r.source=actor;p[k]=r;return true
 end
 if source=="direct" and r.rev>(db.clock or 0)+10000 then return false end
 if not old and count(records)>=MAX_RECORDS then return false end
 -- An officer snapshot attests the contents, but is not a new mutation;
 -- stale snapshots cannot displace newer confirmed/logical state.
 if not preferred(r,old) then
  if source=="officer-cache" and old and old.trust=="legacy" and old.rev==r.rev and old.editor==r.editor and old.deleted==r.deleted and old.reason==r.reason then old.trust="officer-cache";s.provisional[field][k]=nil end
  return false
 end
 r.trust=source;records[k]=r;s.provisional[field][k]=nil
 db.clock=math.max(db.clock or 0,r.rev)
 sec.Audit(db,r.deleted and "delete" or "save",field,r.name,actor or r.editor,r.reason,old and {reason=old.reason,deleted=old.deleted,rev=old.rev,editor=old.editor})
 return true
end
function sec.Provisional(db,field)
 return db and sec.State(db).provisional[field] or {}
end
function sec.HasCapacity(db,field,k)
 return (db[field] and db[field][k]~=nil) or count(db[field])<MAX_RECORDS
end
function sec.GrantCapacity(db,k,deleted)
 local grants=db.grants or {};local old=grants[k]
 if old and (deleted or not old.deleted) then return true end
 if not old and count(grants)>=1000 then return false end
 if deleted then return true end
 local active=0;for _,r in pairs(grants)do if not r.deleted then active=active+1 end end
 return active<32
end
function sec.CanRestore(db)
 return db and api.CanAdminGuildAccess() and api.SightingContext()==db
end
function sec.Export(db)
 if not sec.CanRestore(db) then return nil,"Officer access required." end
 local guild=GetGuildInfo("player");if not clean(guild) then return nil,"Guild unavailable." end
 local lines={"KOS2\t"..encode(guild)};local rows={}
 for _,f in ipairs({"records","guildTargets"}) do
  for _,r in pairs(db[f] or {}) do
   if not r.deleted and clean(r.name) and clean(r.reason) then rows[#rows+1]=(f=="records" and "R" or "T").."\t"..encode(r.name).."\t"..encode(r.reason) end
  end
 end
 table.sort(rows);for _,r in ipairs(rows)do lines[#lines+1]=r end
 return table.concat(lines,"\n")
end
function sec.Parse(db,text)
 if not sec.CanRestore(db) then return nil,"Officer access required." end
 if type(text)~="string" or #text>800000 then return nil,"Invalid or oversized backup." end
 local plan={records={},guildTargets={}};local n=0;local header=false
 text=text:gsub("\r\n","\n")
 for line in (text.."\n"):gmatch("([^\n]*)\n") do
  if not header then
   local g=line:match("^KOS2\t(.+)$");if not g or decode(g)~=GetGuildInfo("player") then return nil,"Backup is for another guild or schema." end;header=true
  elseif line~="" then
   local kind,name,reason=line:match("^([RT])\t([^\t]+)\t([^\t]*)$")
   if not kind then return nil,"Invalid backup record." end
   name,reason=decode(name),decode(reason)
   local f=kind=="R" and "records" or "guildTargets"
   name=kind=="R" and api.NormalizeName(name) or kind=="T" and api.NormalizeGuildName(name)
   if not name or not clean(reason) or #reason>60 then return nil,"Invalid backup name/reason." end
   local k=string.lower(name)
   if plan[f][k] then return nil,"Duplicate backup entry." end
   local _,me=api.SightingContext();if type(me)~="string" or #(kind.."\t1000000000000\t"..encode(me).."\t0\t"..encode(name).."\t"..encode(reason))>250 then return nil,"Record too large to sync safely." end
   n=n+1;if n>MAX_RECORDS*2 or count(plan[f])>=MAX_RECORDS then return nil,"Too many backup records." end
   plan[f][k]={name=name,reason=reason}
  end
 end
 if not header then return nil,"Invalid backup header." end
 local changes,deletes=0,0
 for _,f in ipairs({"records","guildTargets"}) do
  local occupied=count(db[f]);for k,row in pairs(plan[f])do local old=db[f] and db[f][k];if not old then occupied=occupied+1 end;if not old or old.deleted or old.reason~=row.reason then changes=changes+1 end end
  if occupied>MAX_RECORDS then return nil,"Restore would exceed the retained record limit." end
  for k,row in pairs(db[f] or {})do if not row.deleted and not plan[f][k] then deletes=deletes+1 end end
 end
 if (db.clock or 0)+changes+deletes>=1000000000000 then return nil,"Logical revision limit reached." end
 return plan,changes,deletes
end
function sec.Backup(db)
 local text,err=sec.Export(db);if not text then return nil,err end
 local s=sec.State(db);s.backups[#s.backups+1]={stamp=now(),text=text};while #s.backups>MAX_BACKUPS do table.remove(s.backups,1) end
 return #s.backups
end
function sec.Restore(db,text,confirmed)
 if confirmed~=true then return false,"Explicit confirmation required." end
 local plan,changes,deletes=sec.Parse(db,text);if not plan then return false,changes end
 -- Snapshot current active records before making any change. Restoration emits
 -- new ordinary officer edits/deletes; it never copies stale clocks or grants.
 local index,err=sec.Backup(db);if not index then return false,err end
 for _,f in ipairs({"records","guildTargets"})do
  local edits={};for k,r in pairs(db[f] or {}) do if not r.deleted and not plan[f][k] then edits[#edits+1]={name=r.name,reason="",deleted=true}end end
  for k,r in pairs(plan[f])do local old=db[f] and db[f][k];if not old or old.deleted or old.reason~=r.reason then edits[#edits+1]={name=r.name,reason=r.reason,deleted=false}end end
  table.sort(edits,function(a,b)return a.name<b.name end)
  local fn=f=="records" and api.EditSharedCharacterRecord or api.EditGuildTarget
  for _,r in ipairs(edits)do if not fn or fn(r.name,r.reason,r.deleted)~=true then return false,"Restore stopped after a refused edit; inspect the pre-restore backup." end end
 end
 sec.Audit(db,"restore","lists","Guild lists",select(2,api.SightingContext()),tostring(changes).." edits; "..tostring(deletes).." removals")
 return true,changes+deletes
end
