local addonName, Project = ...
-- Beacon: a light column in the game world at the super-tracked destination (quest, map pin,
-- Zygor step). The position comes from Blizzard's navigation frame (C_Navigation), which the game
-- projects onto the screen and clamps to the screen edge; the beacon only anchors to it.
-- Look "Nordlicht am Lagerfeuer": a mint aurora column above an amber campfire diamond, colours
-- from the Aurora variants (aurora, dark, gold), so it matches the menus on Retail and Forever.
local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end

Project.Register("Both", "NRF", function(...)
local _, NRF, config = ...
local Beacon = {}
NRF.Beacon = Beacon
local forever = Project.client == "Forever"
local ui = config and config.account and config.account.ui or {}

local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Shared\\Media\\"
local FONT = Project.PresetFontFile or (MEDIA .. "Inter-SemiBold.ttf")
local THEMES = {auto = true, aurora = true, dark = true, gold = true, forever = true}
-- Preserve the explicitly selected classic Forever look, including on Retail.
local FOREVER = {
    mint = {1, .82, .44, 1}, frost = {1, .93, .72, 1}, ember = {.93, .58, .34, 1}, amber = {1, .82, .44, 1},
    rimBright = {.80, .60, .32, 1}, night = {.048, .035, .024, .96}, ink = {1, .96, .86, 1},
    muted = {.78, .72, .60, 1},
}
local FLOW = {
    mint = {146/255, 224/255, 195/255, 1}, frost = {250/255, 246/255, 233/255, 1},
    ember = {248/255, 136/255, 114/255, 1}, amber = {1, 218/255, 139/255, 1},
    rimBright = {146/255, 224/255, 195/255, 1}, night = {13/255, 23/255, 26/255, .97},
    ink = {250/255, 246/255, 233/255, 1}, muted = {192/255, 203/255, 200/255, 1},
}
local PULSE_TIME, TEXT_INTERVAL, FOCUS_RADIUS = 2.2, .1, 160
local STATE = Enum and Enum.NavigationState or {}
local INVALID, OCCLUDED, IN_RANGE, DISABLED =
    STATE.Invalid or 0, STATE.Occluded or 1, STATE.InRange or 2, STATE.Disabled or 3

local db
local function available() return type(C_Navigation) == "table" and type(C_Navigation.GetFrame) == "function" end
-- Values the game hides from addons (Retail "secret values") are never compared or shown.
local function public(value) return not (issecretvalue and issecretvalue(value)) end
local function call(object, method, ...)
    local fn = public(object) and type(object) == "table" and object[method]
    if not public(fn) or type(fn) ~= "function" then return end
    local ok, a, b, c = pcall(fn, ...)
    if ok and public(a) and public(b) and public(c) then return a, b, c end
end

-- Settings --------------------------------------------------------------------------------------

local function settings()
    if db then return db end
    NRF.db.beacon = type(NRF.db.beacon) == "table" and NRF.db.beacon or {}
    db = NRF.db.beacon
    if db.enabled == nil then db.enabled = true end
    if db.zygor == nil then db.zygor = true end
    if not THEMES[db.theme] then db.theme = "auto" end
    db.scale = type(db.scale) == "number" and math.max(.5, math.min(2, db.scale)) or 1
    return db
end

-- "auto" follows the current client's default UI.
function Beacon.ThemeName()
    local name = settings().theme
    if name == "auto" then
        name = Project.client == "Forever" and "forever" or Project.auroraVariant or "aurora"
    end
    return name
end

-- Text ------------------------------------------------------------------------------------------

function Beacon.FormatDistance(yards)
    if type(yards) ~= "number" or not public(yards) then return nil end
    -- Own unit: Blizzard's IN_GAME_NAVIGATION_RANGE showed the bare number in the game test.
    yards = math.floor(yards + .5)
    if yards >= 1000 then return string.format(tr("%.1f km", "%.1fk yd"), yards / 1000) end
    return string.format(tr("%d m", "%d yd"), yards)
end

function Beacon.FormatTime(seconds)
    if type(seconds) ~= "number" or seconds < 1 or seconds >= 3600 then return nil end
    seconds = math.floor(seconds + .5)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Zygor -----------------------------------------------------------------------------------------
-- Zygor's arrow can hand its waypoint to Blizzard (its option "hijack_builtin_waypoint", off by
-- default). With the bridge on, NoRushFlow does that hand-over itself: every new Zygor step sets the
-- Blizzard map pin and tracks it, so the beacon follows the guide. The same point is never set
-- twice, so a quest the player tracks by hand stays tracked until Zygor moves to its next step.
local zygor = {hooked = false}

