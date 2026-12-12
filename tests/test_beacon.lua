-- Beacon: settings, themes, text and the Zygor hand-over (Retail and Forever).
local function stubFrame()
    return setmetatable({scripts = {}}, {__index = function(self, key)
        if key == "SetScript" then return function(_, name, fn) self.scripts[name] = fn end end
        if key == "SetAlpha" then return function(_, value) self.alpha = value end end
        if key == "GetCenter" then return function() return 20, 20 end end
        if key == "CreateTexture" then return stubFrame end
        if key == "SetFont" then return function(_, font) self.font = font return true end end
        if key == "SetTextColor" then return function(_, ...) self.color = {...} end end
        if type(key) == "string" and key:match("^%u") then return function() end end
    end})
end

local function run(client, withNavigation)
    local calls = {set = 0, clear = 0, track = 0}
    local userPoint
    local watcher, root
    local texts, secret = {}, {}
    local env = setmetatable({
        GetLocale = function() return "deDE" end,
        issecretvalue = function(value) return value == secret end,
        STANDARD_TEXT_FONT = "client.ttf",
        UIParent = stubFrame(),
        CreateFrame = function(_, name)
            local frame = stubFrame()
            if name == "NoRushFlowBeacon" then root = frame end
            function frame:CreateFontString()
                local text = stubFrame()
                texts[#texts + 1] = text
                return text
            end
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
    local graphic = {visible = true, alpha = 1, reads = 0}
    function graphic:IsForbidden() return self.forbidden or false end
    function graphic:IsProtected() return self.protected or false end
    function graphic:IsVisible() self.reads = self.reads + 1 return self.visible end
    function graphic:GetEffectiveAlpha() self.reads = self.reads + 1 return self.alpha end
    local container = {arrow = graphic}
    function container:IsForbidden() return self.forbidden or false end
    function container:IsProtected() return true end
    local pointer = {ArrowFrame = container, cleared = 0}
    function pointer:ShowArrow(waypoint) container.waypoint = waypoint self.current_waypoint = waypoint end
    function pointer:HideArrow() container.waypoint = nil self.cleared = self.cleared + 1 end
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

    -- Drive the real refresh/update path. A hidden beacon must keep checking for arrow changes.
    userPoint = nil
    Beacon.Command("theme forever")
    pointer:ShowArrow({m = 50, x = .4, y = .3})
    Beacon.Command("zygor on")
    local nav = stubFrame()
    env.C_Navigation = {
        GetFrame = function() return nav end,
        GetTargetState = function() return 1 end,
        GetDistance = function() return 32 end,
    }
    Beacon.Refresh()
    assert(texts[1].font == "client.ttf")
    local function drawn()
        root.scripts.OnUpdate(root, .11)
        return root.alpha > 0
    end
    local cleared = pointer.cleared
    assert(drawn() == (not forever))
    assert(pointer.cleared == cleared and userPoint.uiMapID == 50)
    if forever then
        Beacon.Command("theme auto")
        assert(texts[1].font:match("Inter%-SemiBold.ttf$") and texts[1].color[1] == 250/255)
        assert(nrf.db.beacon.theme == "auto" and nrf.db.beacon.scale == 2)
        env.GetLocale = function() return "koKR" end
        Beacon.ApplyTheme()
        assert(texts[1].font == "client.ttf")

        tracked = false
        assert(drawn(), "untracked pins do not supersede quest navigation")
        tracked = true
        userPoint.uiMapID = 49
        assert(drawn(), "different map")
        userPoint.uiMapID = 50
        userPoint.position.x = .40001
        assert(drawn(), "nearby point")
        userPoint.position.x = .40000001
        assert(not drawn(), "single-precision coordinate")
        graphic.visible = false
        assert(drawn(), "hidden graphic")
        graphic.visible, graphic.alpha = true, 0
        assert(drawn(), "invisible parent")
        graphic.alpha = secret
        assert(drawn(), "unknown alpha")
        graphic.alpha = 1
        local reads = graphic.reads
        for _, obj in ipairs({container, graphic}) do
            obj.forbidden = true
            assert(drawn() and graphic.reads == reads, "forbidden frame")
            obj.forbidden = false
        end
        graphic.protected = true
        assert(drawn() and graphic.reads == reads, "protected graphic")
        graphic.protected = false
        pointer.current_waypoint = {m = 50, x = .41, y = .3}
        assert(drawn(), "stale target")
        pointer.current_waypoint = container.waypoint
        assert(not drawn())
        userPoint.position.x = secret
        assert(drawn(), "secret pin")
        userPoint.position.x = .4
        assert(pointer.cleared == cleared, "the beacon never closes Zygor")

        -- An external replacement even at identical coordinates is no longer ours to clear.
        local manual = env.UiMapPoint.CreateFromCoordinates(50, .4, .3)
        env.C_Map.SetUserWaypoint(manual)
        pointer:HideArrow()
        assert(userPoint == manual and drawn())
        local sets = calls.set
        pointer:ShowArrow({m = 50, x = .5, y = .6})
        pointer:ShowArrow({m = 50, x = .7, y = .8})
        assert(userPoint == manual and calls.set == sets and drawn())
        pointer:HideArrow()
        assert(userPoint == manual)
        env.C_Map.ClearUserWaypoint()
        pointer:ShowArrow({m = 50, x = secret, y = .8})
        assert(not userPoint and drawn())
        pointer:ShowArrow({m = 50, x = .7, y = .8})
        pointer:ShowArrow({m = 50, x = .8, y = .8})
        assert(userPoint.position.x == .8 and not drawn())
        pointer:HideArrow()
        assert(not userPoint and drawn())

        -- Native Zygor hand-over owns its own pin. Deactivating the bridge restores our marker.
        env.ZGV.db.profile.hijack_builtin_waypoint = true
        env.C_Map.SetUserWaypoint(manual)
        pointer:ShowArrow({m = 50, x = .4, y = .3})
        assert(not drawn() and userPoint == manual)
        Beacon.Command("zygor off")
        assert(drawn() and userPoint == manual)
    else
        assert(graphic.reads == 0, "Retail leaves the Zygor graphic alone")
    end

    Beacon.Command("off")
    assert(nrf.db.beacon.enabled == false)
    Beacon.Command("")
    assert(#messages > 0)
end

run("Retail", true)
run("Forever", false)
print("test_beacon: ok")
