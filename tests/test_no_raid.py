import runpy
from pathlib import Path
ns=runpy.run_path(str(Path(__file__).with_name('test_security.py')))
client=ns['client'];root=ns['root']
for p in root.rglob('*'):
 if p.is_file() and p.suffix in {'.lua','.toc'}:
  text=p.read_text(encoding='utf-8-sig')
  for token in ('RaidTeams','Raid Teams','raidPage','InTheBinKoSRaid','InviteUnit','SetLootMethod','ConvertToRaid','OXM','Master Looter'):
   assert token not in text,(p.name,token)
assert not (root/'RaidTeams.lua').exists() and not (root/'RaidTeamsUI.lua').exists()
print('PASS raid feature entirely absent from load manifest and all runtime source')
mock='''
uiNodes={};local make
local methods={}
function methods:SetText(v)self.text=v end
function methods:GetText()return self.text or ""end
function methods:SetShown(v) self.shown=v end
function methods:Show()self.shown=true end
function methods:Hide()self.shown=false end
function methods:IsShown()return self.shown~=false end
function methods:SetScript(k,v) self.scripts=self.scripts or {};self.scripts[k]=v end
function methods:GetScript(k)return self.scripts and self.scripts[k]end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked()return self.checked or false end
function methods:SetWidth(v)self.w=v end
function methods:GetWidth()return self.w or 100 end
function methods:SetValue(v)self.value=v end
function methods:GetValue()return self.value or 0 end
function methods:CreateFontString()return make()end
function methods:CreateTexture()return make()end
function methods:GetThumbTexture()return make()end
make=function()local o=setmetatable({}, {__index=function(t,k)return methods[k] or (type(k)=="string" and (k:match("^[A-Z]")) and function()end or nil)end});uiNodes[#uiNodes+1]=o;return o end
function CreateFrame(...)return make()end
UIParent=make();GameFontHighlightSmall={};GameTooltip=nil
ForeverKoS.ToggleNearby=function()end;ForeverKoS.RequestPvPLeaderboard=function()end
'''
for who in ('Alice','Member'):
 r=client(who);r.execute(mock)
 for name in ('ModernActions.lua','ModernUI.lua'):
  r.execute((root/name).read_text(encoding='utf-8-sig'))
 r.execute('InTheBinKoSModernUI.Create(UIParent,function()end,function()end)')
 ui=r.globals().InTheBinKoSModernUI
 assert ui.Navigate('Raid Teams')==False,who
 for page in ('Guild List','Personal List','KoS Guilds','Requests','PvP','Settings'):
  assert ui.Navigate(page), (who,page)
 assert bool(ui.Navigate('Users & Access'))==(who=='Alice'),who
 assert r.globals().InTheBinKoSRaid is None and r.globals().InTheBinKoSRaidUI is None
 print('PASS actual modern UI entry-point navigation without raid globals:',who)