-- false means there is no pin. nil means its state is unknown, so do not replace or clear it.
local function userPoint()
    if not (C_Map and C_Map.GetUserWaypoint) then return end
    local ok, point = pcall(C_Map.GetUserWaypoint)
    if not ok or not public(point) then return end
    if point == nil then return false end
    if type(point) ~= "table" or not public(point.uiMapID) or not public(point.position) then return end
    local pos = point.position
    if type(point.uiMapID) ~= "number" or not pos then return end
    local x, y = pos.x, pos.y
    if not public(x) or not public(y) then return end
    if x == nil and pos.GetXY then
        ok, x, y = pcall(pos.GetXY, pos)
        if not ok or not public(x) or not public(y) then return end
    end
    if type(x) == "number" and type(y) == "number" then return point.uiMapID, x, y end
end

local function matches(map, x, y, other, px, py)
    -- UiMapPoint can round normalized coordinates to a single-precision float.
    local epsilon = forever and 1e-7 or 1e-4
    return map == other and math.abs(px - x) < epsilon and math.abs(py - y) < epsilon
end

local function samePoint(map, x, y)
    return matches(map, x, y, userPoint())
end

local function mayPlacePin()
    if not forever then return true end
    local map, x, y = userPoint()
    local pin = zygor.pin
    return map == false or (pin and matches(pin[1], pin[2], pin[3], map, x, y))
end

local function coordinates(waypoint)
    if not public(waypoint) or type(waypoint) ~= "table" then return end
    if not public(waypoint.m) or not public(waypoint.x) or not public(waypoint.y) then return end
    local map, x, y = tonumber(waypoint.m), tonumber(waypoint.x), tonumber(waypoint.y)
    if map and x and y and (not forever or (map > 0 and x >= 0 and x <= 1 and y >= 0 and y <= 1)) then
        return map, x, y
    end
end

function Beacon.ZygorStep(waypoint)
    if not (settings().enabled and db.zygor) then return end
    local map, x, y = coordinates(waypoint)
    if not map then return end
    local key = map .. ":" .. x .. ":" .. y
    local title = waypoint.title
    zygor.title = public(title) and type(title) == "string" and title ~= "" and title or nil
    zygor.map, zygor.x, zygor.y = map, x, y
    if key == zygor.key then return end
    zygor.key = key
    local profile = type(ZGV) == "table" and type(ZGV.db) == "table" and ZGV.db.profile
    if type(profile) == "table" and profile.hijack_builtin_waypoint then return end -- Zygor sets it itself
    if not mayPlacePin() then return end
    if not (C_Map and C_Map.SetUserWaypoint and C_SuperTrack and UiMapPoint) then return end
    if C_Map.CanSetUserWaypointOnMap and not call(C_Map, "CanSetUserWaypointOnMap", map) then return end
    local point = call(UiMapPoint, "CreateFromCoordinates", map, x, y)
    if not point then return end
    if not pcall(C_Map.SetUserWaypoint, point) or (forever and not samePoint(map, x, y)) then return end
    call(C_SuperTrack, "SetSuperTrackedUserWaypoint", true)
    zygor.pin = {map, x, y}
end

function Beacon.ZygorCleared()
    local pin = zygor.pin
    zygor.key, zygor.title, zygor.pin, zygor.map = nil, nil, nil, nil
    -- Only a pin NoRushFlow placed itself is removed; the player's own pins stay.
    if pin and samePoint(pin[1], pin[2], pin[3]) then call(C_Map, "ClearUserWaypoint") end
end

-- The 1.6 container is a secure state handler. Its plain Lua child reference points to
-- the directional graphic, which hides independently (arrival, loading, travel icons).
-- Never call visibility APIs on protected frames or use the waypoint as proof of visibility.
local function visibleWaypoint(pointer)
    if not public(pointer) or type(pointer) ~= "table" then return end
    local frame = pointer.ArrowFrame
    if not public(frame) or type(frame) ~= "table" or call(frame, "IsForbidden", frame) ~= false then return end
    local graphic = frame.arrow
    if not public(graphic) or type(graphic) ~= "table" then return end
    if call(graphic, "IsForbidden", graphic) ~= false or call(graphic, "IsProtected", graphic) ~= false then return end
    if not call(graphic, "IsVisible", graphic) then return end
    local alpha = call(graphic, "GetEffectiveAlpha", graphic)
    if type(alpha) ~= "number" or alpha <= .01 then return end
    local waypoint = pointer.current_waypoint
    if public(waypoint) and type(waypoint) == "table" then return waypoint end
