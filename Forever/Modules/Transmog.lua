local _, Project = ...
Project.Register("Forever", "NRF", function(...)
local _, NRF = ...
local Style = NRF.Style

Project.CreateTransmog(NRF, {
    foreign = NRF.Foreign,
    hideTooltip = function() NRF.HideTooltip() end,
    hideAllTooltips = function() NRF.HideTooltip() end,
    panelHide = NRF.HideTooltip,
    styleBadge = Style.Button,
    badgeName = "ForeverbuddyTransmogBadge",
    frameName = "ForeverbuddyTransmogFrame",
    slashKey = "FOREVERBUDDYTRANSMOG",
})
end)
