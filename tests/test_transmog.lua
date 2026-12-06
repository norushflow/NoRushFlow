-- Transmog: the shared module is built by two client adapters (Retail and Forever).
local function stub()
    local t = {}
    return setmetatable(t, {__index = function(_, k)
        if k == "IsForbidden" then return function() return false end end
        return function(self) return self end
    end, __call = function() return stub() end})
end
local function run(client, adapterPath)
    local created, calls = {}, {}
    local env = setmetatable({
        GetLocale = function() return "deDE" end,
        CreateFrame = function(_, name) created[#created + 1] = name; return stub() end,
        CreateFont = function() return stub() end,
        UIParent = stub(), GameTooltip = stub(), EncounterJournal = stub(),
        UISpecialFrames = {}, SlashCmdList = {},
        C_Timer = {After = function() end},
        hooksecurefunc = function() end,
    }, {__index = _G})
    local queue = {}
    local project = {Register = function(target, _, load) assert(target == client); queue[#queue + 1] = load end,
        Inline = function(_, english) return english end}
    local L = setmetatable({}, {__index = function(_, k) return k end})
    local style = setmetatable({WHITE = "white", Color = {}, Button = function(b) calls.badge = true; return b end,
        Font = function() return stub() end, Border = function() end},
        {__index = function() return function() return stub() end end})
    local nrf = {L = L, Style = style, Foreign = function(frame, fn) return pcall(fn, frame) end,
        HideTooltip = function() calls.hide = (calls.hide or 0) + 1 end}
    local function load(path)
        local chunk = assert(loadfile(path, "t", env))
        chunk("NoRushFlow", project)
    end
    load("Shared/Modules/Transmog.lua")
    load(adapterPath)
    assert(type(project.CreateTransmog) == "function")
    for _, fn in ipairs(queue) do fn(nil, nrf) end
    calls.nrf = nrf
    local T = assert(nrf.Transmog, "module not created")
    assert(type(T.Toggle) == "function" and type(T.CreateBadge) == "function")
    return env, T, calls, created
end
for _, case in ipairs({{"Retail", "Retail/Modules/Transmog.lua", "AZEROTHBUDDYTRANSMOG", nil},
    {"Forever", "Forever/Modules/Transmog.lua", "FOREVERBUDDYTRANSMOG", nil}}) do
    local env, T, calls, created = run(case[1], case[2])
    local nrf = calls.nrf
    nrf.LoadTransmog()
    assert(env.SlashCmdList[case[3]] == T.Toggle, case[1] .. ": slash handler")
    assert(rawget(_G, "SLASH_" .. case[3] .. "1") == nil, case[1] .. ": no typed command")
    T.CreateBadge()
    assert(T.badge, case[1] .. ": badge")
    assert(created[#created] == (case[1] == "Retail" and "AzerothBuddyTransmogBadge" or "ForeverbuddyTransmogBadge"))
end
print("test_transmog: ok")