end

local function currentWaypoint(pointer)
    if forever then return visibleWaypoint(pointer) end
    local frame = type(pointer) == "table" and pointer.ArrowFrame
    if type(frame) == "table" then return frame.waypoint end
end

local function duplicateArrow()
    if ui.enabled == false or ui.compactGuide == false then return false end
    if not (db.zygor and zygor.map and zygor.hooked) then return false end
    if not call(C_SuperTrack, "IsSuperTrackingUserWaypoint") then return false end
    local pointer = type(ZGV) == "table" and ZGV.Pointer
    local map, x, y = coordinates(visibleWaypoint(pointer))
    return map and matches(map, x, y, zygor.map, zygor.x, zygor.y) and samePoint(map, x, y)
end

local function hookZygor()
    local pointer = type(ZGV) == "table" and ZGV.Pointer
    if zygor.hooked or type(pointer) ~= "table" or type(pointer.ShowArrow) ~= "function" then return end
    zygor.hooked = true
    if forever and C_Map then
        -- Even a manual replacement at the exact same coordinates ends our ownership.
        local function releasePin() zygor.pin = nil end
        for _, name in ipairs({"SetUserWaypoint", "ClearUserWaypoint"}) do
            if type(C_Map[name]) == "function" then hooksecurefunc(C_Map, name, releasePin) end
        end
    end
    hooksecurefunc(pointer, "ShowArrow", function(_, waypoint)
        if public(waypoint) and waypoint then Beacon.ZygorStep(waypoint) end
    end)
    if type(pointer.HideArrow) == "function" then
        hooksecurefunc(pointer, "HideArrow", function() Beacon.ZygorCleared() end)
    end
    -- The step that was already showing before the hook.
    local waypoint = currentWaypoint(pointer)
    if waypoint then Beacon.ZygorStep(waypoint) end
end

-- Destination name: Zygor step, tracked quest or map pin.
function Beacon.Title()
    if not C_SuperTrack then return nil end
    if call(C_SuperTrack, "IsSuperTrackingUserWaypoint") then
        if zygor.title and zygor.map and samePoint(zygor.map, zygor.x, zygor.y) then return zygor.title end
        return tr("Kartenmarkierung", "Map pin")
    end
    local quest = call(C_SuperTrack, "GetSuperTrackedQuestID")
    if type(quest) == "number" and quest > 0 then
        local title = call(C_QuestLog, "GetTitleForQuestID", quest)
        if type(title) == "string" and title ~= "" then return title end
    end
end

-- Frame -----------------------------------------------------------------------------------------

local root, parts
local function texture(parent, file, layer, sub, width, height, additive)
    local region = parent:CreateTexture(nil, layer, nil, sub)
    region:SetTexture(MEDIA .. file)
    region:SetSize(width, height)
    if additive then region:SetBlendMode("ADD") end
    return region
end

local function tint(region, color, alpha)
    region:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

local function gradient(region, from, to)
    if not region.SetGradient or not CreateColor then
        region:SetColorTexture(from[1], from[2], from[3], 1)
        return
    end
    region:SetColorTexture(1, 1, 1, 1)
    pcall(region.SetGradient, region, "HORIZONTAL", CreateColor(from[1], from[2], from[3], from[4] or 1),
        CreateColor(to[1], to[2], to[3], to[4] or 1))
end

