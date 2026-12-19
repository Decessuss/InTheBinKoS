
frames={};SlashCmdList={FOREVERKOS=function()error('Touched live command')end};UISpecialFrames={};UIParent={}
ForeverKoS={sentinel=true};ForeverKoSDB={sentinel=true}
RAID_CLASS_COLORS={WARRIOR={r=.78,g=.61,b=.43},PALADIN={r=.96,g=.55,b=.73},HUNTER={r=.67,g=.83,b=.45},ROGUE={r=1,g=.96,b=.41},PRIEST={r=1,g=1,b=1},SHAMAN={r=0,g=.44,b=.87},MAGE={r=.25,g=.78,b=.92},WARLOCK={r=.53,g=.53,b=.93}}
function SendChatMessage()error('Unexpected chat')end
C_ChatInfo={SendAddonMessage=function()error('Unexpected sync')end}
local function notifyHidden(f)
 if f.scripts.OnHide then f.scripts.OnHide(f)end
 for _,child in ipairs(frames)do if child.parent==f and child.shown then notifyHidden(child)end end
end
function newFrame(name,parent,kind,layer,sublevel)
 local f={scripts={},shown=true,text='',parent=parent,kind=kind or "Frame",layer=layer,sublevel=sublevel or 0,id=#frames+1}
 setmetatable(f,{__index=function(self,k)
  local methods={
   SetScript=function(_,event,fn)self.scripts[event]=fn end,
   Show=function()self.shown=true end,Hide=function()if self.shown then self.shown=false;notifyHidden(self)end end,
   IsShown=function()return self.shown end,SetShown=function(_,v)if v then self:Show()else self:Hide()end end,
   SetText=function(_,v)self.text=v;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self)end end,GetText=function()return self.text end,
   SetSize=function(_,w,h)self.width=w;self.height=h end,
   SetWidth=function(_,w)self.width=w end,SetHeight=function(_,h)self.height=h end,
   SetAllPoints=function(_,p)self.all=p or self.parent end,
   SetColorTexture=function(_,...)self.color={...}end,
   SetBackdropColor=function(_,...)self.backdrop={...}end,
   SetBackdropBorderColor=function(_,...)self.border={...}end,
   SetTextColor=function(_,...)self.textColor={...}end,
   SetFont=function(_,file,size,flags)if self.kind=="EditBox"then assert(type(flags)=="string","EditBox:SetFont requires flags")end;assert(type(file)=="string"and type(size)=="number");assert(file:find("Fonts"..string.char(92),1,true),"Invalid font asset path: "..file);self.fontSize=size;self.fontFlags=flags;return true end,
   SetJustifyH=function(_,v)self.justify=v end,
   SetFrameLevel=function(_,v)self.level=v end,
   SetChecked=function(_,v)self.checked=v end,GetChecked=function()return self.checked end,
   SetFocus=function()self.focused=true end,ClearFocus=function()self.focused=false end,
   EnableMouse=function(_,v)self.mouseEnabled=v end,
   EnableKeyboard=function(_,v)self.keyboardEnabled=v end,
   GetThumbTexture=function()return nil end,
   GetValue=function()return self.value end,
   SetVerticalScroll=function(_,v)self.verticalScroll=v end,
   SetValue=function(_,v)self.value=v;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v)end end,
   SetTexture=function(_,v)self.texture=v end,
   SetTexCoord=function(_,...)self.coords={...}end,
   SetPoint=function(_,...)self.points={...};self.pointCalls=(rawget(self,"pointCalls")or 0)+1 end,
   SetRotation=function(_,v)self.rotation=v end,
   SetAlpha=function(_,v)self.alpha=v end,
   GetFrameLevel=function()return rawget(self,"level") or (rawget(self,"parent") and rawget(self.parent,"level")or 1)end,
   CreateTexture=function(_,name,layer,_,sublevel)return newFrame(name,self,"Texture",layer,sublevel)end,CreateFontString=function(_,name,layer)return newFrame(name,self,"FontString",layer)end
  }
  if methods[k]then return methods[k]end
  if k:match("^[A-Z]")then return function()end end
  return nil
 end})
 frames[#frames+1]=f
 if name then _G[name]=f end
 return f
end
function CreateFrame(kind,name,parent)return newFrame(name,parent,kind)end
function print()end
