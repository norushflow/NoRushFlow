local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
local uiDB = config.account.ui
local Style = UI.Style
local skinOn = not (uiDB and uiDB.blizzardSkin == false)
local Aurora = NRF.AuroraMenu(Style)
local P = Aurora.Palette

-- Collects the round addon buttons around the minimap (LibDBIcon and loose ones) into one
-- Aurora strip below the minimap. Steps aside when another button manager is running
-- (HidingBar and friends) and can be switched off in the setup (uiDB.minimapBar = false).
local M = {}
UI.MinimapBar = M

local SIZE, GAP, PAD = 24, 4, 4
local CONFLICTS = {"HidingBar", "MBB", "Bazooka", "MinimapButtonButton", "SexyMap"}
-- Blizzard's own minimap parts and anything that is not an addon button.
local IGNORE = {
    MinimapZoomIn = true, MinimapZoomOut = true, MiniMapTracking = true, MiniMapTrackingButton = true,
    MiniMapMailFrame = true, MiniMapMailIcon = true, MiniMapWorldMapButton = true, GameTimeFrame = true,
    MinimapBackdrop = true, MinimapCompassTexture = true, MiniMapInstanceDifficulty = true,
    GuildInstanceDifficulty = true, MiniMapChallengeMode = true, QueueStatusButton = true,
    ExpansionLandingPageMinimapButton = true, GarrisonLandingPageMinimapButton = true,
    AddonCompartmentFrame = true, MinimapPing = true, MiniMapBattlefieldFrame = true,
}
-- Map pins and waypoints (Zygor pointer, HereBeDragons, GatherMate, TomTom ...) are never addon buttons.
local PIN_WORDS = {"pin", "pointer", "waypoint", "arrow", "dot", "marker", "poi", "route", "path", "node",
    "hbd", "herebedragons", "gathermate", "tomtom", "questie", "blip"}
local function isPin(lower)
    for _, word in ipairs(PIN_WORDS) do
        if lower:find(word, 1, true) then return true end
    end
    return false
end
-- File ids of Blizzard's round tracking ring and button background.
local RING_IDS = {[136430] = true, [136467] = true, [136477] = true}

local collected, order = {}, {}
local bar, laying, pending, scanning

local function isAddonLoaded(name)
    local check = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local ok, loaded = pcall(check, name)
    return ok and loaded and true or false
end

function M.Conflict()
    for _, name in ipairs(CONFLICTS) do
        if isAddonLoaded(name) then return name end
    end
end

function M.IsEnabled()
    return uiDB and uiDB.minimapBar ~= false and not M.Conflict()
end

function M.SetEnabled(value)
    uiDB.minimapBar = value and true or false
end

local function isRing(region)
    if not region.GetObjectType or region:GetObjectType() ~= "Texture" then return false end
    local texture = region:GetTexture()
    if type(texture) == "number" then return RING_IDS[texture] or false end
    if type(texture) == "string" then
        texture = texture:lower()
        return texture:find("trackingborder", 1, true) or texture:find("minimap%-background")
            or texture:find("ui%-minimap%-background") or false
    end
    return false
end

local function looksLikeButton(frame, fromGlobals)
    local name = frame.GetName and frame:GetName()
    if name and (IGNORE[name] or name:find("^NoRushFlow")) then return false end
    if name and name:find("^LibDBIcon10_") then return true end
    if name and isPin(name:lower()) then return false end
    if not frame.IsObjectType or not frame:IsObjectType("Button") then return false end
    local width, height = frame:GetWidth(), frame:GetHeight()
    if type(width) ~= "number" or type(height) ~= "number" or width < 16 or width > 50 or height < 16 or height > 50 then
        return false
    end
    -- Zygor builds its own round button (not LibDBIcon), sometimes unnamed or parented outside the minimap.
    local lower = name and name:lower() or ""
    if (lower:find("zygor") or lower:find("zgv")) and (lower:find("button") or lower == "zygorguidesviewermapicon") then
        return true
    end
    if fromGlobals then return false end
    for _, region in ipairs({frame:GetRegions()}) do
        if isRing(region) then return true end
    end
    return (lower:find("minimap.*button") or lower:find("minimap.*icon")) and true or false
end

-- Aurora Kompakt: the strip and its buttons are plates with cut corners (the shape language of the preset).
local function presetShape()
    local k = UI.Kompakt
    return k and k.active and NRF.KompaktShape or nil
end

local function paint(button, hover)
    local color = hover and P.mint or P.rimSoft
    if button.nrfPlate then button.nrfPlate:SetBorder(color) end
    for _, edge in ipairs(button.nrfEdges or {}) do edge:SetColorTexture(color[1], color[2], color[3], color[4] or 1) end
end

-- Hidden instead of only transparent: for textures SetVertexColor also sets the alpha, so an addon
-- that recolours its ring (BuddyReport on errors) would bring it back, oversized beside the slot.
local function conceal(region)
    region:SetAlpha(0)
    if region.Hide then region:Hide() end
end

