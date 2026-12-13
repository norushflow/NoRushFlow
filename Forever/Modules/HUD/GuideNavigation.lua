local _, Project = ...
Project.Register("Forever", "UI", function(addonName, UI, config)
-- Borrow existing controls only while a readable step is on screen. Never
-- change tracked quests, the guide profile, a waypoint or a secure action.
local tracker, tools, dock
local skins = setmetatable({}, {__mode="k"})
local art = "Interface\\AddOns\\"..addonName.."\\Shared\\Media\\"

local function usable(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    return UI.Public(forbidden) and not forbidden
end

local function conceal(old, wanted, restore)
    if old and old ~= wanted then
        if restore and usable(old) and not old:IsShown() then old:Show() end
        old = nil
    end
    if usable(wanted) and wanted:IsShown() then
        wanted:Hide()
        return wanted
    end
    return old
end

-- Blizzard may Show() the tracker again after combat lockdown begins.
-- A hidden parent also suppresses its hit areas. Only borrow the default
-- UIParent layout, outside combat. Leave custom tracker parents alone.
local gate, gated
local function guardTracker(native, active)
    if gated and (not active or native ~= gated) then
        if gated:GetParent() == gate then gated:SetParent(UIParent) end
        gated = nil
    end
    if not active or not usable(native) or not native.GetParent or native:GetParent() ~= UIParent then return end
    if not gate then
        gate = CreateFrame("Frame", nil, UIParent)
        gate:SetAllPoints(UIParent)
        gate:Hide()
    end
    native:SetParent(gate)
    gated = native
end

-- The native item and cooldown overlay share this secure bar. Position it
-- against UIParent, never against the card that moves and hides in combat.
local itemDock
local function releaseItem()
    if not itemDock then return end
    local f, point = itemDock.frame, itemDock.point
    itemDock = nil
    if not usable(f) then return end
    f:ClearAllPoints()
    f:SetPoint(unpack(point))
end

function UI.PositionGuideItem(z, x, y)
    if InCombatLockdown() then return end
    local bar = z.ActionBar
    local f = bar and bar.Frame
    if not usable(f) or bar.Lockdown or f.Lockdown or f:GetNumPoints() ~= 1 then return end
    if itemDock and itemDock.frame ~= f then releaseItem() end
    if not itemDock then itemDock = {frame=f, point={f:GetPoint(1)}} end
    local r = UIParent:GetEffectiveScale()/f:GetEffectiveScale()
    local point, parent, relative, left, top = f:GetPoint(1)
    if point=="LEFT" and parent==UIParent and relative=="TOPLEFT"
        and math.abs(left-x*r)<.1 and math.abs(top-y*r)<.1 then return end
    f:ClearAllPoints()
    f:SetPoint("LEFT", UIParent, "TOPLEFT", x*r, y*r)
end

local function surfaces(z, active, actions)
    if InCombatLockdown() then return end
    if not active or actions ~= "item" or UI.guideQuests then releaseItem() end
    if actions == "item" and UI.guideQuests then actions = nil end
    -- In standalone quest mode, render before consulting any optional
    -- viewer frames. Zygor can hide or replace the Blizzard tracker.
    local standalone = not active and (not z or config.account.ui.compactGuide == false)
    local summary = standalone and UI.ShowQuestSummary and UI.ShowQuestSummary(true)
    local profile = z and z.db and z.db.profile
    local native = _G.ObjectiveTrackerFrame or (z and z.Replacements and z.Replacements.ObjectiveTracker)
        or _G.QuestWatchFrame or _G.WatchFrame
    local viewer = z and z.Frame
    local live = viewer and usable(viewer) and viewer:IsVisible()
    if not standalone and UI.ShowQuestSummary and not (active and UI.guideQuests) then
        summary = UI.ShowQuestSummary(not active and (not live or not z.CurrentGuide
            or not z.CurrentStep or (profile and profile.enable_viewer == false)))
    end
    local take = active or summary
    pcall(guardTracker, native, take)
    tracker = conceal(tracker, take and native or nil, not (profile and profile.hidetracker and live))
    local bar = z and z.ActionBar
    if bar and bar.Lockdown then return end
    local enabled = live and profile and profile.enable_actionbar ~= false and profile.enable_viewer ~= false
        and z.CurrentGuide and z.CurrentStep and viewer.specialstate ~= "select" and viewer.specialstate ~= "loading"
    tools = conceal(tools, active and not actions and enabled and bar and bar.Frame or nil,
        enabled and bar and bar.Active ~= false)
end

local function independent(way)
    return way and (way.type == "manual" or way.type == "corpse" or way.source == "findnpc")
end

local function route(p)
    local f = p and p.ArrowFrame
    local way = f and (f.waypoint or p.current_waypoint)
    local dest = p and p.DestinationWaypoint
    if not way or independent(way) or independent(dest) or independent(way.surrogate_for)
        or independent(way.pathnode and way.pathnode.waypoint) then return end
    local finish = dest or way
    local goal = finish.goal or (finish.pathnode and finish.pathnode.waypoint and finish.pathnode.waypoint.goal)
    local node = way.pathnode and way.pathnode.waypoint
    if not goal and way.type ~= "way" and not (node and node.type == "way") and not (dest and dest.type == "way") then return end
    return f, goal
end

function UI.GuideDestination(z)
    local _, goal = route(z.Pointer)
    return goal
end

-- Travel uses the viewer's own direction, click target and arrival state.
-- Paint only the sprite textures. The secure button, its parent and all
-- special icons (stairs, taxi, etc.) keep their native handlers.
local function rotate(f, _, angle)
    local d = dock
    if not d or d.frame ~= f or not d.skin or not UI.Public(angle) or type(angle) ~= "number" then return end
    local skin = d.skin
    skin.needle:SetRotation(angle)
    if not d.paint then
        d.paint = true
        skin.needle:Show()
        skin.ring:Show()
        skin.arr:SetAlpha(0)
    end
    if skin.gloss and skin.gloss:GetAlpha() > 0 then skin.gloss:SetAlpha(0) end
end

local function makeSkin(f)
    if skins[f] then return skins[f] end
    local graphic = f.arrow
    if not usable(graphic.arr) or type(f.ShowTraveling) ~= "function" or graphic:IsProtected() then return end
    local function icon(file, size, alpha)
        local texture = graphic:CreateTexture(nil, "OVERLAY")
        texture:SetPoint("CENTER")
        texture:SetSize(size, size)
        texture:SetTexture(art..file..".tga")
        texture:SetVertexColor(unpack(UI.Style.Color.success))
        texture:SetAlpha(alpha)
        texture:Hide()
        return texture
    end
    local skin = {arr=graphic.arr, gloss=graphic.arrspecular,
        needle=icon("BeaconChevron", 48, 1), ring=icon("BeaconRing", 49, .5)}
    hooksecurefunc(f, "ShowTraveling", rotate)
    skins[f] = skin
    return skin
end

local function release()
    local d = dock
    if not d then return end
    if d.paint then
        d.skin.needle:Hide()
        d.skin.ring:Hide()
        d.skin.arr:SetAlpha(d.sprite)
        if d.skin.gloss then d.skin.gloss:SetAlpha(d.gloss) end
        d.paint = false
    end
    d.skin = nil
    if d.frame.title:GetAlpha() == 0 then d.frame.title:SetAlpha(d.title) end
    if d.frame.desc:GetAlpha() == 0 then d.frame.desc:SetAlpha(d.desc) end
    if InCombatLockdown() then return end
    local ctrl = d.ctrl
    if usable(ctrl) then
        ctrl:SetScale(d.scale)
        if not d.frame.dragging then
            ctrl:ClearAllPoints()
            for _, point in ipairs(d.points) do ctrl:SetPoint(unpack(point)) end
        end
    end
    dock = nil
end

local function navigation(z, active)
    local p = z and z.Pointer
    local f = active and route(p)
    local ctrl = p and p.ArrowFrameCtrl
    if dock and (f ~= dock.frame or ctrl ~= dock.ctrl) then release() end
    if not usable(f) or not usable(ctrl) or not usable(f.arrow) or not usable(f.title)
        or not usable(f.desc) or f.dragging or f.notice then return release() end
    -- Keep the arrival marker and its live hit area beside the step, with
    -- the distance removed. Stairs, vehicles and warnings retain their text.
    local arrived = f.specialmode == "here" and usable(f.special) and f.special:IsVisible()
    if not arrived and (f.specialmode or not f.arrow:IsVisible()) then return release() end
    -- The first colored span is Zygor's localized distance. A second line
    -- means an actual travel warning; leave the complete native display then.
    local text = f.desc:GetText()
    if not UI.Public(text) or type(text) ~= "string" or text:find("|n") or text:find("\n") then return release() end
    local distance = arrived and "" or text:match("^|c%x%x%x%x%x%x%x%x([^|]+)|r")
    if not distance then return release() end
    if InCombatLockdown() then
        if dock and f == dock.frame and f.desc:GetAlpha() == 0 then return distance end
        return
    end
    if not dock then
        local points = {}
        for i = 1, ctrl:GetNumPoints() do points[i] = {ctrl:GetPoint(i)} end
        if not points[1] then return end
        local scale = ctrl:GetScale()
        local ratio = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
        local skin = makeSkin(f)
        dock = {frame=f, ctrl=ctrl, title=f.title:GetAlpha(), desc=f.desc:GetAlpha(),
            points=points, scale=scale, skin=skin, sprite=skin and skin.arr:GetAlpha(),
            gloss=skin and skin.gloss and skin.gloss:GetAlpha()}
        ctrl:SetScale(scale * ratio * .72)
        local r = UIParent:GetEffectiveScale() / ctrl:GetEffectiveScale()
        ctrl:ClearAllPoints()
        ctrl:SetPoint("CENTER", UIParent, "TOPLEFT", 54*r, -94*r)
    elseif not dock.skin then
        dock.skin = skins[f]
    end
    f.title:SetAlpha(0)
    f.desc:SetAlpha(0)
    return distance
end

function UI.GuideNavigation(z, active, actions)
    -- A changed optional widget must not take down the step itself.
    local good = pcall(surfaces, z, active, actions)
    local ok, distance = pcall(navigation, z, active)
    if not ok then pcall(release) end
    local de = GetLocale() == "deDE"
    UI.GuideNavState = (not good or not ok) and "  ·  API" or not active and "" or
        ((tracker and (de and "  ·  Liste zu" or "  ·  Tracker folded") or "")
        ..(distance and (de and "  ·  Pfeil links" or "  ·  Arrow docked") or ""))
    if ok then return distance end
end
end)
