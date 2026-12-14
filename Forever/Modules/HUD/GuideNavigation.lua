local _, Project = ...
Project.Register("Forever", "UI", function(addonName, UI, config)
-- Leave Zygor's controls and secure actions intact.
local tracker, tools, dock
local skins = setmetatable({}, {__mode="k"})
local art = "Interface\\AddOns\\"..addonName.."\\Shared\\Media\\"

-- Combat events and the client's lockdown flag can change on different frames.
function UI.GuideLocked()
    return UI.guideSuspended or InCombatLockdown()
end

-- A closed viewer has no native item bar. Keep a single fixed item action
-- independent of the guide and quest frames, which move even in combat.
local hearth
local function cooldown()
    if not hearth or not hearth.active or InCombatLockdown() then return end
    local start, duration = C_Container.GetItemCooldown(6948)
    if UI.Public(start) and UI.Public(duration) then
        hearth.cooldown:SetCooldown(start or 0, duration or 0)
    end
end

local function makeHearth()
    local b = CreateFrame("Button", "NoRushFlowForeverHearth", UIParent, "SecureActionButtonTemplate")
    b:Hide()
    UI.Style.Icon(b)
    b:SetSize(36, 36)
    b:SetFrameStrata("MEDIUM")
    b:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    b:SetAttribute("type1", "item")
    b:SetAttribute("item1", "item:6948")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(.08, .92, .08, .92)
    icon:SetTexture(select(5, C_Item.GetItemInfoInstant(6948)) or 134414)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(icon)
    b:RegisterEvent("BAG_UPDATE_COOLDOWN")
    b:SetScript("OnEvent", cooldown)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:6948")
        GameTooltip:Show()
    end)
    local function leave()
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    b:SetScript("OnLeave", leave)
    b:SetScript("OnHide", leave)
    return b
end

function UI.PositionHearth(x, y)
    if InCombatLockdown() then return end
    if not x then
        if hearth and hearth.active then
            UnregisterStateDriver(hearth, "visibility")
            hearth:Hide()
            hearth.active = false
        end
        return
    end
    hearth = hearth or makeHearth()
    if hearth.x ~= x or hearth.y ~= y then
        hearth:ClearAllPoints()
        hearth:SetPoint("LEFT", UIParent, "TOPLEFT", x, y)
        hearth.x, hearth.y = x, y
    end
    if not hearth.active then
        RegisterStateDriver(hearth, "visibility", "[combat] hide; show")
        hearth.active = true
    end
    cooldown()
end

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
    if UI.GuideLocked() then return end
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
    tools = conceal(tools, active and (not actions or actions == "hearth") and enabled and bar and bar.Frame or nil,
        enabled and bar and bar.Active ~= false)
end

local function independent(way)
    return way and (way.type == "manual" or way.type == "corpse" or way.source == "findnpc")
end

-- Zygor 1.6 replaces its direction sprite with a secure sibling button on
-- teleport legs. Require the live item action, not just a planned route node.
local function travelHearth(f, way)
    local icon = f.ArrowIcon
    local node = way.pathnode
    if not node or not usable(icon) or not icon:IsVisible() or not UI.Public(icon.item)
        or icon.item ~= 6948 or (node.item or (node.link and node.link.item)) ~= 6948 then return end
    local kind = icon:GetAttribute("type")
    if UI.Public(kind) and kind == "item" then return icon end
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
    local travel = travelHearth(f, way)
    if not goal and way.type ~= "way" and not (node and node.type == "way") and not (dest and dest.type == "way")
        and not (travel and way.type == "route") then return end
    return f, goal, travel
end

function UI.GuideDestination(z)
    if UI.GuideLocked() then return end
    local _, goal = route(z.Pointer)
    return goal
end

-- Travel uses the viewer's own direction, click target and arrival state.
-- Paint only the sprite textures. The secure button, its parent and all
-- special icons (stairs, taxi, etc.) keep their native handlers.
local function rotate(f, _, angle)
    if UI.GuideLocked() then return end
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
    if not d or UI.GuideLocked() then return end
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
    local f, _, travel
    if active then f, _, travel = route(p) end
    local ctrl = p and p.ArrowFrameCtrl
    if dock and (f ~= dock.frame or ctrl ~= dock.ctrl or travel ~= dock.travel) then release() end
    if not usable(f) or not usable(ctrl) or not usable(f.arrow) or not usable(f.title)
        or not usable(f.desc) or f.dragging or f.notice then return release() end
    -- Keep the arrival marker and its live hit area beside the step, with
    -- the distance removed. Stairs, vehicles and warnings retain their text.
    local arrived = f.specialmode == "here" and usable(f.special) and f.special:IsVisible()
    if not travel and not arrived and (f.specialmode or not f.arrow:IsVisible()) then return release() end
    -- The first colored span is Zygor's localized distance. A second line
    -- means an actual travel warning; leave the complete native display then.
    local text = f.desc:GetText()
    if not UI.Public(text) then return release() end
    if travel and not text then text = "" end
    if type(text) ~= "string" or text:find("|n") or text:find("\n") then return release() end
    local distance = (travel or arrived) and "" or text:match("^|c%x%x%x%x%x%x%x%x([^|]+)|r")
    if not distance then return release() end
    if not dock then
        local points = {}
        for i = 1, ctrl:GetNumPoints() do points[i] = {ctrl:GetPoint(i)} end
        if not points[1] then return end
        local scale = ctrl:GetScale()
        local ratio = UIParent:GetEffectiveScale() / f:GetEffectiveScale() * .72
        local skin
        if travel then
            -- Move the common controller. The original click target and its
            -- cooldown follow the artwork, leaving no hit area at the old spot.
            local width = travel:GetWidth()
            if not UI.Public(width) or not width or width <= 0 or travel:GetParent() ~= ctrl then return end
            ratio = 36 * UIParent:GetEffectiveScale() / (width * travel:GetEffectiveScale())
        else
            skin = makeSkin(f)
        end
        dock = {frame=f, ctrl=ctrl, travel=travel, title=f.title:GetAlpha(), desc=f.desc:GetAlpha(),
            points=points, scale=scale, skin=skin, sprite=skin and skin.arr:GetAlpha(),
            gloss=skin and skin.gloss and skin.gloss:GetAlpha()}
        ctrl:SetScale(scale * ratio)
        local r = UIParent:GetEffectiveScale() / ctrl:GetEffectiveScale()
        ctrl:ClearAllPoints()
        ctrl:SetPoint("CENTER", UIParent, "TOPLEFT", (travel and 50 or 54)*r, (travel and -88 or -94)*r)
    elseif not travel and not dock.skin then
        dock.skin = skins[f]
    end
    f.title:SetAlpha(0)
    f.desc:SetAlpha(0)
    return distance, travel and f.title
end

function UI.GuideNavigation(z, active, actions)
    if UI.GuideLocked() then return end
    -- A changed optional widget must not take down the step itself.
    local good = pcall(surfaces, z, active, actions)
    local ok, distance, travelTitle = pcall(navigation, z, active)
    if not ok then pcall(release) end
    local de = GetLocale() == "deDE"
    UI.GuideNavState = (not good or not ok) and "  ·  API" or not active and "" or
        ((tracker and (de and "  ·  Liste zu" or "  ·  Tracker folded") or "")
        ..(distance and (de and "  ·  Pfeil links" or "  ·  Arrow docked") or ""))
    if ok then return distance, travelTitle end
end
end)
