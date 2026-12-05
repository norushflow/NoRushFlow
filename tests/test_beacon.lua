-- Beacon: settings, themes, text and the Zygor hand-over (Retail and Forever).
local function stubFrame()
    return setmetatable({scripts = {}}, {__index = function(self, key)
        if key == "SetScript" then return function(_, name, fn) self.scripts[name] = fn end end
        if type(key) == "string" and key:match("^%u") then return function() end end
    end})
end

local function run(client, withNavigation)
    local calls = {set = 0, clear = 0, track = 0}
    local userPoint
    local watcher
    local env = setmetatable({
        GetLocale = function() return "deDE" end,
        UIParent = stubFrame(),
        CreateFrame = function()
            local frame = stubFrame()
            watcher = watcher or frame
            return frame
        end,
        GetTime = function() return 0 end,
        SlashCmdList = {},
        hooksecurefunc = function(object, method, hook)
            local original = object[method]
            object[method] = function(...) local a, b = original(...) hook(...) return a, b end
        end,
        UiMapPoint = {CreateFromCoordinates = function(map, x, y) return {uiMapID = map, position = {x = x, y = y}} end},
        C_Map = {
            CanSetUserWaypointOnMap = function(map) return map ~= 999 end,
            SetUserWaypoint = function(point) calls.set = calls.set + 1 userPoint = point end,
            GetUserWaypoint = function() return userPoint end,
            ClearUserWaypoint = function() calls.clear = calls.clear + 1 userPoint = nil end,
        },
        C_SuperTrack = {
            SetSuperTrackedUserWaypoint = function() calls.track = calls.track + 1 end,
            IsSuperTrackingUserWaypoint = function() return userPoint ~= nil end,
            GetSuperTrackedQuestID = function() return 0 end,
        },
        C_Navigation = withNavigation and {GetFrame = function() return nil end} or nil,
    }, {__index = _G})

    local loader
    local project = {client = client, AuroraColors = function(name) return {name = name} end,
        Register = function(target, component, load)
            assert(target == "Both" and component == "NRF")
            loader = load
        end}
    local chunk = setfenv and setfenv(assert(loadfile("Shared/Modules/Beacon.lua")), env)
        or assert(loadfile("Shared/Modules/Beacon.lua", "t", env))
    chunk("NoRushFlow", project)
    local messages = {}
    local nrf = {db = {}, Message = function(text) messages[#messages + 1] = text end}
    loader("NoRushFlow", nrf)
    local Beacon = nrf.Beacon
    assert(env.SlashCmdList.NRFBEACON == Beacon.Command)

    -- Defaults and themes.
    -- auto: Forever has its own look, Retail follows the menu variant.
    local forever = client == "Forever"
    assert(Beacon.ThemeName() == (forever and "forever" or "aurora"))
    project.auroraVariant = "gold"
    assert(Beacon.ThemeName() == (forever and "forever" or "gold"))
    Beacon.Command("theme forever")
    assert(Beacon.ThemeName() == "forever")
    Beacon.Command("theme dark")
    assert(nrf.db.beacon.theme == "dark" and Beacon.ThemeName() == "dark")
    Beacon.Command("theme nonsense")
    assert(nrf.db.beacon.theme == "dark")
    Beacon.Command("scale 9")
    assert(nrf.db.beacon.scale == 2)

    -- Text.
    assert(Beacon.FormatDistance(237.6) == "238 m")
    assert(Beacon.FormatDistance("x") == nil)
    assert(Beacon.FormatTime(83) == "1:23" and Beacon.FormatTime(.4) == nil and Beacon.FormatTime(4000) == nil)

    -- Zygor: hooked at login, each step sets the Blizzard pin once.
    local pointer = {ArrowFrame = {}}
    function pointer:ShowArrow(waypoint) self.ArrowFrame.waypoint = waypoint end
    function pointer:HideArrow() self.ArrowFrame.waypoint = nil end
    env.ZGV = {Pointer = pointer, db = {profile = {}}}
    watcher.scripts.OnEvent(watcher, "PLAYER_LOGIN")
    pointer:ShowArrow({m = 2248, x = .41, y = .62, title = "Zum Flugmeister"})
    pointer:ShowArrow({m = 2248, x = .41, y = .62, title = "Zum Flugmeister"})
    assert(calls.set == 1 and calls.track == 1)
    assert(Beacon.Title() == "Zum Flugmeister")
    pointer:ShowArrow({m = 999, x = .5, y = .5})
    assert(calls.set == 1)
    pointer:HideArrow()
    assert(calls.clear == 1 and userPoint == nil) -- the earlier step's pin was ours
    pointer:ShowArrow({m = 2248, x = .30, y = .20})
    assert(calls.set == 2)
    userPoint = {uiMapID = 1, position = {x = .5, y = .5}} -- the player sets an own pin
    pointer:HideArrow()
    assert(calls.clear == 1 and userPoint ~= nil)
    userPoint = nil
    -- Zygor's own Blizzard-waypoint option: Zygor sets the pin itself.
    env.ZGV.db.profile.hijack_builtin_waypoint = true
    pointer:ShowArrow({m = 2248, x = .10, y = .10})
    assert(calls.set == 2)
    env.ZGV.db.profile.hijack_builtin_waypoint = nil
    -- Bridge off: no pins.
    Beacon.Command("zygor off")
    pointer:ShowArrow({m = 2248, x = .70, y = .70})
    assert(calls.set == 2)

    -- A new map pin becomes the target once; untracking it by hand sticks.
    calls.track = 0
    userPoint = {uiMapID = 2521, position = {x = .45, y = .43}}
    local tracked = false
    env.C_SuperTrack.IsSuperTrackingUserWaypoint = function() return tracked end
    env.C_Map.HasUserWaypoint = function() return userPoint ~= nil end
    env.C_SuperTrack.SetSuperTrackedUserWaypoint = function(value) calls.track = calls.track + 1 tracked = value end
    Beacon.AdoptPin()
    assert(calls.track == 1 and tracked)
    tracked = false
    Beacon.AdoptPin()
    assert(calls.track == 1 and not tracked)
    userPoint = {uiMapID = 2521, position = {x = .50, y = .50}}
    Beacon.AdoptPin()
    assert(calls.track == 2)

    Beacon.Command("off")
    assert(nrf.db.beacon.enabled == false)
    Beacon.Command("")
    assert(#messages > 0)
end

run("Retail", true)
run("Forever", false)
print("test_beacon: ok")
