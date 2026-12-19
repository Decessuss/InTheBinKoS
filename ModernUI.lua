-- Local modern interface. Shared actions use the existing addon core.
local api={};InTheBinKoSModernUI=api
local W,H=1080,700
local window,content,settings,detail,search,status,title,subtitle,primary,countLabel,pager,sortButton,roleButton
local liveView=true
local searchBox,modeButton,identityLabel
local raidPage
local editorShield
local settingPainters={}
local refreshSettings=function()end
local nav,rows,detailActions,pvpButtons={}, {}, {}, {}
local selected,active,page,query,sortBy=nil,"Guild List",1,"","recent"
local officer=true
local pvpMode="Top kills"
local refresh,selectPage,openEditor
local palette={text={.89,.88,.84},muted={.70,.69,.65},orange={1,.51,.16}}
local descriptions={
 ["Guild List"]="Guild targets and their latest sightings.",["Personal List"]="People you would rather not group with. Visible only to you.",
 ["KoS Guilds"]="Guilds whose members are on KoS.",["Users & Access"]="Guild members with the addon and permission to edit the list.",
 ["Raid Teams"]="Import OXM names, invite your team and choose a Master Looter.",
 ["Requests"]="Suggest a target with a reason, or review incoming requests.",["PvP"]="Open-world kills, losses and guild records.",["Settings"]="Sound, alerts, nearby panel and tooltip settings."
}
local function prefs()return InTheBinKoSModernActions.Options end
local function label(parent,value,x,y,size,color,width)
 local f=parent:CreateFontString(nil,"OVERLAY");local ok,loaded=pcall(f.SetFont,f,"Fonts\\FRIZQT__.TTF",size or 12,"")
 if not ok or loaded==false then f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size or 12,"")end
 f:SetPoint("TOPLEFT",x,y);f:SetJustifyV("TOP");f:SetText(value);f:SetTextColor(unpack(color or palette.text))
 if width then f:SetWidth(width);f:SetJustifyH("LEFT")end
 return f
end
local function fill(parent,w,h,x,y,color,alpha,layer)
 local t=parent:CreateTexture(nil,layer or "BACKGROUND");t:SetColorTexture(color[1],color[2],color[3],alpha or 1)
 t:SetSize(w,h);t:SetPoint("TOPLEFT",x,y);return t
end
local function frame(parent,w,h,x,y,color)
 local f=CreateFrame("Frame",nil,parent,"BackdropTemplate");f:SetSize(w,h);f:SetPoint("TOPLEFT",x,y)
 f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
 f:SetBackdropColor(unpack(color or {.045,.045,.048,1}));f:SetBackdropBorderColor(.19,.16,.13,1);return f
end
local function button(parent,value,w,h,x,y,callback,primaryStyle)
 local b=CreateFrame("Button",nil,parent,"BackdropTemplate");b:SetSize(w,h);b:SetPoint("TOPLEFT",x,y)
 b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
 local baseColor=primaryStyle and {.38,.17,.055,1}or{.073,.071,.068,1}
 b:SetBackdropColor(unpack(baseColor));b:SetBackdropBorderColor(primaryStyle and .66 or .24,primaryStyle and .32 or .20,.12,1)
 b.label=label(b,value,10,-(h-12)/2,12)
 b.label:SetWidth(w-20);b.label:SetHeight(16);b.label:SetWordWrap(false)
 b:SetScript("OnEnter",function(self)self:SetBackdropBorderColor(.84,.41,.13,1)end)
 b:SetScript("OnLeave",function(self)self:SetBackdropBorderColor(primaryStyle and .66 or .24,primaryStyle and .32 or .20,.12,1)end)
 b:SetScript("OnClick",callback or function()end);return b
end
local function edit(parent,w,x,y)
 local box=frame(parent,w,30,x,y,{.025,.026,.029,1})
 local e=CreateFrame("EditBox",nil,box);e:SetSize(w-18,24);e:SetPoint("LEFT",9,0)
 e:SetFontObject(GameFontHighlightSmall);pcall(e.SetFont,e,"Fonts\\FRIZQT__.TTF",12,"");e:SetAutoFocus(false);e:SetMaxLetters(100)
 e:SetScript("OnEscapePressed",function(self)self:ClearFocus()end);return e,box
end
local function colorFor(r)
 if r.class=="PRIEST"then return .75,.75,.75 end
 local c=r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
 return c and c.r or .89,c and c.g or .88,c and c.b or .84
end
local function statusColor(value)
 if value=="Pending"then return 1,.72,.30 end
 if value=="Approved"then return .48,.84,.52 end
 if value=="Declined"then return .85,.51,.49 end
 return .77,.75,.70