function Beacon.ApplyTheme()
    if not root then return end
    local name = Beacon.ThemeName()
    local flow = forever and db.theme == "auto" and ui.enabled ~= false
    local c = flow and FLOW or name == "forever" and FOREVER or Project.AuroraColors(name)
    local font = name == "forever" and (GameFontNormal and GameFontNormal:GetFont() or STANDARD_TEXT_FONT) or FONT
    local locale = GetLocale()
    if flow and ui.globalFont ~= false and locale ~= "koKR" and locale ~= "zhCN" and locale ~= "zhTW" then
        font = FONT
    end
    for _, entry in ipairs({{parts.distance, 12, GameFontNormal}, {parts.title, 11, GameFontNormalSmall}}) do
        local ok, loaded = pcall(entry[1].SetFont, entry[1], font, entry[2], "")
        if (not ok or loaded == false) and entry[3] then entry[1]:SetFontObject(entry[3]) end
    end
    parts.colors = c
    tint(parts.beam, c.mint, .55)
    tint(parts.beamCore, c.frost, .65)
    tint(parts.glow, c.ember, .40)
    tint(parts.halo, c.amber, .35)
    tint(parts.ring, c.rimBright, 1)
    tint(parts.plate, c.night, .92)
    tint(parts.edge, c.mint, 1)
    tint(parts.core, c.amber, 1)
    tint(parts.chevron, c.amber, 1)
    tint(parts.textPlate, c.night, .62)
    parts.distance:SetTextColor(c.ink[1], c.ink[2], c.ink[3], 1)
    parts.title:SetTextColor(c.muted[1], c.muted[2], c.muted[3], 1)
    -- The Aurora strip, the project's signature: mint fading through amber into ember.
    gradient(parts.lineLeft, c.mint, c.amber)
    gradient(parts.lineRight, c.amber, {c.ember[1], c.ember[2], c.ember[3], .4})
    parts.muted = string.format("|cff%02x%02x%02x", math.floor(c.muted[1] * 255), math.floor(c.muted[2] * 255),
        math.floor(c.muted[3] * 255))
end

local function build()
    if root then return root end
    root = CreateFrame("Frame", "NoRushFlowBeacon", UIParent)
    root:SetSize(40, 40)
    root:SetFrameStrata("BACKGROUND")
    root:SetFrameLevel(2)
    root:EnableMouse(false)
    root:Hide()
    parts = {}

    -- Column of light, rising from the diamond.
    parts.beam = texture(root, "BeaconBeam.tga", "BACKGROUND", 1, 30, 240, true)
    parts.beam:SetPoint("BOTTOM", root, "CENTER", 0, 2)
    parts.beamCore = texture(root, "BeaconBeam.tga", "BACKGROUND", 2, 10, 210, true)
    parts.beamCore:SetPoint("BOTTOM", root, "CENTER", 0, 2)
    parts.glow = texture(root, "BeaconGlow.tga", "BACKGROUND", 3, 70, 70, true)
    parts.glow:SetPoint("CENTER")
    parts.halo = texture(root, "BeaconGlow.tga", "BORDER", 1, 30, 30, true)
    parts.halo:SetPoint("CENTER")
    parts.ring = texture(root, "BeaconRing.tga", "BORDER", 2, 40, 40, true)
    parts.ring:SetPoint("CENTER")

    -- The campfire diamond: dark plate, mint rim, amber core.
    parts.plate = texture(root, "BeaconDiamond.tga", "ARTWORK", 1, 24, 24)
    parts.plate:SetPoint("CENTER")
    parts.edge = texture(root, "BeaconDiamondEdge.tga", "ARTWORK", 2, 24, 24)
    parts.edge:SetPoint("CENTER")
    parts.core = texture(root, "BeaconDiamond.tga", "ARTWORK", 3, 10, 10)
    parts.core:SetPoint("CENTER")
    -- Points from the clamped diamond towards the destination when it is off screen.
    parts.chevron = texture(root, "BeaconChevron.tga", "OVERLAY", 1, 16, 16)
    parts.chevron:Hide()

    -- Distance, arrival time and destination under the diamond.
    local info = CreateFrame("Frame", nil, root)
    info:SetSize(1, 1)
    info:SetPoint("TOP", root, "BOTTOM", 0, -2)
    parts.info = info
    parts.distance = info:CreateFontString(nil, "OVERLAY")
    parts.distance:SetShadowOffset(1, -1)
    parts.distance:SetShadowColor(0, 0, 0, .9)
    parts.distance:SetPoint("TOP", info, "TOP", 0, -3)
    parts.textPlate = info:CreateTexture(nil, "BACKGROUND")
    parts.textPlate:SetTexture("Interface\\Buttons\\WHITE8X8")
    parts.textPlate:SetPoint("TOPLEFT", parts.distance, "TOPLEFT", -6, 3)
    parts.textPlate:SetPoint("BOTTOMRIGHT", parts.distance, "BOTTOMRIGHT", 6, -3)
    parts.lineLeft = info:CreateTexture(nil, "ARTWORK")
    parts.lineLeft:SetHeight(1)
    parts.lineLeft:SetPoint("TOPLEFT", parts.textPlate, "BOTTOMLEFT", 0, 0)
    parts.lineLeft:SetPoint("TOPRIGHT", parts.textPlate, "BOTTOM", 0, 0)
    parts.lineRight = info:CreateTexture(nil, "ARTWORK")
    parts.lineRight:SetHeight(1)
    parts.lineRight:SetPoint("TOPLEFT", parts.textPlate, "BOTTOM", 0, 0)
    parts.lineRight:SetPoint("TOPRIGHT", parts.textPlate, "BOTTOMRIGHT", 0, 0)
    parts.title = info:CreateFontString(nil, "OVERLAY")
    parts.title:SetShadowOffset(1, -1)
    parts.title:SetShadowColor(0, 0, 0, .9)
    parts.title:SetPoint("TOP", parts.textPlate, "BOTTOM", 0, -4)
    parts.title:SetWidth(240)
    parts.title:SetMaxLines(2)

    Beacon.ApplyTheme()
    return root
