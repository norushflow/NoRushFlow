-- Lagerfeuer (Forever): the sit button follows the campfire buff, sitting, moving and combat.
local function stub()
    local object = {scripts = {}, shown = false}
    return setmetatable(object, {__index = function(self, key)
        if key == "SetScript" then return function(_, name, fn) self.scripts[name] = fn end end
        if key == "Show" then return function() self.shown = true end end
        if key == "Hide" then return function() self.shown = false end end
        if key == "CreateTexture" or key == "CreateFontString" or key == "CreateAnimationGroup" or key == "CreateMaskTexture"
            or key == "CreateAnimation" then return function() return stub() end end
        if type(key) == "string" and key:match("^%u") then return function() end end
    end})
end

local aura, auraID, benefits, combat, emotes = nil, 1283391, nil, false, {}
local frames = {}
local env = setmetatable({
    GetLocale = function() return "deDE" end,
    UIParent = stub(),
    CreateFrame = function() local f = stub() frames[#frames + 1] = f return f end,
    C_UnitAuras = {GetPlayerAuraBySpellID = function(id)
        if id == 1229741 then return benefits end
        return id == auraID and aura or nil
    end},
    InCombatLockdown = function() return combat end,
    UnitAffectingCombat = function() return combat end,
    IsMounted = function() return false end,
    DoEmote = function(token) emotes[#emotes + 1] = token end,
    SlashCmdList = {},
}, {__index = _G})

local loader
local project = {client = "Forever", Register = function(target, component, load)
    assert(target == "Forever" and component == "NRF")
    loader = load
end}
local chunk = setfenv and setfenv(assert(loadfile("Forever/Modules/Campfire.lua")), env)
    or assert(loadfile("Forever/Modules/Campfire.lua", "t", env))
chunk("NoRushFlow", project)
local messages = {}
local nrf = {db = {}, Message = function(text) messages[#messages + 1] = text end}
loader("NoRushFlow", nrf)
local Campfire, events = nrf.Campfire, frames[1]
assert(env.SlashCmdList.NRFCAMPFIRE == Campfire.Command)
local function fire(event) events.scripts.OnEvent(events, event) end

-- No buff, no button.
assert(Campfire.Update() == false)
-- At the fire the button appears with the buff's icon.
aura = {icon = 135805}
fire("UNIT_AURA")
local button = frames[2]
assert(button and button.shown)
-- A click sits down and hides it; moving brings it back.
button.scripts.OnClick(button)
assert(emotes[1] == "SIT" and not button.shown)
fire("UNIT_AURA")
assert(not button.shown)
fire("PLAYER_STARTED_MOVING")
assert(button.shown)
-- Combat hides it, leaving the fire too.
combat = true
fire("PLAYER_REGEN_DISABLED")
assert(not button.shown)
combat = false
fire("PLAYER_REGEN_ENABLED")
assert(button.shown)
aura = nil
fire("UNIT_AURA")
assert(not button.shown)
-- With "Lagervorteile" there is nothing to sit down for, near the fire or far away.
aura = {icon = 135805}
fire("UNIT_AURA")
assert(button.shown)
benefits = {icon = 135805}
fire("UNIT_AURA")
assert(not button.shown and Campfire.Update() == false)
aura = nil
fire("UNIT_AURA")
assert(not button.shown, "benefits alone never show the button")
benefits, aura = nil, {icon = 135805}
fire("UNIT_AURA")
assert(button.shown)
-- Switch off and on.
aura = {icon = 135805}
Campfire.Command("aus")
assert(nrf.db.campfire.enabled == false and not button.shown)
Campfire.Command("an")
assert(nrf.db.campfire.enabled and button.shown)
Campfire.Command("")
assert(#messages == 3)
print("test_campfire: ok")