local function skin(button)
    if button.nrfSkinned then return end
    button.nrfSkinned = true
    for _, region in ipairs({button:GetRegions()}) do
        if isRing(region) then conceal(region) end
    end
    local icon = button.icon or button.Icon
    if not icon then
        for _, region in ipairs({button:GetRegions()}) do
            if region.GetObjectType and region:GetObjectType() == "Texture" and not isRing(region)
                and region:GetAlpha() > 0 and region:GetTexture() then icon = region break end
        end
    end
    if icon and icon.ClearAllPoints then
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
        if icon.SetDrawLayer then icon:SetDrawLayer("ARTWORK", 2) end
    end
    for _, key in ipairs({"border", "background", "Border", "Background"}) do
        local region = button[key]
        if type(region) == "table" and region.SetAlpha and region ~= icon then conceal(region) end
    end
    local shape = presetShape()
    local drawn = shape and pcall(function()
        button.nrfPlate = shape.Plate(button, {cut = 4, corners = "tl,br", fill = P.sunken, border = P.rimSoft})
    end)
    if not drawn then
        local plate = button:CreateTexture(nil, "BACKGROUND", nil, -3)
        plate:SetAllPoints(button)
        Aurora.Gradient(plate, "VERTICAL", P.surface, P.sunken)
        button.nrfEdges = Style.Border(button, P.rimSoft, "BORDER")
    end
    local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
    if highlight and highlight.SetColorTexture then
        highlight:SetColorTexture(P.mint[1], P.mint[2], P.mint[3], .16)
        highlight:SetAllPoints(button)
    end
    button:HookScript("OnEnter", function() paint(button, true) end)
    button:HookScript("OnLeave", function() paint(button, false) end)
end

local function visible(button)
    return button:IsShown()
end

