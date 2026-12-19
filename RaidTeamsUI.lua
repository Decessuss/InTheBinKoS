local raid=InTheBinKoSRaid
local ui={};InTheBinKoSRaidUI=ui
local window,teamName,paste,master,loot,summary,message,invite,teamPicker,masterPicker
local page=1;local currentNames={};local rows={};local selectedMaster
local function label(parent,text,x,y,size,width)
 local f=parent:CreateFontString(nil,"OVERLAY");f:SetFont("Fonts\\FRIZQT__.TTF",size or 12,"");f:SetPoint("TOPLEFT",x,y);f:SetJustifyV("TOP");f:SetText(text);f:SetTextColor(.85,.83,.77)
 if width then f:SetWidth(width);f:SetJustifyH("LEFT")end;return f
end
local function box(parent,w,h,x,y)
 local f=CreateFrame("Frame",nil,parent,"BackdropTemplate");f:SetSize(w,h);f:SetPoint("TOPLEFT",x,y)
 f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});f:SetBackdropColor(.035,.035,.037,1);f:SetBackdropBorderColor(.26,.20,.13,1);return f
end
local function button(parent,text,w,x,y,fn)
 local b=CreateFrame("Button",nil,parent,"BackdropTemplate");b:SetSize(w,28);b:SetPoint("TOPLEFT",x,y)
 b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
 b.label=label(b,text,10,-7,12,w-20);b.label:SetHeight(16);b.label:SetWordWrap(false);b.label:SetJustifyH("CENTER");b:SetFontString(b.label);b:SetText(text)
 b.primary=text=="Invite Team"
 local function paint(hover)
  b:SetBackdropColor(b.primary and .38 or(hover and .15 or .10),b.primary and .17 or(hover and .125 or .085),b.primary and .055 or(hover and .09 or .065),1)
  b:SetBackdropBorderColor(hover and 1 or(b.primary and .72 or .40),hover and .55 or(b.primary and .36 or .29),hover and .20 or .15,1)
 end
 b:SetScript("OnEnter",function()paint(true)end);b:SetScript("OnLeave",function()paint(false)end)
 b:SetScript("OnClick",fn);paint(false);return b
end
local function input(parent,w,x,y)
 local f=box(parent,w,29,x,y);local e=CreateFrame("EditBox",nil,f);e:SetSize(w-16,25);e:SetPoint("LEFT",8,0);e:SetFont("Fonts\\FRIZQT__.TTF",12,"");e:SetAutoFocus(false);e:EnableMouse(true);e:EnableKeyboard(true);f:EnableMouse(true);f:SetScript("OnMouseDown",function()e:SetFocus()end);e:SetMaxLetters(50);e:SetScript("OnEscapePressed",function(self)self:ClearFocus()end);return e
end
local function note(text)message:SetText(text or raid.Notice())end
local function names()
 local parsed,problem=raid.Parse(paste:GetText());return parsed or{},problem
