-- Bag bar: hidden by alpha and mouse only (never Hide), kept hidden against Edit Mode, restorable.
local combat = false
local hookFn
local function frame(children)
    local f = {alpha = 1, mouse = true, hidden = false}
    function f:SetAlpha(a) self.alpha = a if hookFn and self.isBar then hookFn(self, a) end end
    function f:EnableMouse(v) self.mouse = v end
    function f:IsForbidden() return false end
    function f:Hide() error("must not call Hide on Blizzard's bar") end
    function f:GetChildren() return (table.unpack or unpack)(children or {}) end
    return f
end
local child = frame()
local bar = frame({child})
bar.isBar = true
local registered, handler = {}, nil
local env = setmetatable({
    BagsBar = bar,
    InCombatLockdown = function() return combat end,
    hooksecurefunc = function(_, _, fn) hookFn = fn end,
    CreateFrame = function()
        return {RegisterEvent = function(_, e) registered[e] = true end,
            SetScript = function(_, _, fn) handler = fn end}
    end,
}, {__index = _G})
env._G = env
local loader
local nrf = {Register = function(_, _, load) loader = load end}
local chunk = setfenv and setfenv(assert(loadfile("Retail/Modules/BagBar.lua")), env)
    or assert(loadfile("Retail/Modules/BagBar.lua", "t", env))
chunk("NoRushFlow", nrf)
local db = {account = {ui = {}}}
local UI = {Foreign = function(f, fn) return pcall(fn, f) end}
loader(nil, UI, db)
assert(registered.PLAYER_ENTERING_WORLD and registered.PLAYER_REGEN_ENABLED)

-- Default: hidden.
handler(nil, "PLAYER_ENTERING_WORLD")
assert(bar.alpha == 0 and bar.mouse == false and child.mouse == false)
-- Edit Mode raises the alpha again: stays 0.
bar:SetAlpha(1)
assert(bar.alpha == 0)
-- In combat the mouse is deferred until combat ends.
db.account.ui.hideBags = false
combat = true
nrf.RefreshBagBar()
assert(bar.alpha == 1 and bar.mouse == false)
combat = false
handler(nil, "PLAYER_REGEN_ENABLED")
assert(bar.mouse == true and child.mouse == true)
-- Option on again.
db.account.ui.hideBags = true
nrf.RefreshBagBar()
assert(bar.alpha == 0 and bar.mouse == false)
print("test_bagbar: ok")