end

-- Update ----------------------------------------------------------------------------------------

local nav, elapsedText, pulse, focus = nil, 0, 0, 0
local duplicate
local lastDistance, lastTime, speed = nil, nil, 0

-- Screen offset of the navigation frame from the screen centre, in UIParent units.
local function screenOffset()
    local x, y = nav:GetCenter()
    if not (x and public(x) and public(y)) then return 0, 0 end
    local ratio = (nav:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local cx, cy = UIParent:GetCenter()
    return x * ratio - cx, y * ratio - cy
end

-- A newly placed map pin becomes the target when nothing else is tracked. Retail does this itself;
-- Forever does not (and has no USER_WAYPOINT_UPDATED event). Each pin is adopted only once, so
-- untracking it by hand sticks.
local adoptedPin
local function adoptPin()
    if not call(C_Map, "HasUserWaypoint") then adoptedPin = nil return end
    local map, x, y = userPoint()
    local key = map and map .. ":" .. x .. ":" .. y
    if not key or key == adoptedPin then return end
    adoptedPin = key
    if call(C_SuperTrack, "IsSuperTrackingUserWaypoint") then return end
    local quest = call(C_SuperTrack, "GetSuperTrackedQuestID")
    if type(quest) == "number" and quest > 0 then return end
    call(C_SuperTrack, "SetSuperTrackedUserWaypoint", true)
end
Beacon.AdoptPin = adoptPin

local function updateText(now)
    local distance = call(C_Navigation, "GetDistance")
    local text = Beacon.FormatDistance(distance)
    if text and type(distance) == "number" then
        -- Approach speed, smoothed; it drives the arrival time.
        if lastDistance and lastTime and now > lastTime then
            local sample = (lastDistance - distance) / (now - lastTime)
            if math.abs(sample) < 200 then speed = speed + (sample - speed) * .15 end
        end
        lastDistance, lastTime = distance, now
        local eta = speed > 1.5 and Beacon.FormatTime(distance / speed)
        if eta then text = text .. "  " .. parts.muted .. eta .. "|r" end
    end
    parts.distance:SetText(text or "")
    parts.distance:SetShown(text ~= nil)
    parts.textPlate:SetShown(text ~= nil)
    parts.lineLeft:SetShown(text ~= nil)
    parts.lineRight:SetShown(text ~= nil)
    parts.title:SetText(Beacon.Title() or "")
end

local function onUpdate(_, delta)
    if not nav then return end
    local now = GetTime()
    local state = call(C_Navigation, "GetTargetState")
    -- Forever reports state 0 (invalid) even for a valid target; the screen position decides there.
    -- Retail keeps Blizzard's rule (valid state and screen position, as its own marker does).
    local valid = state ~= DISABLED and (Project.client == "Forever" or state ~= INVALID)
    if valid and C_Navigation.HasValidScreenPosition then
        valid = call(C_Navigation, "HasValidScreenPosition") and true or false
    end
    if not valid then root:SetAlpha(0) return end
    elapsedText = elapsedText + delta
    local refresh = elapsedText >= TEXT_INTERVAL
    if refresh then
        elapsedText = 0
        duplicate = forever and duplicateArrow()
    end
    if duplicate then root:SetAlpha(0) return end
    local clamped = call(C_Navigation, "WasClampedToScreen") and true or false
    local arrived = state == IN_RANGE
    local occluded = state == OCCLUDED

    pulse = (pulse + delta / (arrived and PULSE_TIME * .5 or PULSE_TIME)) % 1
    local wave = .5 + .5 * math.sin(now * 2.1)
    parts.ring:SetSize(18 + pulse * 46, 18 + pulse * 46)
    parts.ring:SetAlpha((1 - pulse) ^ 1.6 * .8)
    parts.halo:SetAlpha(.25 + wave * .25)
    local beamAlpha = (clamped or arrived) and 0 or (occluded and .5 or 1)
    parts.beam:SetAlpha(beamAlpha * (.45 + wave * .15))
    parts.beamCore:SetAlpha(beamAlpha * (.55 + wave * .2))
    parts.glow:SetAlpha(arrived and .2 or .4)

    local dx, dy = screenOffset()
    if clamped then
        local angle = math.atan2(dy, dx)
        parts.chevron:ClearAllPoints()
        parts.chevron:SetPoint("CENTER", root, "CENTER", math.cos(angle) * 21, math.sin(angle) * 21)
        parts.chevron:SetRotation(angle - math.pi / 2)
        parts.chevron:Show()
    else
        parts.chevron:Hide()
    end

    -- The destination name fades in while the player looks at the beacon.
    local target = (not clamped and dx * dx + dy * dy < FOCUS_RADIUS * FOCUS_RADIUS) and 1 or 0
    focus = focus + (target - focus) * math.min(1, delta * 8)
    parts.title:SetAlpha(focus)
    root:SetAlpha(arrived and .55 or (occluded and .8 or 1))

    if refresh then updateText(now) end
end

-- Blizzard's marker sets its own alpha every frame (state, mouse distance), so a single SetAlpha(0)
-- does not hold: a hook puts it back to 0 after each of Blizzard's calls while the beacon is shown.
local hideBlizzard, blizzardHooked, settingAlpha = false, false, false
local function blizzardPin(visible)
    local frame = SuperTrackedFrame
    if type(frame) ~= "table" or not frame.SetAlpha then return end
    hideBlizzard = not visible
    if not blizzardHooked and hooksecurefunc then
        blizzardHooked = true
        hooksecurefunc(frame, "SetAlpha", function(self)
            if hideBlizzard and not settingAlpha then
                settingAlpha = true
                self:SetAlpha(0)
                settingAlpha = false
            end
        end)
    end
    settingAlpha = true
    frame:SetAlpha(visible and 1 or 0)
    settingAlpha = false
end

function Beacon.Refresh()
    settings()
    local frame = available() and db.enabled and call(C_Navigation, "GetFrame")
    if not frame then
        nav = nil
        if root then root:Hide() root:SetScript("OnUpdate", nil) end
        blizzardPin(true)
        return
    end
    build()
    nav = frame
    root:SetScale(db.scale)
    root:ClearAllPoints()
    root:SetPoint("CENTER", nav, "CENTER")
    lastDistance, lastTime, speed, elapsedText = nil, nil, 0, TEXT_INTERVAL
    root:SetAlpha(forever and 0 or 1) -- first update resolves the current arrow before drawing
    root:Show()
    root:SetScript("OnUpdate", onUpdate)
    blizzardPin(db.blizzard == true)
end

-- Start and command -----------------------------------------------------------------------------

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "NAVIGATION_FRAME_CREATED",
    "NAVIGATION_FRAME_DESTROYED", "SUPER_TRACKING_CHANGED", "USER_WAYPOINT_UPDATED", "ADDON_LOADED"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if type(name) == "string" and name:find("^ZygorGuidesViewer") then hookZygor() end
        return
    end
    if event == "PLAYER_LOGIN" then hookZygor() end
    if event == "USER_WAYPOINT_UPDATED" and settings().enabled then adoptPin() end
    if event == "SUPER_TRACKING_CHANGED" then lastDistance, speed = nil, 0 end
    Beacon.Refresh()
end)

