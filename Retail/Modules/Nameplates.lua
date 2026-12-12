local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
local Style = UI.Style
-- Blizzard's nameplates in the compact look: flat fills, a dark track, a hairline and Aurora colours. Only the
-- drawing changes: size, position, auras and visibility stay Blizzard's, no CVar is written and nothing is stored
-- on Blizzard frames. Forbidden plates (friendly ones in instances) are never touched.
local uiDB = config and config.account and config.account.ui
local enabled = not (uiDB and uiDB.blizzardSkin == false)
local WHITE = "Interface\\Buttons\\WHITE8X8"
local DARK = {0, 0, 0, .85}

local weak = function() return setmetatable({}, {__mode = "k"}) end
local plates, castColor = weak(), weak()

local function public(...)
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if not UI.Public(value) or type(value) ~= "number" then return false end
    end
    return true
end

local function paint(rim, r, g, b, a)
    for _, edge in pairs(rim) do edge:SetColorTexture(r, g, b, a) end
end

-- Blizzard's plain reaction colours in the Aurora tones; class, threat blends and tapped grey stay.
local function healthColor(frame)
    local bar = frame.healthBar
    if not bar then return end
    local r, g, b = bar:GetStatusBarColor()
    if not public(r, g, b) or b > .1 then return end
    local pal, color = UI.Kompakt.pal, nil
    if r > .9 and g < .1 then color = pal.hostile
    elseif r > .9 and g > .9 then color = pal.accent
    elseif r < .1 and g > .9 then color = pal.pet end
    if color then bar:SetStatusBarColor(color[1], color[2], color[3]) end
end

local function selection(bar)
    local parts, border = plates[bar], bar.selectedBorder
    if not parts or not border then return end
    border:SetAlpha(0)
    local shown = border:IsShown()
    if UI.Public(shown) and shown then
        local r, g, b = border:GetVertexColor()
        if public(r, g, b) then paint(parts.rim, r, g, b, 1); return end
    end
    paint(parts.rim, DARK[1], DARK[2], DARK[3], DARK[4])
end

local function track(bar)
    local back = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
    back:SetAllPoints(bar)
    back:SetColorTexture(unpack(UI.Kompakt.pal.track))
    return back
end

local function healthParts(bar)
    local parts = plates[bar]
    if parts then return parts end
    parts = {back = track(bar), rim = Style.Border(bar, DARK, "OVERLAY", 6)}
    plates[bar] = parts
    if type(bar.UpdateSelectionBorder) == "function" then hooksecurefunc(bar, "UpdateSelectionBorder", selection) end
    return parts
end

-- Flat fill in Aurora colours, chosen by the atlas Blizzard asks for. A secret atlas stays Blizzard's.
local function castKind(asset)
    if not UI.Public(asset) or type(asset) ~= "string" then return nil end
    local pal = UI.Kompakt.pal
    if asset:find("uninterrupt", 1, true) then return pal.muted end
    if asset:find("interrupted", 1, true) then return pal.hostile end
    if asset:find("channel", 1, true) then return pal.channel end
    if asset:find("castingbar", 1, true) then return pal.accent end
end

local function castFill(bar)
    local color = castColor[bar]
    local fill = color and bar:GetStatusBarTexture()
    if not fill then return end
    fill:SetTexture(WHITE)
    fill:SetVertexColor(color[1], color[2], color[3], 1)
end

local function castParts(bar)
    if plates[bar] then return end
    plates[bar] = {back = track(bar), rim = Style.Border(bar, DARK, "OVERLAY", 6)}
    hooksecurefunc(bar, "SetStatusBarTexture", function(self, asset)
        castColor[self] = castKind(asset)
        castFill(self)
    end)
    -- Blizzard sets the colour right after the texture: put ours back.
    hooksecurefunc(bar, "SetStatusBarColor", castFill)
end

local function restyle(frame)
    local bar = frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar
    if bar then
        healthParts(bar)
        if bar.barTexture then bar.barTexture:SetTexture(WHITE) end
        if bar.bgTexture then bar.bgTexture:SetAlpha(0) end
        if bar.deselectedOverlay then bar.deselectedOverlay:SetColorTexture(0, 0, 0, .18) end
        selection(bar)
        healthColor(frame)
    end
    local cast = frame.CastBarsContainer and frame.CastBarsContainer.castBar
    if cast then
        castParts(cast)
        if cast.Background then cast.Background:SetAlpha(0) end
        if cast.Border then cast.Border:SetAlpha(0) end
    end
end

local function apply(frame)
    UI.Foreign(frame, function()
        if not plates[frame] then
            plates[frame] = true
            -- Blizzard puts its atlases back whenever it lays the plate out again.
            if type(frame.UpdateAnchors) == "function" then
                hooksecurefunc(frame, "UpdateAnchors", function(self) UI.Foreign(self, restyle) end)
            end
        end
        restyle(frame)
    end)
end

local function add(unit)
    -- The preview in Blizzard's options adds a plate for a player name, which the lookup rejects.
    if not UI.Public(unit) or type(unit) ~= "string" or not unit:match("^nameplate%d+$") then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if plate and plate.UnitFrame then apply(plate.UnitFrame) end
end

function UI.CreateNameplates()
    if not enabled or UI.nameplates or not NamePlateDriverFrame or not C_NamePlate then return end
    UI.nameplates = true
    hooksecurefunc(NamePlateDriverFrame, "OnNamePlateAdded", function(_, unit) add(unit) end)
    hooksecurefunc("CompactUnitFrame_UpdateHealthColor", function(frame)
        if plates[frame] then UI.Foreign(frame, healthColor) end
    end)
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        if plate.UnitFrame then apply(plate.UnitFrame) end
    end
end
end)