end
local function note(s)status:SetText(s)end
local function liveRank()
 local value=type(ForeverKoS.GetRankLabel)=="function"and ForeverKoS.GetRankLabel()
 return type(value)=="string"and value or"Real lists"
end
local function source()return InTheBinKoSModernBridge.Rows(active,pvpMode)end
local function filtered()
 local result={}
 for _,r in ipairs(source())do
  local visible=true
  local match=query==""or r.name:lower():find(query,1,true)or(r.reason or ""):lower():find(query,1,true)
  if visible and match then result[#result+1]=r end
 end
 if sortBy=="name"then table.sort(result,function(a,b)return a.name:lower()<b.name:lower()end)end
 return result
end
local function canEdit()return InTheBinKoSModernActions.CanEdit(active)end
local function recordKey(r)
 return r and(r.id or r.key or r.name)
end
local function closeEditor()
 if window.editor then window.editor.name:ClearFocus();window.editor.reason:ClearFocus();window.editor:Hide()end
 if editorShield then editorShield:Hide()end
end
local function updateDetails(r)
 local detailPage=active
 local context=ForeverKoS.SightingContext()
 selected=r
 for _,b in ipairs(detailActions)do b:Hide()end
 for i=1,2 do local b=detailActions[i];b:SetWidth(110);b.label:SetWidth(90);b:ClearAllPoints();b:SetPoint("TOPLEFT",i==1 and 16 or 136,-376)end
 detail.caption:SetText(active=="Users & Access"and"GUILD MEMBER"or"SELECTED ENTRY")
 detail.reasonLabel:SetText(active=="Users & Access"and"LIST ACCESS"or active=="Personal List"and"PRIVATE NOTE"or active=="PvP"and(pvpMode=="Guild"and"TOP OPPONENT"or pvpMode=="KoS slain"and"KILLER"or"BREAKDOWN")or"REASON")
 detail.reasonLabel:SetShown(r~=nil)
 if not r then
  detail.name:SetText("No selection");detail.name:SetTextColor(.7,.68,.63)
  detail.meta:SetText("Choose an entry from the list.");detail.meta:SetTextColor(unpack(palette.muted));detail.section:SetText("");detail.reason:SetText("");detail.last:SetText("");return
 end
 detail.name:SetText(r.name);detail.name:SetTextColor(colorFor(r))
 detail.meta:SetText(active=="Requests"and("Request: "..(r.status or "Pending"))or r.guild and "Guild target"or(active=="Users & Access"and("Rank: "..r.rank))or(r.level and("Level "..r.level.." / "..(r.class or "Player"):lower()))or(active=="PvP"and"World PvP record"or(active=="Personal List"and"Private avoid entry"or"Player target")))
 detail.meta:SetTextColor(statusColor(active=="Requests"and r.status))
 detail.reason:SetText(active=="Users & Access"and r.access or(r.reason or ""))
 detail.section:SetText(active=="PvP"and"PVP RECORD"or active=="Requests"and"REQUESTED BY"or(active=="Users & Access"and"ADDON"or active=="Personal List"and"VISIBILITY"or"LAST SEEN"))
 if active=="Requests"then detail.last:SetText((r.requester or "Unknown").."\n"..(r.status or "Pending"))
 elseif active=="Users & Access"then detail.last:SetText((r.zone=="Not detected"and"Addon not detected"or"Version "..r.zone)..(r.age~=""and("\n"..r.age)or"")..(r.delivery and r.delivery~=""and("\n"..r.delivery)or""))
 elseif active=="Personal List"then detail.last:SetText("Visible only to this character.")
 else detail.last:SetText((r.zone or "Unknown location").."\n"..(r.age or "").."\n"..(r.spotter or ""))end
 if canEdit()then
  detailActions[1].label:SetText("Edit entry");detailActions[1]:Show()
  detailActions[1]:SetScript("OnClick",function()openEditor(r)end)
  detailActions[2].label:SetText("Remove entry");detailActions[2]:Show()
  detailActions[2]:SetScript("OnClick",function()
   if active~=detailPage or ForeverKoS.SightingContext()~=context then refresh();note("List changed. Select the entry again.");return end
   local ok=InTheBinKoSModernActions.Remove(active,r);if ok then selected=nil end;refresh();note(ok and"Entry removed."or"Unable to remove this entry.")
  end)
 elseif active=="Users & Access"and InTheBinKoSModernBridge.CanManageAccess()then
  detailActions[1]:SetWidth(230);detailActions[1].label:SetWidth(210)
  detailActions[1].label:SetText(r.access=="Member"and"Grant list editing"or"Revoke list editing")
  if r.access=="Member"or r.access=="Granted editor"then detailActions[1]:Show()end
  detailActions[1]:SetScript("OnClick",function()if active~=detailPage or ForeverKoS.SightingContext()~=context then refresh();note("Guild changed. Select the member again.");return end;local ok=InTheBinKoSModernActions.Access(r);refresh(true);note(ok and"Access change requested. Recipient confirmation is handled by the addon."or"Access change was not sent.")end)
 elseif active=="Requests"and InTheBinKoSModernBridge.CanManageAccess()and r.status=="Pending"then
  for i,action in ipairs({"Approve request","Decline request"})do
   local approve=i==1;local b=detailActions[i];b:SetWidth(230);b.label:SetWidth(210);b:ClearAllPoints();b:SetPoint("TOPLEFT",16,i==1 and -336 or -376);b.label:SetText(action);b:Show()
   b:SetScript("OnClick",function()
    if active~=detailPage or ForeverKoS.SightingContext()~=context then refresh();note("Guild changed. Select the request again.");return end
    local ok=InTheBinKoSModernActions.Review(r,approve);refresh(true);note(ok and(approve and"Request approved."or"Request declined.")or"Request could not be reviewed.")
   end)
  end
 end
 if active=="Guild List"or active=="KoS Guilds"then
  detailActions[3]:Show();detailActions[3]:SetScript("OnClick",function()local ok=InTheBinKoSModernActions.Pin(active,r.name);note(ok and"Pin requested at the recorded spotter location."or"No usable sighting location for this entry.")end)
 end
end
refresh=function(keepSelection)
 if active=="PvP"and ForeverKoS.WorldPvPTotalsText then subtitle:SetText(ForeverKoS.WorldPvPTotalsText())end
 if active=="PvP"and content and content.headings then content.headings[3]:SetText(pvpMode=="Guild"and"WORLD HKs / UPDATE"or"LAST UPDATE")end
 if active=="Raid Teams"then if InTheBinKoSRaidUI then InTheBinKoSRaidUI.Refresh()end;return end
 if primary then
  primary:SetShown(active=="Guild List"or active=="Personal List"or(active=="KoS Guilds"and canEdit())or active=="Requests"or active=="Users & Access")
  primary.label:SetText(active=="Users & Access"and(type(ForeverKoS.AccessFilterIsEditors)=="function"and ForeverKoS.AccessFilterIsEditors()and"Show addon users"or"Show list editors")or((active=="Requests"or(active=="Guild List"and not InTheBinKoSModernActions.CanEdit("Guild List")))and"Request entry"or"Add entry"))
 end
 for mode,b in pairs(pvpButtons)do
  local on=mode==pvpMode;b:SetBackdropColor(on and .18 or .073,on and .10 or .071,on and .04 or .068,1);b.label:SetTextColor(unpack(on and palette.orange or palette.text))
 end
 local entries=filtered();if content.empty then
  content.empty:SetShown(#entries==0)
  content.empty:SetText(query~=""and"No matching entries.\nTry another search."or(active=="PvP"and"No tracked encounters yet."or"No entries to show."))
 end;local pages=math.max(1,math.ceil(#entries/8));page=math.max(1,math.min(page,pages))
 local currentKey=recordKey(selected);local found
 if keepSelection and currentKey then
  for i,r in ipairs(entries)do if recordKey(r)==currentKey then page=math.floor((i-1)/8)+1;break end end
 end
 for i=(page-1)*8+1,math.min(page*8,#entries)do
  if recordKey(entries[i])==currentKey then found=entries[i];break end
 end
 selected=found or entries[(page-1)*8+1]
 for i,row in ipairs(rows)do
  local r=entries[(page-1)*8+i];if recordKey(row.record)~=recordKey(r)and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(row)then GameTooltip:Hide()end;row:SetShown(r~=nil);row.record=r
  if r then
   local private=active=="Personal List"
   row.name:SetWidth(private and 530 or 246);row.reason:SetWidth(private and 530 or 250)
   row.location:SetShown(not private);row.age:SetShown(not private);row.spotter:SetShown(not private)
   row.name:SetText(r.name);row.name:SetTextColor(colorFor(r));row.reason:SetText(r.reason or "")
   row.location:SetText(r.zone or "");row.age:SetText(r.age or "");row.spotter:SetText(r.spotter or "");row.spotter:SetTextColor(statusColor(active=="Requests"and r.status))
   row.line:SetShown(r==selected);row.tint:SetAlpha(r==selected and .9 or 0)
  end
 end
 local noun=active=="KoS Guilds"and"guild"or active=="Users & Access"and"user"or active=="Requests"and"request"or"entry"
 countLabel:SetText(#entries.." "..(#entries==1 and noun or(noun=="entry"and"entries"or noun.."s")))
 pager:SetText("Page "..page.." / "..pages)
 content.prev:SetEnabled(page>1);content.next:SetEnabled(page<pages)
 updateDetails(selected)
end
local function switchSetting(parent,name,desc,key,y,default)
 local row=frame(parent,796,65,0,y,{.051,.05,.048,1})
 label(row,name,16,-13,13);label(row,desc,16,-36,11,palette.muted,690)
 local b=CreateFrame("CheckButton",nil,row);b:SetSize(36,20);b:SetPoint("TOPRIGHT",-17,-21)
 b.track=fill(b,36,18,0,0,{.22,.22,.21});b.thumb=fill(b,12,12,3,-3,{.86,.86,.82},1,"OVERLAY")
 local function paint()
  local value=prefs()[key];if type(value)~="boolean"then value=default end
  b:SetChecked(value);b.track:SetColorTexture(value and .8 or .22,value and .36 or .22,value and .09 or .21,1)
  b.thumb:ClearAllPoints();b.thumb:SetPoint("TOPLEFT",value and 21 or 3,-3)
 end
 b:SetScript("OnClick",function(self)prefs()[key]=not not self:GetChecked();paint();note("Setting saved.")end)
 settingPainters[#settingPainters+1]=paint;paint();return b
end
openEditor=function(record)
 if not(active=="Requests"or canEdit())then return end
 local editorPage=active
 local editorContext=ForeverKoS.SightingContext()
 closeEditor()
 if not editorShield then
  editorShield=CreateFrame("Button",nil,window);editorShield:SetAllPoints(window);editorShield:SetFrameLevel(window:GetFrameLevel()+29)
  editorShield:SetScript("OnClick",closeEditor)
 end
 editorShield:Show();search:ClearFocus()
 local dialog=window.editor
 if not dialog then
 dialog=frame(window,470,265,305,-190,{.045,.043,.041,1});dialog:SetFrameLevel(window:GetFrameLevel()+30)
 window.editor=dialog;dialog:EnableMouse(true)
 dialog:SetScript("OnHide",function()dialog.name:ClearFocus();dialog.reason:ClearFocus();if editorShield then editorShield:Hide()end end)
 dialog.title=label(dialog,"",20,-20,20)
 dialog.nameLabel=label(dialog,"",22,-62,11,palette.muted)
 dialog.name=edit(dialog,425,22,-81)
 dialog.reasonLabel=label(dialog,"",22,-122,11,palette.muted)
 dialog.reason=edit(dialog,425,22,-141)
 dialog.name:SetScript("OnEscapePressed",closeEditor);dialog.reason:SetScript("OnEscapePressed",closeEditor)
 button(dialog,"Cancel",95,31,202,-207,closeEditor)
 dialog.save=button(dialog,"Save entry",140,31,307,-207,nil,true)
 dialog.target=button(dialog,"Use target",125,31,22,-207,function()
  local name=InTheBinKoSModernActions.Target(active)
  if name then dialog.name:SetText(name);dialog.reason:SetFocus()else note("Target a player with the required name or guild first.")end
 end)
 end
 dialog:Show()
 dialog.title:SetText(record and"Edit entry"or(active=="Requests"and"Request a KoS entry"or"Add entry"))
 dialog.nameLabel:SetText(active=="KoS Guilds"and"Guild name"or"Player name")
 dialog.reasonLabel:SetText(active=="Requests"and"Reason (required)"or"Reason")
 dialog.reason:SetMaxLetters(active=="Personal List"and 160 or 60)
 dialog.name:SetText(record and record.name or "");dialog.reason:SetText(record and record.reason or "")
 dialog.save.label:SetText(active=="Requests"and"Submit request"or"Save entry")
 dialog.save:SetScript("OnClick",function()
  if active~=editorPage or not dialog:IsShown()then return end
  if ForeverKoS.SightingContext()~=editorContext then closeEditor();refresh();note("Guild context changed. Open the editor again.");return end
  local n=dialog.name:GetText():match("^%s*(.-)%s*$"):gsub(" +"," ");local reason=dialog.reason:GetText():match("^%s*(.-)%s*$")
  if n:find("[%c|]")or reason:find("[%c|]")then note("Use plain text for names and reasons.");return end
  if #n>100 or #reason>(active=="Personal List"and 160 or 60)then note("Name or reason is too long.");return end
  if n==""or(active=="Requests"and reason=="")then note("Enter a name"..(active=="Requests"and" and a reason."or"."));return end
  for _,entry in ipairs(source())do
   if (not record or entry.name:lower()~=record.name:lower())and entry.name:lower()==n:lower()then note("That entry already exists.");return end
  end
  local ok,message=InTheBinKoSModernActions.Save(active,n,reason,record)
  if ok then closeEditor();refresh(true)end
  note(message or(ok and"Saved."or"Unable to save. Check the addon chat message."))
 end)
end
selectPage=function(name)
 if name=="Raid Teams"and not(InTheBinKoSRaid and InTheBinKoSRaid.Allowed())then return false end
 if liveView and name=="Users & Access"and not InTheBinKoSModernBridge.CanManageAccess()then return false end
 if not liveView and name=="Users & Access"and not officer then return false end
 if not descriptions[name]then return false end
 closeEditor();if GameTooltip then GameTooltip:Hide()end
 active=name;query="";page=1;selected=nil;sortBy=(name=="Users & Access"or name=="Personal List")and"name"or"recent"
 search:ClearFocus();search:SetText("")
 local usesSearch=name~="PvP"and name~="Settings"and name~="Raid Teams"
 searchBox:SetShown(usesSearch);search:SetShown(usesSearch)
 search:EnableMouse(usesSearch);search:EnableKeyboard(usesSearch)
 sortButton:SetShown(usesSearch)
 status:SetShown(name~="Raid Teams")
 note("")
 if name=="Guild List"or name=="KoS Guilds"then note("Last seen shows the spotter's recorded location.")
 elseif name=="Personal List"then note("Your personal notes are visible only to you.")end
 if name=="Settings"then refreshSettings()end
 title:SetText(name);subtitle:SetText(liveView and name=="Requests"and(InTheBinKoSModernBridge.CanManageAccess()and"Review guild requests or submit a new target."or"Your requests and their current status.")or name=="Requests"and((liveView and InTheBinKoSModernBridge.CanManageAccess()or not liveView and officer)and"Review KoS requests from guild members."or"Your KoS requests and their current status.")or descriptions[name])
 for labelName,b in pairs(nav)do
  b.marker:SetShown(labelName==name)
  b:SetBackdropColor(labelName==name and .17 or .043,labelName==name and .105 or .043,labelName==name and .055 or .044,1)
  b.label:SetTextColor(unpack(labelName==name and palette.orange or {.66,.65,.61}))
 end
 content:SetShown(name~="Settings"and name~="Raid Teams");settings:SetShown(name=="Settings")
 if raidPage then raidPage:SetShown(name=="Raid Teams")end
 content.pvpTabs:SetShown(name=="PvP")
 sortButton.label:SetText(sortBy=="name"and"Sort: Name"or(name=="Requests"and"Sort: Request order"or"Sort: Last seen"))
 sortButton:SetEnabled(name~="Users & Access"and name~="Personal List")
 primary:SetShown(name=="Guild List"or name=="Personal List"or(name=="KoS Guilds"and canEdit())or name=="Requests")
 primary.label:SetText((name=="Requests"or(name=="Guild List"and not InTheBinKoSModernActions.CanEdit("Guild List")))and"Request entry"or"Add entry")
 primary:SetScript("OnClick",function()if name=="Users & Access"then if ForeverKoS.ToggleAccessFilter then ForeverKoS.ToggleAccessFilter()end;refresh();return end;if name=="Guild List"and not InTheBinKoSModernActions.CanEdit("Guild List") then selectPage("Requests")end;openEditor()end)
 local headings=name=="Users & Access"and{"PLAYER / RANK","VERSION","ACCESS"}or(name=="Requests"and{"TARGET / REASON","REQUESTED BY","STATUS"}or(name=="PvP"and{"PLAYER / RECORD","TOTALS","LAST UPDATE"}or{"NAME / REASON","LAST SEEN","SPOTTED BY"}))
 for i,f in ipairs(content.headings)do f:SetText(name=="Personal List"and(i==1 and"PLAYER / PRIVATE NOTE"or"")or headings[i])end
 if name=="Users & Access"then ForeverKoS.RequestAddonUsers()end
 if name=="PvP"then ForeverKoS.RequestPvPLeaderboard()end
 refresh();return true
end
function api.Create(parent,replay,close)
 if window then return window end
 window=CreateFrame("Frame","InTheBinKoSModernModernUI",parent);window:SetAllPoints(parent)
 fill(window,190,H,0,0,{.035,.036,.038});fill(window,1,H,190,0,{.23,.17,.11})
 local logo=window:CreateTexture(nil,"ARTWORK");logo:SetTexture("Interface\\AddOns\\InTheBinKoS\\Media\\Modern\\GuildMark.tga");logo:SetBlendMode("ADD");logo:SetSize(42,42);logo:SetPoint("TOPLEFT",16,-21)
 label(window,"<in the bin>",63,-27,17,palette.orange);label(window,"KoS List",64,-51,13,palette.muted)
 local watermark=window:CreateTexture(nil,"BACKGROUND")
 watermark:SetTexture("Interface\\AddOns\\InTheBinKoS\\Media\\Modern\\GuildMark.tga")
 watermark:SetSize(310,310);watermark:SetPoint("TOPLEFT",355,-285);watermark:SetBlendMode("ADD");watermark:SetAlpha(.035)
 label(window,"LISTS",20,-106,9,{.42,.40,.36})
 local choices={{"Guild List",-126},{"Personal List",-166},{"KoS Guilds",-206},{"Requests",-286},{"Users & Access",-326},{"Raid Teams",-366},{"PvP",-446},{"Settings",-486}}
 label(window,"GUILD",20,-266,9,{.42,.40,.36});label(window,"OTHER",20,-426,9,{.42,.40,.36})
 for _,choice in ipairs(choices)do
  local name=choice[1];local b=button(window,name,167,34,12,choice[2],function()selectPage(name)end)
  local function paint(hover)
   local on=active==name
   b:SetBackdropColor(on and .17 or(hover and .073 or .043),on and .105 or(hover and .065 or .043),on and .055 or(hover and .052 or .044),1)
   b:SetBackdropBorderColor(0,0,0,0)
  end
  b:SetScript("OnEnter",function()paint(true)end);b:SetScript("OnLeave",function()paint(false)end)
  b:SetBackdropBorderColor(0,0,0,0);b.marker=fill(b,2,22,0,-6,palette.orange,1,"OVERLAY");b.marker:Hide();nav[name]=b
 end
 fill(window,150,1,20,-548,{.19,.16,.12})
 identityLabel=label(window,"Decessuss Reaper",20,-569,12,nil,156)
 identityLabel:SetHeight(18);identityLabel:SetWordWrap(false)
 window.rank=label(window,"Ibis / Officer view",20,-591,10,palette.muted,156)
 window.rank:SetHeight(30)
 roleButton=button(window,"",156,31,17,-618);roleButton:Hide()
 modeButton=button(window,"Nearby panel",156,28,17,-655,function()ForeverKoS.ToggleNearby()end)
 label(window,"",21,-690,9,{.50,.36,.21})
 title=label(window,"Guild List",214,-26,27,{.96,.94,.89})
 subtitle=label(window,descriptions[active],215,-64,11,palette.muted,650)
 button(window,"Replay intro",116,30,887,-24,replay)
 button(window,"Refresh",116,30,760,-24,function()
  if active=="Raid Teams"then InTheBinKoSRaidUI.Refresh();return
  elseif active=="Users & Access"then ForeverKoS.RequestAddonUsers()
  elseif active=="PvP"then ForeverKoS.RequestPvPLeaderboard()
  elseif active=="Settings"then refreshSettings()
  elseif active~="Personal List"then ForeverKoS.Sync()end
  refresh(true);note("Refresh requested.")
 end)
 button(window,"X",32,30,1019,-24,close)
 fill(window,840,1,214,-91,{.23,.18,.12})
 content=CreateFrame("Frame",nil,window);content:SetAllPoints(window)
 search,searchBox=edit(content,344,214,-113)
 local searchHint=label(searchBox,"Search name or reason...",10,-9,11,palette.muted)
 search:SetScript("OnTextChanged",function(self)
  if active=="PvP"or active=="Settings"or active=="Raid Teams"then
   query="";if self:GetText()~=""then self:SetText("")end;self:ClearFocus();return
  end
  query=self:GetText():lower();searchHint:SetShown(query=="");page=1;refresh()
 end)
 sortButton=button(content,"Sort: Last seen",183,30,582,-113,function()sortBy=sortBy=="recent"and"name"or"recent";sortButton.label:SetText(sortBy=="name"and"Sort: Name"or(active=="Requests"and"Sort: Request order"or"Sort: Last seen"));refresh()end)
 primary=button(content,"Add entry",262,30,792,-113,function()openEditor()end,true)
 fill(content,554,29,214,-164,{.10,.077,.052})
 content.headings={label(content,"NAME / REASON",226,-173,10,{.74,.59,.38}),label(content,"LAST SEEN",494,-173,10,{.74,.59,.38}),label(content,"SPOTTED BY",634,-173,10,{.74,.59,.38})}
 rows={}
 for i=1,8 do
  local row=CreateFrame("Button",nil,content);row:SetSize(554,49);row:SetPoint("TOPLEFT",214,-197-(i-1)*50)
  fill(row,554,49,0,0,i%2==0 and{.078,.075,.069}or{.040,.041,.043})
  row.tint=fill(row,554,49,0,0,{.16,.095,.045},0,"ARTWORK");row.line=fill(row,2,43,0,-2,palette.orange,1,"ARTWORK")
  row.name=label(row,"",12,-6,14,nil,246);row.reason=label(row,"",12,-29,12,palette.muted,250)
  row.location=label(row,"",280,-8,12,{.82,.79,.73},130);row.age=label(row,"",280,-29,12,palette.muted,130)
  row.spotter=label(row,"",420,-12,12,{.77,.75,.70},122)
  row.name:SetHeight(19);row.name:SetWordWrap(false)
  row.reason:SetHeight(17);row.reason:SetWordWrap(false)
  row.location:SetHeight(17);row.location:SetWordWrap(false)
  row.age:SetHeight(17);row.age:SetWordWrap(false);row.spotter:SetHeight(30)
  row:SetScript("OnEnter",function(self)
   local r=self.record;if not r or not GameTooltip then return end
   GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(r.name)
   if r.reason and r.reason~=""then GameTooltip:AddLine(r.reason,.85,.83,.77,true)end
   if r.zone and r.zone~=""then GameTooltip:AddLine(r.zone,.72,.70,.65,true)end
   if r.spotter and r.spotter~=""then GameTooltip:AddLine(r.spotter,.72,.70,.65,true)end
   GameTooltip:Show()
  end)
  row:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
  row:SetScript("OnClick",function(self)selected=self.record;refresh()end);rows[i]=row
 end
 content.empty=label(content,"No matching entries.\nTry another search.",226,-255,13,palette.muted,530)
 content.empty:SetJustifyH("CENTER");content.empty:Hide()
 countLabel=label(content,"",214,-607,11,palette.muted)
 content.prev=button(content,"<",30,28,575,-598,function()page=page-1;refresh()end)
 pager=label(content,"Page 1 / 1",620,-607,11,palette.muted)
 content.next=button(content,">",30,28,738,-598,function()page=page+1;refresh()end)
 detail=frame(content,262,422,792,-164,{.057,.052,.044,1})
 detail.caption=label(detail,"SELECTED ENTRY",16,-17,10,{.69,.49,.26})
 detail.name=label(detail,"",16,-49,18,nil,228);detail.name:SetHeight(48)
 detail.meta=label(detail,"",16,-102,12,palette.muted,225)
 detail.reasonLabel=label(detail,"REASON",16,-141,10,{.68,.50,.31});detail.reason=label(detail,"",16,-162,14,nil,226);detail.reason:SetHeight(65)
 detail.section=label(detail,"LAST SEEN",16,-246,10,{.68,.50,.31})
 detail.last=label(detail,"",16,-267,12,{.82,.79,.73},226);detail.last:SetHeight(66)
 detailActions={button(detail,"Edit entry",110,30,16,-376),button(detail,"Remove entry",110,30,136,-376),button(detail,"Pin last seen",230,30,16,-336)}
 content.pvpTabs=CreateFrame("Frame",nil,content);content.pvpTabs:SetSize(554,31);content.pvpTabs:SetPoint("TOPLEFT",214,-113)
 fill(content.pvpTabs,554,31,0,0,{.025,.026,.029})
 for i,name in ipairs({"Top kills","Most deaths","Recent","Guild","KoS slain"})do
  pvpButtons[name]=button(content.pvpTabs,name,110,30,(i-1)*111,0,function()pvpMode=name;selected=nil;query="";page=1;refresh();note(name=="Guild"and"Tracked PvP totals and available World HKs."or name=="KoS slain"and"Guild kills against listed KoS players."or"Wins include killing blows and assists.")end)
 end
 settings=CreateFrame("Frame",nil,window);settings:SetSize(840,540);settings:SetPoint("TOPLEFT",214,-112)
 label(settings,"SIGHTING ALERTS",0,-4,10,palette.orange)
 switchSetting(settings,"Sound","Play the enemy-spotted sound.","sound",-29,true)
 switchSetting(settings,"Sighting alerts","Show sighting notifications in chat and the aura.","alerts",-100,true)
 switchSetting(settings,"Only hear sightings in my zone","Hear your own sightings and reports from spotters in your zone.","sameZone",-171,false)
 label(settings,"DISPLAY",0,-264,10,palette.orange)
 switchSetting(settings,"Auto-fade nearby panel","Fade the panel when empty and the mouse is away.","autoFade",-288,true)
 switchSetting(settings,"PvP records in tooltips","Show your wins and losses on enemy player tooltips.","tooltips",-359,true)
 local opacityRow=frame(settings,796,76,0,-434,{.051,.05,.048,1})
 label(opacityRow,"Faded nearby opacity",16,-13,13)
 label(opacityRow,"Empty panel only; hovered and populated panels stay fully visible.",16,-48,10,palette.muted)
 local value=label(opacityRow,"20%",710,-19,13,palette.orange)
 local slider=CreateFrame("Slider",nil,opacityRow);slider:SetSize(305,18);slider:SetPoint("TOPLEFT",360,-18)
 slider:SetOrientation("HORIZONTAL");slider:SetMinMaxValues(5,100);slider:SetValueStep(1)
 if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true)end
 fill(slider,305,3,0,-7,{.26,.25,.22})
 slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
 local thumb=slider:GetThumbTexture();if thumb then thumb:SetSize(10,18);thumb:SetVertexColor(1,.56,.19)end
 local settingRefresh=false
 slider:SetScript("OnValueChanged",function(_,v)v=math.max(5,math.min(100,math.floor(v+.5)));if not settingRefresh then prefs().nearbyOpacity=v end;value:SetText(v.."%")end)
 refreshSettings=function()
  for _,paint in ipairs(settingPainters)do paint()end
  settingRefresh=true;local v=tonumber(prefs().nearbyOpacity)or 20;if v~=v then v=20 end;slider:SetValue(math.max(5,math.min(100,v)));settingRefresh=false
 end
 local initialOpacity=tonumber(prefs().nearbyOpacity)or 20
 if initialOpacity~=initialOpacity then initialOpacity=20 end
 slider:SetValue(math.max(5,math.min(100,initialOpacity)))
 label(settings,"Settings apply to your current addon.",0,-525,10,palette.muted)
 fill(window,840,1,214,-653,{.20,.16,.11})
 window:SetScript("OnHide",function()search:ClearFocus();closeEditor();if GameTooltip then GameTooltip:Hide()end end)
 raidPage=InTheBinKoSRaidUI.Create(window)
 local elapsed=0
 window:SetScript("OnUpdate",function(_,delta)
  if not liveView then return end
  if not InTheBinKoSModernBridge.Available()then note("Addon data is not available yet.");return end
  elapsed=elapsed+delta;if elapsed<2 then return end;elapsed=0
  local allowed=InTheBinKoSModernBridge.CanManageAccess()
  nav["Users & Access"]:SetShown(allowed)
  nav["Raid Teams"]:SetShown(InTheBinKoSRaid.Allowed())
  if active=="Raid Teams"and not InTheBinKoSRaid.Allowed()then selectPage("Guild List");return end
  officer=allowed
  local _,me=ForeverKoS.SightingContext()
  if type(me)~="string"and type(ForeverKoS.UnitCharacterName)=="function"then me=ForeverKoS.UnitCharacterName("player")end
  identityLabel:SetText(type(me)=="string"and me or"Character unavailable")
  window.rank:SetText(liveRank().."\n"..(InTheBinKoSModernActions.CanEdit("Guild List")and"List editing enabled"or"Member access"))
  if active=="Users & Access"and not allowed then selectPage("Guild List")
  elseif active~="Settings"then refresh(true)end
 end)
 status=label(window,"",214,-673,11,palette.muted,830)
 window:SetScript("OnMouseWheel",function(_,delta)if active~="Settings"and active~="Raid Teams"and not(window.editor and window.editor:IsShown())then page=page+(delta<0 and 1 or-1);refresh()end end);window:EnableMouseWheel(true)
 api.SetLiveView(true)
 return window
end
function api.Navigate(name)return selectPage(name)end
function api.Rows()return filtered()end
function api.State()return active,officer,page,selected end
function api.Search(value)value=tostring(value or "");if active=="PvP"or active=="Settings"or active=="Raid Teams"then return false end;search:SetText(value);query=value:lower();page=1;refresh();return true end
function api.Select(index)if type(index)~="number"or index<1 or index~=math.floor(index)then return false end;selected=filtered()[index];if selected then page=math.floor((index-1)/8)+1 end;refresh()end

function api.SetLiveView(value)
 value=true
 if value and not(InTheBinKoSModernBridge and InTheBinKoSModernBridge.Available())then note("Enable InTheBinKoS to view your real lists.");return false end
 liveView=not not value
 closeEditor()
 roleButton:Hide()
 nav["Raid Teams"]:SetShown(InTheBinKoSRaid.Allowed())
 nav["Users & Access"]:SetShown(liveView and InTheBinKoSModernBridge.CanManageAccess()or not liveView and officer);nav["PvP"]:Show()
 window.rank:SetText(liveView and (liveRank().."\n"..(InTheBinKoSModernActions.CanEdit("Guild List")and"List editing enabled"or"Member access"))or(officer and"Ibis / Officer view"or"Trash / Member view"))
 if active=="Users & Access"and((liveView and not InTheBinKoSModernBridge.CanManageAccess())or(not liveView and not officer))then active="Guild List"end
 selectPage(active)
 modeButton.label:SetText("Nearby panel")
 local me
 if liveView then local db;db,me=ForeverKoS.SightingContext();if type(me)~="string"and type(ForeverKoS.UnitCharacterName)=="function"then me=ForeverKoS.UnitCharacterName("player")end end
 identityLabel:SetText(type(me)=="string"and me or(liveView and"Character unavailable"or"Decessuss Reaper"))

 return true
end