function M.Layout()
    if not bar then return end
    if InCombatLockdown() then pending = true return end
    laying = true
    pcall(function()
        local shown = {}
        for _, button in ipairs(order) do
            if visible(button) then shown[#shown + 1] = button end
        end
        local width = Minimap and Minimap:GetWidth()
        if type(width) ~= "number" or not UI.Public(width) or width <= 0 then width = 240 end
        local columns = math.max(1, math.floor((width - 2 * PAD + GAP) / (SIZE + GAP)))
        local rows = math.ceil(#shown / columns)
        bar:SetShown(#shown > 0)
        if #shown == 0 then return end
        bar:SetSize(math.min(#shown, columns) * (SIZE + GAP) - GAP + 2 * PAD, rows * (SIZE + GAP) - GAP + 2 * PAD)
        for index, button in ipairs(shown) do
            local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
            button:SetParent(bar)
            button:SetFrameStrata(bar:GetFrameStrata())
            button:SetFrameLevel(bar:GetFrameLevel() + 3)
            button:SetSize(SIZE, SIZE)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD + column * (SIZE + GAP), -PAD - row * (SIZE + GAP))
        end
    end)
    laying = false
    M.Anchor()
end

-- Hangs the strip under the lowest visible XP/reputation bar, or directly under the minimap.
function M.Anchor()
    if not bar or InCombatLockdown() or not Minimap then return end
    pcall(function()
        local anchor = Minimap
        local manager = StatusTrackingBarManager
        if manager and manager.barContainers then
            for _, container in ipairs(manager.barContainers) do
                if container:IsShown() and UI.Public(container:IsShown()) then anchor = container end
            end
        end
        bar:SetScale(Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale())
        bar:ClearAllPoints()
        if UI.Kompakt and UI.Kompakt.active then
            -- Aurora Kompakt: above the map (the Dungeon Transmog badge takes the place below it).
            bar:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 5)
            if UI.Kompakt.PlaceTransmog then UI.Kompakt.PlaceTransmog() end
        elseif anchor == Minimap then bar:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -5)
        else bar:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -GAP) end
    end)
end

local function queue()
    if pending or laying then return end
    pending = true
    C_Timer.After(0, function()
        pending = nil
        M.Layout()
    end)
end

local function collect(button)
    if collected[button] then return end
    collected[button] = true
    order[#order + 1] = button
    pcall(function()
        skin(button)
        -- The strip owns the position: no dragging around the minimap rim, and addon repositioning is undone.
        if button.RegisterForDrag then button:RegisterForDrag() end
        hooksecurefunc(button, "SetPoint", function() if not laying then queue() end end)
        button:HookScript("OnShow", queue)
        button:HookScript("OnHide", queue)
    end)
end

function M.Scan()
    if scanning or not bar or not M.IsEnabled() then return end
    scanning = true
    pcall(function()
        local lib = LibStub and LibStub("LibDBIcon-1.0", true)
        if lib and lib.GetButtonList then
            for _, name in ipairs(lib:GetButtonList()) do
                local button = _G["LibDBIcon10_" .. name]
                if button then collect(button) end
            end
        end
        if Minimap and Minimap.GetChildren then
            for _, child in ipairs({Minimap:GetChildren()}) do
                if UI.Public(child) and not child:IsForbidden() and looksLikeButton(child) then collect(child) end
            end
        end
        -- Named globals: addons whose button hangs outside Minimap's child list (Zygor).
        for key, value in pairs(_G) do
            if type(key) == "string" and type(value) == "table" and (key:find("Zygor") or key:find("ZGV"))
                and key:lower():find("mini") and UI.Public(value) and value.IsForbidden
                and not value:IsForbidden() and looksLikeButton(value, true) then
                collect(value)
            end
        end
        local own = _G.AzerothBuddyMinimapButton
        if own then collect(own) end
        local zygor = _G.ZygorGuidesViewerMapIcon
        if zygor and UI.Public(zygor) and not zygor:IsForbidden() then collect(zygor) end
    end)
    scanning = false
    M.Layout()
end

-- Aurora Kompakt: the Omnium button. It replaces Blizzard's expansion landing page orb (hidden by the
-- preset) and opens the NoRushFlow Omniumfoliant window.
local function createOmnium()
    if not (UI.Kompakt and UI.Kompakt.active) or collected.omnium or not bar then return end
    collected.omnium = true
    local button = CreateFrame("Button", "NoRushFlowOmniumButton", bar)
    button:SetSize(SIZE, SIZE)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    local icon = "Interface\\Icons\\INV_Misc_Book_09"
    -- Same picture as the Blizzard orb where it can be read.
    pcall(function()
        local source = _G.ExpansionLandingPageMinimapButton
        local normal = source and source.GetNormalTexture and source:GetNormalTexture()
        local atlas = normal and normal.GetAtlas and normal:GetAtlas()
        if UI.Public(atlas) and type(atlas) == "string" and atlas ~= "" then button.icon:SetAtlas(atlas) icon = nil end
    end)
    if icon then button.icon:SetTexture(icon) end
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(_, mouse)
        if InCombatLockdown() then return end
        if mouse == "RightButton" or IsShiftKeyDown() then
            -- NoRushFlow's own window.
            local open = SlashCmdList and (SlashCmdList.NRFOMNIUM or SlashCmdList.NORUSHFLOW)
            if open then open(SlashCmdList.NRFOMNIUM and "" or "omnium") end
        else
            -- The original: what Blizzard's orb does (its own function, or its own click handler).
            pcall(function()
                if type(_G.ToggleExpansionLandingPage) == "function" then
                    _G.ToggleExpansionLandingPage()
                else
                    local orb = _G.ExpansionLandingPageMinimapButton
                    local click = orb and orb.GetScript and orb:GetScript("OnClick")
                    if click then click(orb, "LeftButton")
                    elseif orb and type(orb.OnClick) == "function" then orb:OnClick("LeftButton") end
                end
            end)
        end
    end)
    local de = GetLocale() == "deDE"
    local function tr(german, english) return de and german or NRF.Inline(german, english) end
    button:SetScript("OnEnter", function(self)
        local tip = Style.Tooltip(self, "ANCHOR_LEFT")
        tip:SetText("NoRushFlow · " .. tr("Omniumfoliant", "Omnium Tome"))
        tip:AddLine(tr("Linksklick: Original (Blizzard-Landing-Page)", "Left click: original (Blizzard landing page)"), .8, .8, .8, true)
        tip:AddLine(tr("Rechtsklick oder Umschalt+Linksklick: NoRushFlow-Omniumfoliant", "Right click or Shift+left click: NoRushFlow Omnium Tome"), .8, .8, .8, true)
        tip:Show()
    end)
    button:SetScript("OnLeave", function(self) Style.HideTooltip(self) end)
    order[#order + 1] = button
    pcall(function()
        skin(button)
        button:HookScript("OnShow", queue)
        button:HookScript("OnHide", queue)
    end)
end

local function create()
    if bar or not M.IsEnabled() then return end
    bar = CreateFrame("Frame", "NoRushFlowMinimapBar", UIParent)
    bar:SetSize(2 * PAD + SIZE, 2 * PAD + SIZE)
    bar:SetFrameStrata("MEDIUM")
    bar:EnableMouse(true)
    local shape = presetShape()
    if not (shape and pcall(function()
        shape.Plate(bar, {cut = 8, corners = "tl", fill = P.surface, border = P.rimSoft})
    end)) then
        Aurora.Inset(bar)
        if skinOn then Aurora.AuroraLine(bar, 1) end
    end
    bar:Hide()
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and lib.RegisterCallback then
        pcall(lib.RegisterCallback, M, "LibDBIcon_IconCreated", function() C_Timer.After(0.2, M.Scan) end)
    end
    createOmnium()
end

local scanQueued
local function rescan()
    if scanQueued then return end
    scanQueued = true
    C_Timer.After(1, function() scanQueued = nil create() M.Scan() end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ADDON_LOADED", "PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then pending = nil M.Layout() end
    else rescan() end
end)
-- Late buttons: a few follow-up scans after login catch addons that build theirs lazily.
for _, delay in ipairs({2, 6, 15}) do C_Timer.After(delay, rescan) end
rescan()
end)
