local _, Project = ...
-- One source for Forever's HUD, settings, bags and the optional guide.
-- The two components can be enabled independently, including during legacy migration.
local Color = {
    background = {13/255, 23/255, 26/255, .97},
    inset = {.025, .055, .065, .94},
    header = {.10, .16, .17, .50},
    border = {.39, .44, .42, .86},
    bronze = {.54, .65, .61, 1},
    gold = {1, 218/255, 139/255, 1},
    text = {250/255, 246/255, 233/255, 1},
    muted = {192/255, 203/255, 200/255, 1},
    disabled = {.52, .57, .56, 1},
    button = {.12, .20, .21, 1},
    highlight = {146/255, 224/255, 195/255, .18},
    selected = {1, 218/255, 139/255, 1},
    success = {146/255, 224/255, 195/255, 1},
    danger = {248/255, 136/255, 114/255, 1},
    info = {130/255, 189/255, 1, 1},
    transparent = {0, 0, 0, 0},
}
Color.amber, Color.mint = Color.gold, Color.success

-- Expose the same public keys as the other client without selecting a Retail preset.
if Project.client == "Forever" then
    Project.ForeverColors = {
        night = Color.background, inset = Color.inset, rim = Color.border, rimBright = Color.bronze,
        ink = Color.text, muted = Color.muted, amber = Color.gold, mint = Color.success,
        surface = Color.button, raised = Color.header, disabled = Color.disabled,
        petrol = Color.background, sunken = Color.inset, rimSoft = Color.border, glyph = Color.text,
        success = Color.success, danger = Color.danger, info = Color.info,
    }
end

function Project.CreateForeverStyle(addonName, component)
local Style = {Color = Color, forever = true}
Style.Spacing = {small = 4, gap = 8, inset = 12, panel = 16}
Style.WHITE = "Interface\\Buttons\\WHITE8X8"
local sizes = {title = 22, heading = 15, body = 13, small = 11, button = 13, hud = 12, tooltip = 13}
local fontFile = "Interface\\AddOns\\NoRushFlow\\Shared\\Media\\Inter-SemiBold.ttf"
local fontPath

function Style.Bar(bar)
    bar:SetStatusBarTexture(Style.WHITE)
end

function Style.BarTexture(texture)
    texture:SetTexture(Style.WHITE)
end

function Style.Hex(color)
    local r, g, b = unpack(color)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5), math.floor(b * 255 + .5))
end

function Style.Font(region, role, flags, color)
    if not region then return end
    local size = type(role) == "number" and role or sizes[role] or sizes.body
    flags = flags or ""
    if not fontPath then
        local locale = GetLocale and GetLocale()
        if locale ~= "koKR" and locale ~= "zhCN" and locale ~= "zhTW" then
            -- Probe the optional font once. Some clients raise for missing assets.
            local ok, loaded = pcall(region.SetFont, region, fontFile, size, flags)
            if ok and loaded ~= false then fontPath = fontFile end
        end
        if not fontPath then
            fontPath = (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
            region:SetFont(fontPath, size, flags)
        end
    else
        region:SetFont(fontPath, size, flags)
    end
    if color then region:SetTextColor(unpack(color)) end
    return region
end

function Style.Text(parent, role, color, flags)
    local text = parent:CreateFontString(nil, "OVERLAY")
    local heading = role == "title" or role == "heading"
    Style.Font(text, role, flags, color or (heading and Color.gold or Color.text))
    text:SetShadowColor(0, 0, 0, .9)
    text:SetShadowOffset(1, -1)
    return text
end

local function fill(frame, layer, subLevel, color)
    local texture = frame:CreateTexture(nil, layer, nil, subLevel)
    texture:SetAllPoints(frame)
    texture:SetColorTexture(unpack(color))
    return texture
end

function Style.Divider(frame, color)
    local edge = frame:CreateTexture(nil, "BORDER")
    edge:SetHeight(1)
    edge:SetColorTexture(unpack(color or Color.border))
    return edge
end

function Style.Border(frame, color, layer, subLevel)
    local borders = {}
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local edge = frame:CreateTexture(nil, layer or "BORDER", nil, subLevel)
        if side == "TOP" or side == "BOTTOM" then
            edge:SetPoint(side .. "LEFT", frame, side .. "LEFT")
            edge:SetPoint(side .. "RIGHT", frame, side .. "RIGHT")
            edge:SetHeight(1)
        else
            edge:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, -1)
            edge:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, 1)
            edge:SetWidth(1)
        end
        edge:SetColorTexture(unpack(color or Color.border))
        borders[#borders + 1] = edge
    end
    return borders
end

function Style.Window(frame, headerHeight, opacity)
    if frame.SetBackdrop then frame:SetBackdrop(nil) end
    headerHeight = headerHeight or 38
    local left, top, right = 1, 1, -1
    local tint = fill(frame, "BACKGROUND", -5, Color.background)
    if opacity then
        local c = Color.background
        tint:SetColorTexture(c[1], c[2], c[3], opacity)
    end
    Style.Border(frame)
    local header = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", right, -top)
    header:SetHeight(headerHeight - top)
    header:SetColorTexture(unpack(Color.header))
    local divider = Style.Divider(frame)
    divider:SetPoint("TOPLEFT", frame, "TOPLEFT", Style.Spacing.inset, -headerHeight)
    divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Style.Spacing.inset, -headerHeight)
    return frame
end

function Style.Inset(frame)
    if frame.SetBackdrop then frame:SetBackdrop(nil) end
    fill(frame, "BACKGROUND", -5, Color.inset)
    Style.Border(frame)
    return frame
end

