import runpy
ui=runpy.run_path('tests/test_modern_integration.py')['ui']
ui.execute('''
local function find(text)
 for _,f in ipairs(frames)do if f.text==text or(rawget(f,"label")and f.label.text==text)then return f end end
end
local function childLabel(parent,text)
 for _,f in ipairs(frames)do if f.parent==parent and f.text==text then return f end end
end
ForeverKoS.GetRequests=function()return {{id="request-1",name="Test Enemy",reason="Test reason",requester="Guild Member",status="Pending"}}end
InTheBinKoSModernUI.Navigate("Requests")
for _,text in ipairs({"Approve request","Decline request"})do local b=find(text);assert(b and b.width==230 and b.label.width==210)end
find("Request entry").scripts.OnClick()
assert(InTheBinKoSModernModernUI.editor.save.width==140)
ForeverKoS.GetAddonUsers=function()return {{name="Admin Reaper",rank="Sewer",version="0.6.5",detail="Addon 0.6.5 — Online",access="Addon administrator"}}end
InTheBinKoSModernUI.Navigate("Users & Access")
assert(find("LIST ACCESS") and find("GUILD MEMBER"))
assert(find("Version 0.6.5\\nOnline"))
local revoke=find("Revoke list editing");assert(revoke and not revoke:IsShown())
InTheBinKoSModernUI.Navigate("Personal List")
assert(find("PLAYER / PRIVATE NOTE"))
InTheBinKoSModernUI.Navigate("PvP");find("KoS slain").scripts.OnClick()
InTheBinKoSModernUI.Navigate("Settings")
for _,f in ipairs(frames)do if f.text=="Guild kills against listed KoS players."then error("Stale footer")end end
InTheBinKoSModernUI.Navigate("Raid Teams")
local paste
for _,f in ipairs(frames)do if f.kind=="EditBox"and f.width==340 then paste=f end end
paste:SetText("Oven Baked")
local master
for _,f in ipairs(frames)do if f.kind=="Button"and f.width==270 then master=f end end
master.scripts.OnClick(master)
local popup
for _,f in ipairs(frames)do if rawget(f,"entries")then popup=f end end
assert(popup and popup.height==85 and not popup.prev:IsShown()and popup.close.width==278)
local names={};for i=1,20 do names[i]="Player "..i end
paste:SetText(table.concat(names,"\\n"));master.scripts.OnClick(master)
assert(popup.height==302 and popup.next:IsShown())
''')
print('PASS: full request labels, context-specific detail panels, protected admin access, clean settings footer, and compact/paged roster dropdowns.')
