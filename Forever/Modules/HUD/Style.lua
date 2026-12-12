local _, NRF = ...
NRF.Register("Forever", "UI", function(addonName, ns)
local Style = NRF.CreateForeverStyle(addonName, "UI")
ns.Style = Style

local function setPanelColor(frame, r, g, b, a)
    frame.background:SetColorTexture(r, g, b, a)
end

local function setBorderColor(frame, r, g, b, a)
    for _, edge in ipairs(frame.borders) do edge:SetColorTexture(r, g, b, a) end
end

function Style.Panel(frame)
    -- Fixed edge anchors also work on HUD frames whose dimensions can be secret.
    frame.background = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    frame.background:SetAllPoints(frame)
    frame.background:SetColorTexture(unpack(Style.Color.background))
    frame.borders = Style.Border(frame)
    frame.SetBackdropColor = setPanelColor
    frame.SetBackdropBorderColor = setBorderColor
    return frame
end

end)