local buttonFonts
local function nameplateFill(button, texture, r, g, b)
    if not texture then return end
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", button, "TOPLEFT", 5, -4)
    texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -5, 4)
    texture:SetDrawLayer("BACKGROUND", 1)
    texture:SetVertexColor(r, g, b)
end

function Style.Button(button)
    button.styleSelection = false
    if CreateFont and button.SetNormalFontObject then
        if not buttonFonts then
            buttonFonts = {}
            for _, state in ipairs({"Normal", "Highlight", "Disabled"}) do
                local font = CreateFont(addonName .. component .. "ButtonFont" .. state)
                local color = state == "Disabled" and Color.disabled or (state == "Highlight" and Color.gold or Color.text)
                Style.Font(font, "button", "OUTLINE", color)
                buttonFonts[state] = font
            end
        end
        button:SetNormalFontObject(buttonFonts.Normal)
        button:SetHighlightFontObject(buttonFonts.Highlight)
        button:SetDisabledFontObject(buttonFonts.Disabled)
    elseif button.GetFontString then
        Style.Font(button:GetFontString(), "button", "OUTLINE", Color.text)
    end
    for _, key in ipairs({"Left", "Middle", "Right"}) do
        local piece = button[key]
        if piece and type(piece) ~= "function" then piece:SetAlpha(0) end
    end
    if button.SetNormalTexture and button.SetDisabledTexture and button.SetPushedTexture then
        button:SetNormalTexture(Style.WHITE)
        button:SetPushedTexture(Style.WHITE)
        button:SetDisabledTexture(Style.WHITE)
        nameplateFill(button, button:GetNormalTexture(), unpack(Color.button, 1, 3))
        nameplateFill(button, button:GetPushedTexture(), .16, .27, .27)
        nameplateFill(button, button:GetDisabledTexture(), .08, .12, .13)
    end
    -- Longer translations: shrink the label until it fits inside the button instead of overflowing.
    function button:NRFFitLabel()
        local label = self.GetFontString and self:GetFontString()
        local width = self.GetWidth and self:GetWidth() or 0
        if not (label and label.GetFont and width > 40) then return end
        local face, size, flags = label:GetFont()
        if not face or not size then return end
        self.nrfBaseSize = self.nrfBaseSize or size
        local base = self.nrfBaseSize
        if base ~= size then label:SetFont(face, base, flags) end
        local textWidth = label:GetStringWidth() or 0
        local room = width - 14
        if textWidth > room and textWidth > 0 then
            label:SetFont(face, math.max(9, math.floor(base * room / textWidth)), flags)
        end
    end
    if button.SetText then
        local setText = button.SetText
        button.SetText = function(self, text)
            setText(self, text)
            self:NRFFitLabel()
        end
    end
    button:NRFFitLabel()
    return button
end

function Style.Close(button)
    -- The glyph is part of Blizzard's close-button atlas. Keep its shape and native states.
    for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
        local texture = button[method] and button[method](button)
        if texture and type(texture) ~= "function" then
            texture:SetDesaturated(true)
            texture:SetVertexColor(unpack(Color.muted, 1, 3))
        end
    end
    return button
end

function Style.Select(button, selected)
    if not button.styleSelection and selected then
        local marker = Style.Divider(button, Color.selected)
        marker:SetDrawLayer("OVERLAY", 2)
        marker:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 5, 1)
        marker:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -5, 1)
        button.styleSelection = marker
    end
    if button.styleSelection then button.styleSelection:SetShown(selected and true or false) end
end

function Style.Icon(button)
    button.styleSelection = false
    local background = button:CreateTexture(nil, "BACKGROUND", nil, -5)
    background:SetAllPoints(button)
    Style.BarTexture(background)
    background:SetVertexColor(unpack(Color.button))
    Style.Border(button, Color.bronze, "OVERLAY", 2)
    if not button:GetHighlightTexture() then
        button:SetHighlightTexture(Style.WHITE, "ADD")
        local highlight = button:GetHighlightTexture()
        if highlight then highlight:SetVertexColor(unpack(Color.highlight)) end
    end
    return button
end

function Style.Check(button)
    local label = button.Text or button.text
    if label and type(label) ~= "function" then Style.Font(label, "body", nil, Color.text) end
    return button
end

function Style.EditBox(box)
    Style.Font(box, "body", nil, Color.text)
    -- Preserve native focus and input handling. Recolor the template's rim.
    for _, key in ipairs({"Left", "Middle", "Right"}) do
        local piece = box[key]
        if piece and type(piece) ~= "function" then
            piece:SetDesaturated(true)
            piece:SetVertexColor(unpack(Color.muted, 1, 3))
        end
    end
    return box
end

local tooltip
local tooltipName = addonName .. component .. "DesignTooltip"

function Style.Tooltip(owner, anchor)
    if not tooltip then
        tooltip = CreateFrame("GameTooltip", tooltipName, UIParent, "GameTooltipTemplate")
    end
    tooltip:SetOwner(owner, anchor)
    tooltip:ClearLines()
    local slice = tooltip.NineSlice
    if slice then
        slice:SetCenterColor(unpack(Color.inset))
        slice:SetBorderColor(unpack(Color.bronze))
    end
    return tooltip
end

function Style.ShowTooltip()
    for line = 1, tooltip:NumLines() do
        Style.Font(_G[tooltipName .. "TextLeft" .. line], line == 1 and "heading" or "tooltip")
    end
    tooltip:Show()
end

function Style.HideTooltip(owner)
    if tooltip and tooltip:GetOwner() == owner then tooltip:Hide() end
end
return Style
end

Project.Register("Forever", "NRF", function(addonName, ns)
    ns.Style = Project.CreateForeverStyle(addonName, "Buddy")
end)
