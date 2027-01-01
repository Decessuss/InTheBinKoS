-- Officer-only, local, copy/paste backup panel. Never transmits backup text.
local api=ForeverKoS;local sec=api.Security
local frame,edit,status,preview,restore,scope,confirmedText,confirmedClock,backupIndex
local function reset()
 confirmedText=nil;confirmedClock=nil
 if restore then restore:Disable()end
end
local function text(s)status:SetText(s or "")end
local function authorised()
 if not scope or api.SightingContext()~=scope or not sec.CanRestore(scope)then reset();text("Guild or permissions changed. Reopen this panel as an officer.");return false end
 return true
end
local function button(parent,label,x,w,fn)
 local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate");b:SetSize(w,25);b:SetPoint("BOTTOMLEFT",x,16);b:SetText(label);b:SetScript("OnClick",fn);return b
end
local function create()
 frame=CreateFrame("Frame","InTheBinKoSSecurityPanel",UIParent,"BackdropTemplate");frame:SetSize(650,440);frame:SetPoint("CENTER");frame:SetFrameStrata("DIALOG");frame:SetMovable(true);frame:EnableMouse(true);frame:RegisterForDrag("LeftButton");frame:SetScript("OnDragStart",frame.StartMoving);frame:SetScript("OnDragStop",frame.StopMovingOrSizing);frame:SetClampedToScreen(true)
 if frame.SetBackdrop then frame:SetBackdrop({bgFile="Interface\\ChatFrame\\ChatFrameBackground",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=14,insets={left=3,right=3,top=3,bottom=3}});frame:SetBackdropColor(.07,.07,.09,.98)end
 local title=frame:CreateFontString(nil,"OVERLAY","GameFontNormalLarge");title:SetPoint("TOPLEFT",20,-20);title:SetText("Guild KoS backup & recovery")
 local close=CreateFrame("Button",nil,frame,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-5,-5)
 local tip=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");tip:SetPoint("TOPLEFT",20,-52);tip:SetWidth(600);tip:SetJustifyH("LEFT");tip:SetText("Export or paste guild character/guild rules only. Private notes, sightings, PvP and access grants are excluded. Restore creates new edits and removals; it does not rewind history. Keep exports private.")
 local scroll=CreateFrame("ScrollFrame",nil,frame,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",20,-108);scroll:SetPoint("BOTTOMRIGHT",-39,102)
 edit=CreateFrame("EditBox",nil,scroll);edit:SetMultiLine(true);edit:SetFontObject(ChatFontNormal);edit:SetAutoFocus(false);edit:SetWidth(575);edit:SetHeight(220);edit:SetMaxLetters(800000);scroll:SetScrollChild(edit)
 edit:SetScript("OnTextChanged",function()reset()end);edit:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
 status=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");status:SetPoint("BOTTOMLEFT",20,54);status:SetWidth(610);status:SetJustifyH("LEFT")
 button(frame,"Export / copy",16,108,function()
  if not authorised()then return end;local out,err=sec.Export(scope);if not out then text(err);return end;edit:SetText(out);edit:SetFocus();edit:HighlightText();text("Copy the selected text to your private backup file (Ctrl+C).")
 end)
 button(frame,"Save local",130,100,function()
  if not authorised()then return end;local index,err=sec.Backup(scope);text(index and "Saved a private rolling snapshot (up to five)." or err)
 end)
 button(frame,"Cycle local",236,105,function()
  if not authorised()then return end;local backups=sec.State(scope).backups;if #backups==0 then text("No saved snapshot.");return end;backupIndex=(backupIndex and backupIndex>1) and backupIndex-1 or #backups;local row=backups[backupIndex];edit:SetText(row.text);text("Local snapshot "..backupIndex.." / "..#backups.." ("..date("%Y-%m-%d %H:%M",row.stamp).."). Preview before restoring.")
 end)
 preview=button(frame,"Preview restore",347,128,function()
  if not authorised()then return end;local raw=edit:GetText();local plan,changes,deletes=sec.Parse(scope,raw);if not plan then reset();text(changes);return end
  confirmedText=raw;confirmedClock=scope.clock;restore:Enable();text("Restore will make "..changes.." additions/edits and "..deletes.." removals. A new pre-restore snapshot is saved. Click Confirm restore.")
 end)
 restore=button(frame,"Confirm restore",481,150,function()
  if not authorised()then return end;local raw=edit:GetText();if confirmedText~=raw or confirmedClock~=scope.clock then reset();text("Backup or guild list changed; preview again.");return end
  reset();local ok,result=sec.Restore(scope,raw,true);text(ok and ("Restored "..result.." changed records; new edits queued for sync.") or result)
 end)
 reset();frame:SetScript("OnHide",function()edit:ClearFocus();edit:SetText("");scope=nil;reset()end)
 if UISpecialFrames then table.insert(UISpecialFrames,"InTheBinKoSSecurityPanel")end
end
function api.OpenSecurityPanel()
 local db=api.SightingContext();if not sec.CanRestore(db)then print("KoS backup requires current guild officer access.");return end
 if not frame then create()end;scope=db;backupIndex=nil;edit:SetText("");reset();text("Export the current lists, paste a backup, or save a local snapshot.");frame:Show()
end
local slash=SlashCmdList.FOREVERKOS
SlashCmdList.FOREVERKOS=function(input)
 local cmd=input:match("^(%S*)")
 if cmd=="backup"then return api.OpenSecurityPanel()end
 if cmd=="audit"then
  local db=api.SightingContext();if not sec.CanRestore(db)then print("KoS audit requires officer access.");return end
  local rows=sec.State(db).audit;print("KoS audit: latest "..math.min(15,#rows).." entries (local).")
  for i=math.max(1,#rows-14),#rows do local r=rows[i];print(date("%Y-%m-%d %H:%M",r.stamp).." "..r.action.." / "..r.field.." / "..(r.name or "").." / "..(r.actor or "Unknown"))end;return
 end
 return slash(input)
end
