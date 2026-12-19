-- Local modern window and intro; existing core owns all communications.
local root,body,splash,fadeVeil
local firstOpen=true
local age=0
local updateRig
local function fitWindow()
 if not root then return end
 local width=UIParent.GetWidth and UIParent:GetWidth()
 local height=UIParent.GetHeight and UIParent:GetHeight()
 if type(width)=="number"and type(height)=="number"and width>0 and height>0 then
  root:SetScale(math.min(1,math.max(.1,(width-24)/1080),math.max(.1,(height-24)/700)))
 end
end
local function animateBird(t)if updateRig then updateRig(t)end end
local function panel(parent,w,h,x,y,r,g,b,a)
 local t=parent:CreateTexture(nil,"BACKGROUND");t:SetColorTexture(r,g,b,a or 1)
 t:SetSize(w,h);t:SetPoint("TOPLEFT",x,y);return t
end
local function finishSplash()
 splash:Hide();splash:SetAlpha(1);if fadeVeil then fadeVeil:SetAlpha(0)end;body:Show()
end
local function startSplash()
 age=0;animateBird(0);body:Hide();splash:SetAlpha(1);fadeVeil:SetAlpha(1);splash:Show()
end
local function create()
 if root then return end
 root=CreateFrame("Frame","InTheBinKoSModernWindow",UIParent,"BackdropTemplate")
 root:SetSize(1080,700);root:SetPoint("CENTER");root:SetFrameStrata("DIALOG")
 fitWindow()
 root:SetClampedToScreen(true);root:SetMovable(true);root:EnableMouse(true);root:RegisterForDrag("LeftButton")
 root:SetScript("OnDragStart",root.StartMoving);root:SetScript("OnDragStop",root.StopMovingOrSizing)
 root:SetScript("OnHide",function(self)self:StopMovingOrSizing()end)
 root:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
 root:SetBackdropColor(.025,.026,.03,1);root:SetBackdropBorderColor(.44,.28,.13,1)
 table.insert(UISpecialFrames,"InTheBinKoSModernWindow")
 body=InTheBinKoSModernUI.Create(root,startSplash,function()root:Hide()end)
 splash=CreateFrame("Button",nil,root);splash:SetAllPoints();splash:SetFrameLevel(body:GetFrameLevel()+20)
 panel(splash,1078,698,1,-1,.018,.018,.021)
 local scene=CreateFrame("Frame",nil,splash);scene:SetSize(960,620);scene:SetPoint("CENTER",splash,"CENTER",0,0)
 local art=scene:CreateTexture(nil,"ARTWORK");art:SetTexture("Interface\\AddOns\\InTheBinKoS\\Media\\Modern\\IbisBackground.tga")
 art:SetSize(958,479);art:SetPoint("TOP",0,-24)
 updateRig=InTheBinKoSModernRig.Create(scene)
 animateBird(0)
 local function centeredCaption(value,y,size,color)
  local caption=scene:CreateFontString(nil,"OVERLAY")
  caption:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"")
  caption:SetWidth(900);caption:SetJustifyH("CENTER")
  caption:SetPoint("TOP",scene,"TOP",0,y);caption:SetText(value);caption:SetTextColor(unpack(color))
  return caption
 end
 centeredCaption("<in the bin>",-504,30,{1,.55,.18})
 centeredCaption("K O S   L I S T",-544,13,{.84,.78,.68})
 centeredCaption("Click to continue",-585,10,{.53,.49,.43})
 -- Fade the completed illustration under one opaque veil. Fading the rig's
 -- parent makes overlapping eyes/neck pieces look darker than single layers.
 fadeVeil=CreateFrame("Frame","InTheBinKoSModernFadeVeil",splash)
 fadeVeil:SetAllPoints(splash);fadeVeil:SetFrameLevel(splash:GetFrameLevel()+10)
 fadeVeil:EnableMouse(false)
 panel(fadeVeil,1080,700,0,0,.018,.018,.021,1)
 splash:SetScript("OnClick",finishSplash)
 splash:SetScript("OnUpdate",function(self,delta)
  age=age+delta
  animateBird(age)
  local visibility=math.min(1,age/.3)*math.min(1,math.max(0,(6-age)/.65))
  self:SetAlpha(1);fadeVeil:SetAlpha(1-visibility)
  if age>=6 then finishSplash()end
 end)
 root:Hide()
end
local function open(replay)
 create()
 if root:IsShown() and not replay then root:Hide();return end
 fitWindow();root:Show()
 if firstOpen or replay then firstOpen=false;startSplash()else finishSplash()end
end
-- The existing minimap button and /kos command call these at click time.
local legacyToggle=ForeverKoS.ToggleUI
ForeverKoS.ToggleLegacyUI=legacyToggle
ForeverKoS.ToggleUI=function()if ForeverKoSWindow then ForeverKoSWindow:Hide()end;open(false)end
local function showPage(page)
 create();if ForeverKoSWindow then ForeverKoSWindow:Hide()end
 root:Show();finishSplash();InTheBinKoSModernUI.Navigate(page)
end
ForeverKoS.ShowSettings=function()showPage("Settings")end
ForeverKoS.ShowRequests=function()showPage("Requests")end
ForeverKoS.ShowPvPStats=function()showPage("PvP")end
SLASH_INTHEBINKOSMODERN1="/kosmodern"
SlashCmdList.INTHEBINKOSMODERN=function(input)open(input and input:lower():match("^%s*intro%s*$")~=nil)end
SLASH_INTHEBINKOSLEGACY1="/koslegacy"
SlashCmdList.INTHEBINKOSLEGACY=function()if root then root:Hide()end;legacyToggle()end
local loader=CreateFrame("Frame")
loader:RegisterEvent("DISPLAY_SIZE_CHANGED");loader:RegisterEvent("UI_SCALE_CHANGED")
loader:SetScript("OnEvent",fitWindow)
