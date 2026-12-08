-- Aurora Kompakt: the FPS text goes to the top left corner (above the buffs), never in combat; without the
-- preset it stays beside the micro menu.
local function load(path, env, ...)
    local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
    return chunk(...)
end
local registered
local nrf = {Register = function(_, _, fn) registered = fn end}
local combat = false
local function frame()
    local f = {points = {}}
    setmetatable(f, {__index = function(self, key)
        return function() return self end
    end})
    f.IsForbidden = function() return false end
    f.IsShown = function() return false end
    f.ClearAllPoints = function(self) self.points = {} end
    f.SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end
    return f
end
local env = setmetatable({
    QueueStatusButton = frame(), FramerateFrame = frame(), MicroMenuContainer = frame(), ObjectiveTrackerFrame = frame(),
    UIParent = frame(), InCombatLockdown = function() return combat end, hooksecurefunc = function() end,
}, {__index = _G})
env._G = env
load("Retail/Modules/HUD/Layout.lua", env, "NoRushFlow", nrf)
local UI = {Style = {Color = setmetatable({}, {__index = function() return {} end})}, Public = function() return true end,
    Kompakt = {active = true}}
UI.Foreign = function(f, fn) return pcall(fn, f) end
local ok, err = pcall(registered, "NoRushFlow", UI, {account = {ui = {}}})
assert(ok or not tostring(err):find("PlaceQueueEye"), err)
assert(UI.PlaceQueueEye, "function exists")
UI.PlaceQueueEye()
local p = env.FramerateFrame.points[1]
assert(p and p[1] == "TOPLEFT" and p[2] == env.UIParent and p[3] == "TOPLEFT" and p[4] == 8 and p[5] == -8, "FPS text in the top left corner")
env.FramerateFrame:ClearAllPoints()
combat = true
UI.PlaceQueueEye()
assert(#env.FramerateFrame.points == 0, "nothing moves in combat")
combat = false
UI.Kompakt.active = false
UI.PlaceQueueEye()
assert(env.FramerateFrame.points[1][2] == env.MicroMenuContainer, "without the preset: beside the micro menu")
print("test_fps_corner: ok")
