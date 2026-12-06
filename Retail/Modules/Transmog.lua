local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
local Style = NRF.Style
local function public(v) return not (issecretvalue and issecretvalue(v)) end
local function foreign(frame, fn)
    if not public(frame) or not frame then return false end
    return pcall(function()
        local forbidden=frame:IsForbidden()
        if not public(forbidden) or forbidden then error("forbidden") end
        return fn(frame)
    end)
end
local function hideItemTooltip(owner)
    foreign(GameTooltip,function(tooltip)
        local owned=tooltip:IsOwned(owner)
        if public(owned) and owned then tooltip:Hide() end
    end)
end
-- The badge sits on the Retail HUD footer, so it uses the footer's neutral grey instead of
-- the bronze menu plate. Values mirror the Retail HUD palette (button, pushed, border, highlight).
local footerColors={
    Normal={.16,.16,.16,.96},Pushed={.09,.09,.09,.96},Disabled={.045,.045,.045,.93},Highlight={1,1,1,.12},
}
local footerFonts
local function footerBadge(b)
    for _,key in ipairs({"Left","Middle","Right"}) do
        local piece=b[key]
        if piece and type(piece)~="function" then piece:SetAlpha(0) end
    end
    for state,color in pairs(footerColors) do
        b["Set"..state.."Texture"](b,Style.WHITE)
        local texture=b["Get"..state.."Texture"](b)
        texture:ClearAllPoints();texture:SetPoint("TOPLEFT",1,-1);texture:SetPoint("BOTTOMRIGHT",-1,1)
        texture:SetTexCoord(0,1,0,1);texture:SetDesaturated(false);texture:SetVertexColor(unpack(color))
        if state=="Highlight" then texture:SetBlendMode("ADD") end
    end
    Style.Border(b,{.32,.32,.32,.85},"OVERLAY")
    if CreateFont and b.SetNormalFontObject then
        if not footerFonts then
            footerFonts={}
            for state,color in pairs({Normal={.90,.90,.90,1},Highlight={1,1,1,1},Disabled={.45,.45,.45,1}}) do
                footerFonts[state]=Style.Font(CreateFont("NoRushFlowTransmogBadge"..state),"button","OUTLINE",color)
            end
        end
        b:SetNormalFontObject(footerFonts.Normal)
        b:SetHighlightFontObject(footerFonts.Highlight)
        b:SetDisabledFontObject(footerFonts.Disabled)
    end
    return b
end

Project.CreateTransmog(NRF, {
    foreign = foreign,
    hideTooltip = hideItemTooltip,
    -- Row tooltips are hidden one by one when combat starts.
    hideAllTooltips = function(T)
        if T.rows then for _, row in ipairs(T.rows) do hideItemTooltip(row) end end
    end,
    styleBadge = footerBadge,
    badgeName = "AzerothBuddyTransmogBadge",
    frameName = "AzerothBuddyTransmogFrame",
    slashKey = "AZEROTHBUDDYTRANSMOG",
})
end)
