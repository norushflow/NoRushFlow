-- Minimap button strip with stub frames: both clients collect a LibDBIcon button; Forever hangs the
-- strip below the map, Retail above the map.
local function stub(extra)
    local o = extra or {}
    return setmetatable(o, {__index = function(_, k)
        if type(k) ~= "string" or k:sub(1, 3) == "nrf" or k == "icon" or k == "Icon" or k == "border"
            or k == "Border" or k == "background" or k == "Background" then return nil end
        if k == "SetPoint" then return function(self, ...) rawset(self, "point", {...}) end end
        if k == "CreateTexture" then return function() return stub() end end
        if k == "GetRegions" or k == "GetChildren" then return function() return end end
        if k == "GetWidth" or k == "GetHeight" then return function() return 200 end end
        if k == "GetEffectiveScale" then return function() return 1 end end
        if k == "GetFrameLevel" then return function() return 1 end end
        if k == "IsShown" then return function() return true end end
        return function() end
    end})
end
local function run(client)
    local button, header = stub(), stub()
    local box = stub({PlayerCoords = stub({SetAlpha = function(self, a) rawset(self, "alpha", a) end})})
    box.GetScale = function() return 1 end
    header.GetPoint = function() return "TOP" end
    local created, timers, frames = {}, {}, {}
    local env = setmetatable({
        CreateFrame = function(_, name)
            local f = stub()
            f.SetScript = function(self, script, fn) if script == "OnEvent" then rawset(self, "scripts", {OnEvent = fn}) end end
            frames[#frames + 1] = f
            if name then created[name] = f end
            return f
        end,
        InCombatLockdown = function() return false end,
        C_Timer = {After = function(_, f) timers[#timers + 1] = f end},
        C_AddOns = {IsAddOnLoaded = function() return false end},
        Minimap = stub(), MinimapCluster = {ZoneTextButton = header, MinimapContainer = box,
            Tracking = stub({GetWidth = function() return 20 end})}, UIParent = stub(),
        LibStub = function() return {GetButtonList = function() return {"Test"} end} end,
        LibDBIcon10_Test = button, hooksecurefunc = function() end, GetLocale = function() return "enUS" end,
        SlashCmdList = {},
    }, {__index = _G})
    env._G = env
    local function load(path)
        return setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
    end
    local loader
    local nrf = {Register = function(_, _, fn) loader = fn end, Inline = function(_, e) return e end,
        AuroraMenu = function()
            local c = {1, 1, 1, 1}
            return {Palette = {rimSoft = c, mint = c, sunken = c, surface = c}, Gradient = function() end,
                Inset = function() end, AuroraLine = function() end}
        end}
    load("Shared/Modules/MinimapBar.lua")("NoRushFlow", nrf)
    load(client == "Forever" and "Forever/Modules/MinimapBar.lua" or "Retail/Modules/MinimapButtons.lua")("NoRushFlow", nrf)
    local color = {.5, .5, .5, 1}
    local UI = {Public = function() return true end, Style = {Color = {border = color, gold = color, inset = color,
        background = color}, Border = function() return {} end, Panel = function() end}}
    loader("NoRushFlow", UI, {account = {ui = {}}})
    for _ = 1, 3 do local list = timers timers = {} for _, f in ipairs(list) do f() end end
    assert(UI.MinimapBar.IsEnabled())
    local bar = assert(created.NoRushFlowMinimapBar, client .. ": no strip")
    assert(rawget(button, "point") and button.point[2] == bar, client .. ": button not collected")
    for _, f in ipairs(frames) do
        if rawget(f, "scripts") then f.scripts.OnEvent(f, "PLAYER_ENTERING_WORLD") end
    end
    return bar, header, env, box
end

local bar, header, forever, box = run("Forever")
assert(bar.point[1] == "TOPRIGHT" and bar.point[2] == forever.Minimap and bar.point[3] == "BOTTOMRIGHT", "Forever: below map")
assert(not rawget(box,"point"), "preserve native map anchor")
assert(box.PlayerCoords.alpha == 0, "Forever: coordinates hidden")
local retail, _, env, retailBox = run("Retail")
assert(not rawget(retailBox, "point") and rawget(retailBox.PlayerCoords, "alpha") == nil, "Retail: map untouched")
assert(retail.point[1] == "BOTTOMRIGHT" and retail.point[2] == env.Minimap, "Retail: above the map")
print("test_minimapbar: ok")