end
local popup
local function picker(anchor,values,onSelect)
 paste:ClearFocus();teamName:ClearFocus()
 if not popup then
  popup=box(window,300,307,0,0);popup:SetFrameLevel(window:GetFrameLevel()+30);popup:EnableMouse(true);popup.entries={}
  local function draw()
   local visible=math.min(8,math.max(0,#popup.values-popup.offset));local footer=16+visible*31
   popup:SetHeight(footer+38)
   local paged=#popup.values>8
   popup.prev:SetShown(paged);popup.next:SetShown(paged)
   popup.prev:SetEnabled(popup.offset>0);popup.next:SetEnabled(popup.offset+8<#popup.values)
   for _,b in ipairs({popup.prev,popup.next,popup.close})do b:ClearAllPoints()end
   popup.prev:SetPoint("TOPLEFT",10,-footer);popup.next:SetPoint("TOPLEFT",55,-footer)
   popup.close:SetPoint("TOPLEFT",paged and 193 or 10,-footer);popup.close:SetWidth(paged and 95 or 278);popup.close.label:SetWidth(paged and 75 or 258)
   for i,b in ipairs(popup.entries)do local value=popup.values[popup.offset+i];b:SetShown(value~=nil);if value then b:SetText(value);b.value=value end end
  end
  popup.draw=draw
  for i=1,8 do local b=button(popup,"",278,10,-8-(i-1)*31,function(self)popup.choose(self.value);popup:Hide()end);popup.entries[i]=b end
  popup.prev=button(popup,"<",40,10,-267,function()popup.offset=math.max(0,popup.offset-8);draw()end)
  popup.next=button(popup,">",40,55,-267,function()if popup.offset+8<#popup.values then popup.offset=popup.offset+8 end;draw()end)
  popup.close=button(popup,"Close",95,193,-267,function()popup:Hide()end)
 end
 popup.values=values;popup.choose=onSelect;popup.offset=0;popup:ClearAllPoints()
 if anchor==master then popup:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,2)else popup:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-2)end
 popup.draw();popup:Show();return popup
end
local function closePickers()
 if teamPicker then teamPicker:Hide()end;if masterPicker then masterPicker:Hide()end
end
function ui.Load(team)
 if not team then return end
 teamName:SetText(team.name);paste:SetText(table.concat(team.names,"\n"));selectedMaster=team.master;loot:SetChecked(team.loot);if ui.PaintLoot then ui.PaintLoot()end;page=1;ui.Refresh()
end
function ui.Refresh()
 if not window or not window:IsShown()then return end
 if not raid.Allowed()then window:Hide();return end
 currentNames=names();local pages=math.max(1,math.ceil(#currentNames/10));page=math.max(1,math.min(page,pages))
 summary:SetText(#currentNames..(#currentNames==1 and" player / Page "or" players / Page ")..page.." of "..pages)
 master:SetText(selectedMaster or"Choose Master Looter")
 for i,row in ipairs(rows)do local name=currentNames[(page-1)*10+i];row:SetShown(name~=nil);if name then row.name:SetText(name);row.status:SetText(raid.Status(name))end end
 invite:SetText(raid.NeedsConversion()and"Convert & Continue"or raid.Running()and"Stop Invites"or"Invite Team")
 note()
end
function ui.Create(parent)
 if window then return window end
 window=CreateFrame("Frame",nil,parent);window:SetAllPoints(parent);window:SetScript("OnHide",function()closePickers();if paste then paste:ClearFocus();teamName:ClearFocus()end end)
 label(window,"Team name",214,-112,12);teamName=input(window,285,214,-134)
 button(window,"Save Team",125,512,-134,function()
  local ok,problem=raid.Save(teamName:GetText(),paste:GetText(),selectedMaster,loot:GetChecked());note(ok and raid.Notice()or problem);if ok then closePickers()end
 end)
 local load=button(window,"Saved Teams",190,650,-134,function(self)
  closePickers();local values=raid.Teams();if #values==0 then note("No saved teams yet.");return end
  teamPicker=picker(self,values,function(name)ui.Load(raid.Team(name))end)
 end)
 load.label:SetWidth(145);label(load,"v",168,-8,11,12):SetTextColor(1,.55,.2)
 label(window,"Paste OXM names (one full name per line)",214,-183,12)
 local area=box(window,385,330,214,-207)
 local scroll=CreateFrame("ScrollFrame",nil,area);scroll:SetPoint("TOPLEFT",9,-9);scroll:SetPoint("BOTTOMRIGHT",-29,9)
 local scrollRange=0
 local bar=CreateFrame("Slider",nil,area);bar:SetSize(9,312);bar:SetPoint("TOPRIGHT",-7,-9);bar:SetOrientation("VERTICAL");bar:SetMinMaxValues(0,1);bar:SetValueStep(18)
 local track=bar:CreateTexture(nil,"BACKGROUND");track:SetAllPoints();track:SetColorTexture(.12,.11,.10,1)
 bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8");local thumb=bar:GetThumbTexture();if thumb then thumb:SetSize(9,30);thumb:SetVertexColor(.74,.36,.12)end
 bar:SetScript("OnValueChanged",function(_,value)scroll:SetVerticalScroll(math.max(0,math.min(scrollRange,value)))end)
 scroll:EnableMouseWheel(true);scroll:SetScript("OnMouseWheel",function(_,delta)bar:SetValue(math.max(0,math.min(scrollRange,(bar:GetValue()or 0)-delta*36)))end)
 bar:Hide()
 paste=CreateFrame("EditBox",nil,scroll);paste:SetMultiLine(true);paste:SetAutoFocus(false);paste:SetFont("Fonts\\FRIZQT__.TTF",13,"");paste:SetWidth(340);paste:SetHeight(312);paste:SetMaxLetters(16000);paste:EnableMouse(true);paste:EnableKeyboard(true);paste:SetTextInsets(2,2,2,2);paste:SetJustifyH("LEFT")
 scroll:SetScrollChild(paste);paste:SetPoint("TOPLEFT",scroll,"TOPLEFT",0,0)
 local function focusPaste()closePickers();paste:SetFocus()end
 area:EnableMouse(true);scroll:EnableMouse(true)
 area:SetScript("OnMouseDown",focusPaste);scroll:SetScript("OnMouseDown",focusPaste);paste:SetScript("OnMouseDown",focusPaste)
 local hint=area:CreateFontString(nil,"OVERLAY");hint:SetFont("Fonts\\FRIZQT__.TTF",11,"");hint:SetPoint("TOPLEFT",10,-9);hint:SetText("Click here, then press Ctrl+V");hint:SetTextColor(.65,.63,.58)
 -- The hint is a texture-layer object, so clicks still reach the input.

 paste:SetScript("OnTextChanged",function(self)
  local text=self:GetText();hint:SetShown(text=="")
  local lines=0;for line in(text.."\n"):gmatch("([^\n]*)\n")do lines=lines+math.max(1,math.ceil(#line/38))end
  self:SetHeight(math.max(312,lines*18+8));scrollRange=math.max(0,math.max(312,lines*18+8)-312);bar:SetMinMaxValues(0,math.max(1,scrollRange));bar:SetValue(math.min(bar:GetValue()or 0,scrollRange));bar:SetShown(scrollRange>0);scroll:UpdateScrollChildRect()
  if summary then page=1;ui.Refresh()end
 end);paste:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
 label(window,"PLAYER",621,-183,11);label(window,"STATUS",866,-183,11)
 for i=1,10 do
  local r=box(window,430,29,621,-207-(i-1)*33);r.name=label(r,"",9,-8,12,225);r.name:SetHeight(17);r.name:SetWordWrap(false)
  r.status=label(r,"",247,-8,11,174);r.status:SetHeight(17);r.status:SetWordWrap(false);rows[i]=r
 end
 summary=label(window,"",621,-545,11,330)
 button(window,"<",35,968,-539,function()page=page-1;ui.Refresh()end);button(window,">",35,1009,-539,function()page=page+1;ui.Refresh()end)
 loot=CreateFrame("CheckButton",nil,window,"BackdropTemplate");loot:SetSize(36,20);loot:SetPoint("TOPLEFT",214,-564)
 loot:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});loot:SetBackdropColor(.14,.14,.13,1);loot:SetBackdropBorderColor(.24,.20,.12,1)
 local toggle=loot:CreateTexture(nil,"ARTWORK");toggle:SetSize(12,12)
 local function paintLoot()
  toggle:ClearAllPoints();toggle:SetPoint("LEFT",loot:GetChecked()and 20 or 4,0);toggle:SetColorTexture(loot:GetChecked()and 1 or .68,loot:GetChecked()and .51 or .67,loot:GetChecked()and .16 or .63,1)
 end
 loot:SetScript("OnClick",paintLoot);loot:SetScript("OnShow",paintLoot);ui.PaintLoot=paintLoot;paintLoot()
 label(window,"Set Master Looter",261,-568,12)
 master=button(window,"Choose Master Looter",270,214,-599,function(self)
  closePickers();local values=names();if #values==0 then note("Paste a roster first.");return end
  masterPicker=picker(self,values,function(name)selectedMaster=name;master:SetText(name)end)
 end)
 master.label:SetJustifyH("LEFT");master.label:SetWidth(225);label(master,"v",245,-8,11,12):SetTextColor(1,.55,.2)
 invite=button(window,"Invite Team",220,830,-599,function(_,mouseButton)
  closePickers();paste:ClearFocus();teamName:ClearFocus()
  if mouseButton=="RightButton"and raid.Running()then raid.Stop();return end
  if raid.NeedsConversion()then local ok,problem=raid.Convert();if not ok then note(problem)end;return end
  if raid.Running()then raid.Stop();return end
  local ok,problem=raid.Save(teamName:GetText(),paste:GetText(),selectedMaster,loot:GetChecked())
  if not ok then note(problem);return end
  local started,reason=raid.Start(raid.Team(teamName:GetText():match("^%s*(.-)%s*$")),true);if not started then note(reason)end;ui.Refresh()
 end)
 invite:RegisterForClicks("LeftButtonUp","RightButtonUp")
 message=label(window,"",621,-569,11,430);message:SetHeight(27)
 window:SetScript("OnShow",ui.Refresh)
 teamName:SetText("Raid Team");local team=raid.Team();if team then ui.Load(team)end
 window:Hide();return window
end
