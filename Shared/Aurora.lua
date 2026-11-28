local _, NRF = ...

-- NoRushFlow Aurora's "Nordlicht am Lagerfeuer" palette.
local petrol = {16/255, 39/255, 41/255, .98}
local mint = {148/255, 237/255, 205/255, 1}
local amber = {248/255, 217/255, 149/255, 1}
local ink = {.95, .96, .92, 1}
local muted = {.68, .79, .76, 1}
local rim = {.25, .46, .40, .9}
local inset = {.035, .09, .095, .96}
local buttonFill = {.09, .22, .21, 1}
local cache = {}

function NRF.AuroraMenu(base)
    if cache[base] then return cache[base] end
    local style = setmetatable({}, { __index = base })
    style.Color = setmetatable({
        background = petrol, header = buttonFill, gold = amber, text = ink, muted = muted,
        border = rim, bronze = rim, selected = mint, button = buttonFill, inset = inset,
    }, { __index = base.Color })

    function style.Text(parent, role, color, flags)
        return base.Text(parent, role, color or ((role == "title" or role == "heading") and amber or ink), flags)
    end

    function style.Divider(frame, color)
        return base.Divider(frame, color or rim)
    end

    function style.Window(frame, height)
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        local background = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
        background:SetAllPoints(frame)
        background:SetColorTexture(unpack(petrol))
        local header = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
        header:SetHeight(height - 1)
        header:SetColorTexture(unpack(buttonFill))
        base.Border(frame, rim)
        local accent = style.Divider(frame, mint)
        accent:SetPoint("TOPLEFT", frame, "TOPLEFT", base.Spacing.inset, -height)
        accent:SetWidth(40)
        return frame
    end

    function style.Inset(frame)
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        local background = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
        background:SetAllPoints(frame)
        background:SetColorTexture(unpack(inset))
        base.Border(frame, rim)
        return frame
    end

    function style.Button(button)
        base.Button(button)
        for getter, color in pairs({
            GetNormalTexture = buttonFill, GetPushedTexture = petrol,
            GetDisabledTexture = inset, GetHighlightTexture = mint,
        }) do
            local texture = button[getter](button)
            if texture then
                texture:SetColorTexture(color[1], color[2], color[3], getter == "GetHighlightTexture" and .15 or color[4])
            end
        end
        return button
    end

    function style.Select(button, selected)
        if not button.styleSelection and selected then
            local marker = style.Divider(button, mint)
            marker:SetDrawLayer("OVERLAY", 2)
            marker:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 5, 1)
            marker:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -5, 1)
            button.styleSelection = marker
        end
        if button.styleSelection then button.styleSelection:SetShown(selected) end
    end

    cache[base] = style
    return style
end
