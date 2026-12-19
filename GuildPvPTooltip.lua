-- Guild-roster tooltip extension. Reads the existing PvP summaries for any member.
local api=ForeverKoS
local busy=false
local lastQuery=-1000
local function plain(value)
 if type(value)~="string"then return end
 value=value:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):match("^%s*(.-)%s*$")
 return value~=""and value or nil
end
function api.GuildTooltipPvPKills(name)
 if not api.IsCurrentGuildMember(name)then return end
 local db,me=api.SightingContext();local wanted=api.NameKey(name)
 if wanted==api.NameKey(me)and api.GetPersonalPvPRows then
  local total=0
  for _,r in ipairs(api.GetPersonalPvPRows())do total=total+(tonumber(r.wins)or 0)end
  return total
 end
 local r=db and db.pvpLeaderboard and db.pvpLeaderboard[wanted]
 if type(r)=="table"and type(r.wins)=="number"then return r.wins end
end
local function guildOwner(tooltip)
 local owner=tooltip.GetOwner and tooltip:GetOwner()
 for _=1,10 do
  if not owner then break end
  if owner.IsForbidden and owner:IsForbidden()then return false end
  local name=owner.GetName and owner:GetName()
  if type(name)=="string"and name:lower():find("guild",1,true)then return true end
  owner=owner.GetParent and owner:GetParent()
 end
 -- Some guild UI skins anchor member tooltips directly to UIParent.
 -- Only allow this fallback while a guild roster is visible, never for a unit.
 if tooltip.GetUnit then local name,unit=tooltip:GetUnit();if name or unit then return false end end
 for _,name in ipairs({"GuildFrame","GuildRosterFrame","GuildListFrame","CommunitiesFrame"})do
  local frame=_G[name]
  if frame and not(frame.IsForbidden and frame:IsForbidden())and frame.IsShown and frame:IsShown()then return true end
 end
 return false
end
local function extend(tooltip)
 if busy or not tooltip or not tooltip.IsShown or not tooltip:IsShown()then return end
 if tooltip.IsForbidden and tooltip:IsForbidden()then return end
 if not guildOwner(tooltip)then return end
 local tooltipName=tooltip.GetName and tooltip:GetName()
 local first=tooltipName and _G[tooltipName.."TextLeft1"]
 local name=plain(first and first:GetText())
 if not name or not api.IsCurrentGuildMember(name)then return end
 local id=api.NameKey(name)
 local trackedAdded=tooltip.inTheBinGuildHKAdded==id
 local worldAdded=tooltip.inTheBinGuildWorldHKAdded==id
 if trackedAdded and worldAdded then return end
 if api.RequestPvPLeaderboard and GetTime()-lastQuery>=30 then lastQuery=GetTime();api.RequestPvPLeaderboard()end
 local kills=api.GuildTooltipPvPKills(name)
 local hk=api.GetWorldHKTotal and api.GetWorldHKTotal(name)
 if(kills==nil or trackedAdded)and(hk==nil or worldAdded)then return end
 busy=true
 if kills~=nil and not trackedAdded then
  tooltip.inTheBinGuildHKAdded=id;tooltip:AddDoubleLine("PvP kills (tracked)",tostring(kills),1,.58,.20,.9,.88,.82)
 end
 if hk~=nil and not worldAdded then
  tooltip.inTheBinGuildWorldHKAdded=id;tooltip:AddDoubleLine("World HKs",tostring(hk),1,.58,.20,.9,.88,.82)
 end
 tooltip:Show();busy=false
end
local function guarded(tooltip)
 local ok=pcall(extend,tooltip)
 if not ok then busy=false end
end
local hooked=setmetatable({},{__mode="k"})
local function install()
 local tooltip=GameTooltip
 if not tooltip or hooked[tooltip]or not hooksecurefunc then return end
 hooked[tooltip]=true
 tooltip:HookScript("OnTooltipCleared",function(self)self.inTheBinGuildHKAdded=nil;self.inTheBinGuildWorldHKAdded=nil end)
 tooltip:HookScript("OnShow",guarded)
 hooksecurefunc(tooltip,"Show",guarded)
end
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN");frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent",install)
local elapsed=0
frame:SetScript("OnUpdate",function(_,delta)
 elapsed=elapsed+delta;if elapsed<.5 then return end;elapsed=0
 if GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown()then guarded(GameTooltip)end
end)
local previous=SlashCmdList.FOREVERKOS
SlashCmdList.FOREVERKOS=function(input)
 if input:match("^%s*guildhkdebug%s*$")then
  local tooltip=GameTooltip
  local first=_G.GameTooltipTextLeft1
  local name=plain(first and first:GetText())
  local owner=tooltip and tooltip.GetOwner and tooltip:GetOwner()
  local ownerName=owner and owner.GetName and owner:GetName()
  print("<in the bin> Guild HK: name="..tostring(name).."; owner="..tostring(ownerName).."; guild tooltip="..tostring(tooltip and guildOwner(tooltip)).."; kills="..tostring(name and api.GuildTooltipPvPKills(name)).."; World HKs="..tostring(name and api.GetWorldHKTotal and api.GetWorldHKTotal(name)))
  return
 end
 if previous then return previous(input)end
end
