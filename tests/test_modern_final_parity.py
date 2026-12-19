import runpy
ui=runpy.run_path('tests/test_modern_integration.py')['ui']
ui.execute('''
local function button(text)
 for _,f in ipairs(frames)do if f.kind=="Button"and rawget(f,"label")and f.label.text==text then return f end end
end
local function hasText(text)
 for _,f in ipairs(frames)do if f.text==text then return true end end
end
local db,me=ForeverKoS.SightingContext()
local context=ForeverKoS.SightingContext
local altered={records={},guildTargets={},sightings={}}
local reviews,grants=0,0
ForeverKoS.GetRequests=function()return {{id="pending-parity",name="Enemy Name",reason="Reason",requester="Member Name",status="Pending"}}end
InTheBinKoSModernActions.Review=function()reviews=reviews+1;return true end
assert(InTheBinKoSModernUI.Navigate("Requests"))
local approve=button("Approve request").scripts.OnClick
ForeverKoS.SightingContext=function()return altered,me end
approve();assert(reviews==0,"Stale guild review was executed")
ForeverKoS.SightingContext=context
ForeverKoS.GetAddonUsers=function()return {{name="Member Name",rank="Garbage",version="0.6.5",detail="Addon 0.6.5 — Online",access="Member",delivery={status="Waiting for recipient addon"}}}end
InTheBinKoSModernActions.Access=function()grants=grants+1;return true end
assert(InTheBinKoSModernUI.Navigate("Users & Access"))
assert(hasText("Version 0.6.5\\nOnline\\nWaiting for recipient addon"),"Grant delivery status missing")
local grant=button("Grant list editing").scripts.OnClick
ForeverKoS.SightingContext=function()return altered,me end
grant();assert(grants==0,"Stale guild access action was executed")
ForeverKoS.SightingContext=context
-- Walk every main page repeatedly, including a modal/page transition.
for pass=1,3 do
 for _,page in ipairs({"Guild List","Personal List","KoS Guilds","Requests","Users & Access","Raid Teams","PvP","Settings"})do
  assert(InTheBinKoSModernUI.Navigate(page));assert(InTheBinKoSModernUI.State()==page)
 end
end
''')
print('PASS: grant delivery visibility, stale guild review/access rejection and repeated navigation across all eight main pages.')
