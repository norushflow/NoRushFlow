local _, NRF = ...
-- Keep the add-on buttons together below the map, clear of the zone label.
NRF.Register("Forever", "UI", function(...)
local _, UI, config = ...
local Style = UI.Style
local Color = Style.Color

-- Preserve the existing map position and the native below-map header option.
local function hideCoordinates()
    local box = MinimapCluster and MinimapCluster.MinimapContainer
    local coords = box and box.PlayerCoords
    if coords then coords:SetAlpha(0) end
end
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    pcall(hideCoordinates)
end)

NRF.CreateMinimapBar(UI, config, {
    palette = {rimSoft = Color.border, mint = Color.gold, sunken = Color.inset, surface = Color.background},
    own = "ForeverbuddyMinimapButton",
    omnium = false,
    buttonPlate = function(button)
        local plate = button:CreateTexture(nil, "BACKGROUND", nil, -3)
        plate:SetAllPoints(button)
        plate:SetColorTexture(Color.inset[1], Color.inset[2], Color.inset[3], .55)
        return Style.Border(button, Color.border, "BORDER")
    end,
    barPlate = function() end,
    anchor = function(bar)
        local header = MinimapCluster and MinimapCluster.ZoneTextButton
        local below = header and header:GetPoint(1) == "BOTTOM"
        bar:SetScale(.84 * Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale())
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", below and header or Minimap, "BOTTOMRIGHT", 0, -8)
    end,
})
end)