-- Forever: no pin event, so a light check twice a second picks up a new pin.
if C_Timer and C_Timer.NewTicker and Project.client == "Forever" then
    C_Timer.NewTicker(.5, function()
        if settings().enabled then adoptPin() end
    end)
end

local function say(text) (NRF.Message or print)(text) end
local function onOff(value) return value and tr("an", "on") or tr("aus", "off") end

local function status()
    settings()
    say(tr("Beacon: %s · Thema: %s · Größe: %.2f · Zygor: %s · Blizzard-Pin: %s",
        "Beacon: %s · theme: %s · scale: %.2f · Zygor: %s · Blizzard pin: %s"):format(
        onOff(db.enabled), db.theme, db.scale, onOff(db.zygor), onOff(db.blizzard == true)))
    if not available() then
        say(tr("Dieser Client bietet keine Navigation (C_Navigation); der Beacon bleibt aus.",
            "This client has no navigation (C_Navigation); the beacon stays off."))
    end
    say("/nrf beacon on · off · theme auto|aurora|dark|gold|forever · scale 0.5-2 · zygor on|off · blizzard on|off")
end

-- /nrf beacon debug: navigation state and a visible attempt to set the current Zygor step.
local function debug()
    local function show(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        say(table.concat(parts, " · "))
    end
    -- Which navigation functions this client has at all (Forever lacks some of Retail's).
    for _, name in ipairs({"C_Navigation", "C_SuperTrack"}) do
        local api, keys = _G[name], {}
        if type(api) == "table" then for key in pairs(api) do keys[#keys + 1] = key end end
        table.sort(keys)
        show(name, table.concat(keys, ", "))
    end
    show("nav", call(C_Navigation, "GetFrame") ~= nil, "state", call(C_Navigation, "GetTargetState"),
        "pin", call(C_Map, "HasUserWaypoint"), "tracking", call(C_SuperTrack, "IsSuperTrackingUserWaypoint"))
    if call(C_Map, "HasUserWaypoint") and mayPlacePin() then
        local ok, err = pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
        show("track pin", ok and "ok" or err)
        C_Timer.After(.5, function()
            show("after .5 s: tracking", call(C_SuperTrack, "IsSuperTrackingUserWaypoint"),
                "state", call(C_Navigation, "GetTargetState"), "distance", call(C_Navigation, "GetDistance"),
                "screen", call(C_Navigation, "HasValidScreenPosition"))
            Beacon.Refresh()
        end)
    end
    local pinMap, pinX, pinY = userPoint()
    if pinMap then show("pin map", pinMap, "x", pinX, "y", pinY) end
    local pointer = type(ZGV) == "table" and ZGV.Pointer
    local waypoint = currentWaypoint(pointer)
    show("zygor hooked", zygor.hooked, "step", zygor.title, "own pin", zygor.pin and table.concat(zygor.pin, "/"))
    local map, x, y = coordinates(waypoint)
    if not map then return end
    show("step map", map, "x", x, "y", y,
        "allowed", map and call(C_Map, "CanSetUserWaypointOnMap", map))
    if not (map and x and y and UiMapPoint and C_Map and C_Map.SetUserWaypoint and mayPlacePin()) then return end
    local ok, result = pcall(UiMapPoint.CreateFromCoordinates, map, x, y)
    if not ok then return show("CreateFromCoordinates error", result) end
    local set, err = pcall(C_Map.SetUserWaypoint, result)
    show("SetUserWaypoint", set and "ok" or err, "pin now", call(C_Map, "HasUserWaypoint"))
    if set and (not forever or samePoint(map, x, y)) then
        call(C_SuperTrack, "SetSuperTrackedUserWaypoint", true)
        zygor.pin, zygor.key = {map, x, y}, map .. ":" .. x .. ":" .. y
        Beacon.Refresh()
    end
end

function Beacon.Command(input)
    settings()
    local command, value = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "debug" then return debug() end
    if command == "on" or command == "off" then
        db.enabled = command == "on"
        if not db.enabled then Beacon.ZygorCleared() end
    elseif command == "theme" and THEMES[value] then
        db.theme = value
        Beacon.ApplyTheme()
    elseif command == "scale" and tonumber(value) then
        db.scale = math.max(.5, math.min(2, tonumber(value)))
    elseif (command == "zygor" or command == "blizzard") and (value == "on" or value == "off") then
        db[command] = value == "on"
        if command == "zygor" and not db.zygor then Beacon.ZygorCleared() end
        if command == "zygor" and db.zygor and type(ZGV) == "table" and ZGV.Pointer then
            Beacon.ZygorStep(currentWaypoint(ZGV.Pointer))
        end
    else
        return status()
    end
    Beacon.Refresh()
    status()
end

SLASH_NRFBEACON1 = "/nrfbeacon"
SlashCmdList.NRFBEACON = Beacon.Command
end)
