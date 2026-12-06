-- Talking head: secret API values and a secret frame state must not raise errors.
local secretMarker = {}
local function frame()
    return setmetatable({}, {__index = function(t, k)
        if k == "IsVisible" or k == "IsForbidden" then return function() return false end end
        if k == "GetStringHeight" then return function() return 10 end end
        return function(self) return self end
    end})
end
local handlers, timers = {}, {}
local env = setmetatable({
    CreateFrame = function()
        local f = frame()
        rawset(f, "SetScript", function(self, name, fn) if name == "OnEvent" then handlers[#handlers + 1] = fn end end)
        rawset(f, "RegisterEvent", function() end)
        return f
    end,
    UIParent = frame(),
    issecretvalue = function(v) return v == secretMarker end,
    C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end},
    C_TalkingHead = {GetCurrentLineInfo = function() return 1, 2, secretMarker, secretMarker, 1, 1, "Sprecher", "Text" end},
    PlaySound = function() error("must not play a secret sound id") end,
    hooksecurefunc = function() end,
    -- A restricted frame whose state raises like a secret boolean test.
    EnumerateFrames = function(previous)
        if previous then return nil end
        return {IsForbidden = function() return false end, GetObjectType = function() return "Frame" end,
            IsVisible = function() error("attempt to perform boolean test on a secret boolean value") end}
    end,
    SlashCmdList = {},
    TalkingHeadFrame = {UnregisterEvent = function() end},
}, {__index = _G})
local loader
local nrf = {Register = function(_, _, load) loader = load end, AuroraMenu = function(style) return style end}
local chunk = setfenv and setfenv(assert(loadfile("Retail/Modules/TalkingHead.lua")), env)
    or assert(loadfile("Retail/Modules/TalkingHead.lua", "t", env))
chunk("NoRushFlow", nrf)
local color = {gold = {1, 1, 1}, text = {1, 1, 1}}
local style = {Color = color, Text = function() return frame() end}
local UI = {Style = style, started = true, Public = function(v) return v ~= secretMarker end,
    Panel = function() return frame() end, Foreign = function(f, fn) fn(f) end}
loader(nil, UI, {account = {ui = {}}})
-- The login event installs the hooks; call the event frames that were created.
for _, handler in ipairs(handlers) do pcall(handler, nil, "PLAYER_LOGIN") end
timers[1] = nil
for _, timer in ipairs(timers) do pcall(timer) end
for _, handler in ipairs(handlers) do assert(pcall(handler, nil, "TALKINGHEAD_REQUESTED")) end
assert(pcall(env.SlashCmdList.NRFKOPF, "debug"))
for _, timer in ipairs(timers) do assert(pcall(timer)) end
assert(pcall(env.SlashCmdList.NRFKOPF, "debug"))
print("test_talkinghead: ok")
