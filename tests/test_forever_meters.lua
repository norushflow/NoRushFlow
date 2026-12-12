-- ForeverbuddyMeter anchors, empty sessions, native-only values and explicit details.
local combat, native, writes, anchored = false, false, 0, 0
local timers, sessions, named, secret = {}, {}, {}, {}
local function widget()
    local w = {shown=true}
    function w:SetScript(name,fn) self[name]=fn end
    function w:SetText(value) self.text=value end
    function w:SetFormattedText(format,value) self.format,self.text=format,value end
    function w:SetValue(value) self.value=value end
    function w:SetMinMaxValues(_,max) self.max=max end
    function w:SetPoint(...) self.anchor={...} end
    function w:SetSize(width,height) self.width,self.height=width,height end
    function w:SetAllPoints(target) self.relative=target end
    function w:IsVisible() return self.shown end
    function w:SetShown(value) self.shown=value end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    w.CreateTexture=widget
    return setmetatable(w,{__index=function(_,key)
        if key:match("^[A-Z]") then return function() end end
    end})
end
local env=setmetatable({
    CreateFrame=function(_,name)
        local w=widget()
        if name then
            assert(not combat and not named[name])
            named[name]=w
        end
        return w
    end,
    UIParent=widget(), SlashCmdList={}, unpack=unpack or table.unpack,
    InCombatLockdown=function() return combat end,
    issecretvalue=function(x) return x==secret end,
    AbbreviateLargeNumbers=function(x) assert(x~=secret);return tostring(x) end,
    C_Timer={After=function(seconds,fn) timers[seconds]=fn end},
    C_CVar={GetCVarBool=function() return native end,
        SetCVar=function() assert(not combat);writes=writes+1;native=false end},
    C_DamageMeter={GetCombatSessionFromType=function(_,kind) return sessions[kind] end},
    Enum={DamageMeterType={DamageDone=1,HealingDone=2}, DamageMeterSessionType={Current=1,Overall=2}},
},{__index=_G})
local noOp=function() end
local NRF={db={meters={}}, L=setmetatable({},{__index=function(_,key) return key end}),
    Style={Text=widget, Button=function(w) return w end, Window=noOp, Bar=noOp, Divider=widget,
        Select=noOp, Color=setmetatable({},{__index=function() return {1,1,1,1} end})}}
local project={Register=function(client,component,load)
    assert(client=="Forever" and component=="NRF")
    load("NoRushFlow",NRF)
end, RefreshBagAnchor=function() assert(not combat);anchored=anchored+1 end}
local file="Forever/Modules/Meters.lua"
local load=setfenv and setfenv(assert(loadfile(file)),env) or assert(loadfile(file,"t",env))
load("NoRushFlow",project)
NRF.LoadMeters()
local M=NRF.Meters
local function event(name,arg) M.events:OnEvent(name,arg) end
local function flush(seconds)
    local fn=assert(timers[seconds])
    timers[seconds]=nil
    fn()
end
event("PLAYER_ENTERING_WORLD")
M.Toggle("details")
assert(writes==0 and not M.running)
M.Toggle()
flush(.2)
local d,h=M.windows[1],M.windows[2]
local right=assert(named.ForeverbuddyMeter2)
assert(h.relative==right and d.relative==named.ForeverbuddyMeter1 and anchored==1)
assert(right.height==195 and right.anchor[4]==-2 and right.anchor[5]==47)
assert(not d.shown and not h.shown and not d.summary.shown and not h.summary.shown)
M.Toggle("details")
assert(d.shown and h.shown and d.note.shown)
M.Toggle("details")
sessions[2]={combatSources={{totalAmount=17},{totalAmount=33}},maxAmount=33}
event("DAMAGE_METER_CURRENT_SESSION_UPDATED")
flush(.2)
assert(h.summary.shown and h.total.text=="50" and not d.summary.shown)
h.summary:OnClick()
assert(h.shown and not d.shown and h.rows[2].shown and not h.summary.shown)
h.segment:OnClick()
assert(M.db.overall)
h.collapse:OnClick()
assert(h.summary.shown and not h.shown)
combat=true
event("PLAYER_REGEN_DISABLED")
sessions[1]={totalAmount=secret,maxAmount=secret,combatSources={
    {name=secret,totalAmount=secret,amountPerSecond=secret,classFilename=secret}}}
event("DAMAGE_METER_COMBAT_SESSION_UPDATED")
flush(.2)
assert(d.summary.shown and d.total.text==secret and d.total.format=="%.0f")
d.summary:OnClick()
assert(d.rows[1].value==secret and d.rows[1].max==secret and d.rows[1].name.text==secret)
assert(d.rows[1].rate.text==secret and d.rows[1].rate.format=="%.0f/s")
sessions[1].totalAmount=nil
d.collapse:OnClick()
assert(d.shown and not d.summary.shown and d.rows[1].value==secret)
sessions[1].combatSources={}
for i=1,7 do sessions[1].combatSources[i]={totalAmount=i} end
event("DAMAGE_METER_COMBAT_SESSION_UPDATED")
flush(.2)
assert(d.summary.shown and d.total.text=="28" and h.summary.shown)
d.summary:OnClick()
d:OnMouseWheel(-1)
assert(d.offset==2 and d.rows[5].value==7)
d.combat:OnClick()
assert(M.db.combatOnly and writes==1)
combat=false
event("PLAYER_REGEN_ENABLED")
flush(.2)
flush(8)
assert(not M.running and not d.shown and not h.summary.shown)
M.Toggle("details")
assert(d.shown and h.shown)
flush(.2)
flush(8)
combat=true
event("PLAYER_REGEN_DISABLED")
flush(.2)
assert(d.summary.shown and h.summary.shown)
combat=false
event("PLAYER_REGEN_ENABLED")
sessions={}
event("DAMAGE_METER_RESET")
flush(.2)
assert(d.offset==0 and not d.summary.shown and not h.summary.shown)
native=true
event("CVAR_UPDATE","damageMeterEnabled")
assert(not M.db.active and not M.running and writes==1 and anchored==1)
print("test_forever_meters: ok")
