-- One continuous puppet. Fixed body/feet; independently articulated neck, head and jaw.
local assets={Body={w=438,h=593,u=0.85546875,v=0.5791015625},Head={w=416,h=508,u=0.8125,v=0.9921875},Jaw={w=369,h=312,u=0.720703125,v=0.609375},Neck={w=378,h=163,u=0.73828125,v=0.63671875},Paper={w=283,h=269,u=0.552734375,v=0.525390625},LidLeft={w=193,h=178,u=0.75390625,v=0.6953125},LidRight={w=183,h=179,u=0.71484375,v=0.69921875},Cover={w=842,h=426,u=0.822265625,v=0.83203125},Seed={w=429,h=361,u=0.837890625,v=0.705078125}}
local keys={{0,325,190,-12,0,0,0},{0.35,315,184,-18,0,0,0},{0.85,330,293,15,2,0,0},{1.02,310,291,18,0,0,0},{1.3,320,215,-5,0,0,0},{1.48,318,205,-11,0,0,0},{1.9,330,293,15,3,0,0},{2.1,331,288,10,9,1,0},{2.58,319,193,-22,5,1,0},{2.98,309,168,-53,28,1,0.1},{3.27,306,156,-68,38,1,0.35},{3.56,306,157,-67,20,1,0.96},{3.76,308,172,-45,0,0,1},{4.15,319,194,-23,0,0,1},{4.55,325,190,-12,0,0,1},{6.0,325,190,-12,0,0,1}}
local function rotate(x,y,degrees)
 local a=math.rad(degrees);return x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a)
end
local function point(hx,hy,a,x,y)local rx,ry=rotate(x,y,a);return hx+rx,hy+ry end
local function tangent(i,j)
 if i==1 or i==#keys then return 0 end
 local h0=keys[i][1]-keys[i-1][1];local h1=keys[i+1][1]-keys[i][1]
 local d0=(keys[i][j]-keys[i-1][j])/h0;local d1=(keys[i+1][j]-keys[i][j])/h1
 if d0*d1<=0 then return 0 end
 local w0,w1=2*h1+h0,h1+2*h0
 return (w0+w1)/(w0/d0+w1/d1)
end
local function pose(t)
 for i=1,#keys-1 do
  local a,b=keys[i],keys[i+1]
  if t<=b[1] then
   local dt=b[1]-a[1];local f=math.max(0,math.min(1,(t-a[1])/dt))
   local h00,h10=2*f^3-3*f^2+1,f^3-2*f^2+f
   local h01,h11=-2*f^3+3*f^2,f^3-f^2
   local out={}
   for j=2,7 do out[j-1]=h00*a[j]+h10*dt*tangent(i,j)+h01*b[j]+h11*dt*tangent(i+1,j)end
   return out
  end
 end
 return {unpack(keys[#keys],2,7)}
end
local function smooth(t)
 t=math.max(0,math.min(1,t));return t*t*t*(t*(t*6-15)+10)
end
local function propState(t,hx,hy,angle,enter)
 local push=smooth((t-.86)/.38);local pickup=smooth((t-1.90)/.20)
 local tx,ty=point(hx,hy,angle,133*(1-enter)+22*enter,91*(1-enter)+3*enter)
 return {coverX=435-70*push,coverY=414+6*push-9*math.sin(math.pi*push),coverAngle=-18*push,
  seedX=435*(1-pickup)+tx*pickup,seedY=414*(1-pickup)+ty*pickup,
  seedWidth=30*(1-.65*enter),visible=enter<.97,pickup=pickup,push=push}
end
local function curve(t,hx,hy)
 local u=1-t
 return u*u*u*276+3*u*u*t*303+3*u*t*t*(hx-36)+t*t*t*hx,
  u*u*u*185+3*u*u*t*205+3*u*t*t*(hy+15)+t*t*t*hy
end
local api={Pose=pose}
function api.Props(t)local s=pose(t);return propState(t,s[1],s[2],s[3],s[6])end
InTheBinKoSModernRig=api
function api.Create(parent)
 local frame=CreateFrame("Frame",nil,parent);frame:SetAllPoints(parent)
 local function part(name,layer)
  local a=assets[name];local tex=frame:CreateTexture(nil,"ARTWORK",nil,layer or 0)
  tex:SetTexture("Interface\\AddOns\\InTheBinKoS\\Media\\Modern\\Rig"..name..".tga")
  tex:SetTexCoord(0,a.u,0,a.v)
  return {tex=tex,asset=a,name=name}
 end
 local function draw(p,width,x,y,px,py,angle,height,alpha)
  local h=height or width*p.asset.h/p.asset.w
  local dx,dy=rotate(width*(.5-(px or .5)),h*(.5-(py or .5)),angle or 0)
  local tex=p.tex;tex:SetSize(width,h);tex:ClearAllPoints()
  tex:SetPoint("CENTER",frame,"TOPLEFT",x+dx,-y-dy)
  tex:SetRotation(-math.rad(angle or 0));tex:SetAlpha(alpha or 1);tex:Show()
 end
 local neck={};for i=1,12 do neck[i]=part("Neck",0)end
 local bulge=part("Neck",0)
 local body=part("Body",1);local jaw=part("Jaw",2);local head=part("Head",3)
 local seed=part("Seed",4);local cover=part("Cover",5);local left=part("LidLeft",6);local right=part("LidRight",6)
 draw(body,370*assets.Body.w/assets.Body.h,35,45,0,0,0,370)
 return function(t)
  local s=pose(t);local hx,hy,angle,opening,held,enter=unpack(s)
  for i=1,12 do
   local ax,ay=curve((i-1)/12,hx,hy);local bx,by=curve(i/12,hx,hy)
   local length=math.sqrt((bx-ax)^2+(by-ay)^2)+22
   draw(neck[i],length,(ax+bx)/2,(ay+by)/2,.5,.5,math.deg(math.atan2(by-ay,bx-ax)),34)
  end
  if t>3.55 and t<4.18 then
   local q=(t-3.55)/.63;local x,y=curve(1-q,hx,hy)
   draw(bulge,35,x,y,.5,.5,0,34+13*math.sin(math.pi*q))
  else bulge.tex:Hide()end
  local jx,jy=point(hx,hy,angle,22,3)
  draw(jaw,125,jx,jy,.06,.275,angle+6+opening)
  draw(head,170,hx,hy,.19,.52,angle)
  local props=propState(t,hx,hy,angle,enter)
  draw(cover,95,props.coverX,props.coverY,.5,.5,props.coverAngle)
  if props.visible then
   draw(seed,props.seedWidth,props.seedX,props.seedY,.5,.5,(angle+12)*props.pickup)
  else seed.tex:Hide()end
  local blink=0
  for _,center in ipairs({.24,1.39,3.80,4.65})do blink=math.max(blink,math.max(0,1-math.abs(t-center)/.085))end
  if blink>0 then
   local lx,ly=point(hx,hy,angle,21,-23);local rx,ry=point(hx,hy,angle,55,-36)
   draw(left,40,lx,ly,.5,.5,angle,44,blink);draw(right,34,rx,ry,.5,.5,angle,42,blink)
  else left.tex:Hide();right.tex:Hide()end
 end
end
