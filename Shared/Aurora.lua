local _, NRF = ...

-- NoRushFlow Aurora "Nordlicht am Lagerfeuer": cool petrol night, mint aurora, amber campfire.
-- Only menus use this layer. HUDs, unit frames and Edit Mode layouts keep their client styles.
local WHITE = "Interface\\Buttons\\WHITE8X8"

local Palette = {
    night = {.030, .075, .080, .97},
    petrol = {16/255, 39/255, 41/255, .98},
    surface = {.075, .185, .180, 1},
    raised = {.115, .270, .255, 1},
    sunken = {.045, .120, .118, 1},
    inset = {.035, .090, .095, .96},
    insetTop = {.022, .062, .066, .97},
    rim = {.25, .46, .40, .9},
    rimSoft = {.25, .46, .40, .45},
    rimBright = {.46, .78, .67, 1},
    shadow = {0, 0, 0, .55},
    mint = {148/255, 237/255, 205/255, 1},
    amber = {248/255, 217/255, 149/255, 1},
    ember = {.93, .58, .34, 1},
    ink = {.95, .96, .92, 1},
    muted = {.68, .79, .76, 1},
    disabled = {.45, .55, .53, 1},
    glyph = {.74, .88, .83, 1},
    frost = {.62, .82, .76, 1},
    success = {.58, .90, .68, 1},
    danger = {1, .55, .42, 1},
    info = {.56, .83, .94, 1},
}
local P = Palette

-- Variants rewrite the shared colour tables in place, so styles created later (and the
-- Color table of an existing style) pick them up. Call before the first window is built.
local Variants = {aurora = {}, dark = {
    night = {.012, .020, .024, .98},
    petrol = {.030, .045, .050, .985},
    surface = {.060, .090, .095, 1},
    raised = {.095, .140, .145, 1},
    sunken = {.022, .034, .038, 1},
    inset = {.016, .026, .030, .97},
    insetTop = {.008, .016, .020, .98},
    rim = {.20, .34, .31, .9},
    rimSoft = {.20, .34, .31, .45},
}, gold = {
    -- "Gold": flat neutral charcoal like the Blizzard UI, one accent in the swing-timer yellow.
    night = {.040, .040, .046, .97},
    petrol = {.052, .052, .058, .98},
    surface = {.100, .100, .108, 1},
    raised = {.150, .145, .140, 1},
    sunken = {.028, .028, .034, 1},
    inset = {.030, .030, .036, .96},
    insetTop = {.020, .020, .026, .97},
    rim = {.27, .25, .21, .9},
    rimSoft = {.27, .25, .21, .45},
    rimBright = {1, .70, 0, 1},
    mint = {1, .70, 0, 1},
    amber = {1, .70, 0, 1},
    ember = {1, .70, 0, 1},
    ink = {.95, .93, .87, 1},
    muted = {.72, .70, .64, 1},
    glyph = {.85, .82, .74, 1},
    frost = {.80, .76, .66, 1},
    info = {.86, .78, .55, 1},
}}
for key, value in pairs(P) do Variants.aurora[key] = {value[1], value[2], value[3], value[4]} end

-- Copy of one variant's colours, for previews. Independent of the variant that is active.
function NRF.AuroraColors(name)
    name = Variants[name] and name or "aurora"
    local colors = {}
    for key, value in pairs(Variants.aurora) do
        local source = Variants[name][key] or value
        colors[key] = {source[1], source[2], source[3], source[4]}
    end
    return colors
end

function NRF.SetAuroraVariant(name)
    name = Variants[name] and name or "aurora"
    for key, value in pairs(Variants.aurora) do
        local source = Variants[name][key] or value
        local target = P[key]
        target[1], target[2], target[3], target[4] = source[1], source[2], source[3], source[4]
    end
    NRF.auroraVariant = name
    return name
end

local function alpha(color, value)
    return {color[1], color[2], color[3], value}
end

local function rgba(color)
    return color[1], color[2], color[3], color[4] or 1
end

local function isRegion(value)
    return value and type(value) ~= "function" and type(value) ~= "boolean"
end

-- Gradient across API generations: ColorMixin (Retail, current Classic), numeric alpha form, flat fallback.
local function gradient(texture, orientation, from, to)
    texture:SetTexture(WHITE)
    if texture.SetGradient and CreateColor and pcall(texture.SetGradient, texture, orientation,
        CreateColor(rgba(from)), CreateColor(rgba(to))) then
        return texture
    end
    if texture.SetGradientAlpha and pcall(texture.SetGradientAlpha, texture, orientation,
        from[1], from[2], from[3], from[4] or 1, to[1], to[2], to[3], to[4] or 1) then
        return texture
    end
    texture:SetVertexColor((from[1] + to[1]) / 2, (from[2] + to[2]) / 2, (from[3] + to[3]) / 2,
        ((from[4] or 1) + (to[4] or 1)) / 2)
    return texture
end

local function layer(frame, drawLayer, subLevel)
    return frame:CreateTexture(nil, drawLayer or "BACKGROUND", nil, subLevel)
end

local function flat(frame, drawLayer, subLevel, color)
    local texture = layer(frame, drawLayer, subLevel)
    texture:SetColorTexture(rgba(color))
    return texture
end

-- A one-pixel ring drawn just outside the frame lifts panels off the game world.
local function outerShadow(frame)
    local edges = {}
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local edge = flat(frame, "BACKGROUND", -8, P.shadow)
        if side == "TOP" or side == "BOTTOM" then
            local y = side == "TOP" and 1 or -1
            edge:SetPoint(side .. "LEFT", frame, side .. "LEFT", -1, y)
            edge:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 1, y)
            edge:SetHeight(1)
        else
            local x = side == "LEFT" and -1 or 1
            edge:SetPoint("TOP" .. side, frame, "TOP" .. side, x, 0)
            edge:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, x, 0)
            edge:SetWidth(1)
        end
        edges[#edges + 1] = edge
    end
    return edges
end

local function recolor(edges, color)
    if not edges then return end
    for _, edge in ipairs(edges) do edge:SetColorTexture(rgba(color)) end
end

local function tint(texture, color)
    if not isRegion(texture) then return end
    if texture.SetDesaturated then texture:SetDesaturated(true) end
    texture:SetVertexColor(rgba(color))
end

local function hideCaps(owner)
    -- Template caps (Left/Middle/Right) carry the red or bronze bevel. Hide them instead of tinting.
    for _, key in ipairs({"Left", "Middle", "Right"}) do
        local piece = owner[key]
        if isRegion(piece) and piece.SetAlpha then piece:SetAlpha(0) end
    end
end

local function rimColor(button)
    return button.auroraSelected and P.mint or P.rim
end

local function hover(button)
    if button.IsEnabled and not button:IsEnabled() then return end
    recolor(button.auroraRim, P.rimBright)
end

local function leave(button)
    recolor(button.auroraRim, rimColor(button))
end

local function hookHover(button)
    if button.auroraHover or not button.HookScript then return end
    button.auroraHover = true
    button:HookScript("OnEnter", hover)
    button:HookScript("OnLeave", leave)
end

local cache = {}
local fontSerial = 0

function NRF.AuroraMenu(base)
    if cache[base] then return cache[base] end
    local style = setmetatable({}, { __index = base })
    style.Palette = Palette
    style.Gradient = gradient
    style.Color = setmetatable({
        background = P.petrol, header = P.surface, gold = P.amber, text = P.ink, muted = P.muted,
        border = P.rim, bronze = P.rim, selected = P.mint, button = P.surface, inset = P.inset,
        pushed = P.sunken, disabled = P.disabled, highlight = alpha(P.mint, .14), success = P.success,
        danger = P.danger, info = P.info, mint = P.mint, amber = P.amber, ember = P.ember,
    }, { __index = base.Color })

    function style.Text(parent, role, color, flags)
        local heading = role == "title" or role == "heading"
        local text = base.Text(parent, role, color or (heading and P.amber or P.ink), flags)
        -- A deep petrol shadow reads softer on Aurora surfaces than pure black.
        if text and text.SetShadowColor then text:SetShadowColor(0, .03, .04, .85) end
        return text
    end

    function style.Divider(frame, color)
        return base.Divider(frame, color or P.rimSoft)
    end

    -- Aurora strip: mint on the left fading through amber into ember, the project's signature.
    function style.AuroraLine(frame, height)
        local left = layer(frame, "ARTWORK", 3)
        local right = layer(frame, "ARTWORK", 3)
        left:SetHeight(height or 2); right:SetHeight(height or 2)
        left:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        left:SetPoint("TOPRIGHT", frame, "TOP", 0, -1)
        right:SetPoint("TOPLEFT", frame, "TOP", 0, -1)
        right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
        gradient(left, "HORIZONTAL", P.mint, P.amber)
        gradient(right, "HORIZONTAL", P.amber, alpha(P.ember, .55))
        return left, right
    end

    function style.Window(frame, height)
        if frame.auroraWindow then return frame end
        frame.auroraWindow = true
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        height = height or 38
        frame.auroraHeader = height
        frame.auroraShadow = outerShadow(frame)
        gradient(layer(frame, "BACKGROUND", -7), "VERTICAL", P.night, P.petrol):SetAllPoints(frame)

        local header = layer(frame, "BACKGROUND", -5)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
        header:SetHeight(height - 1)
        gradient(header, "VERTICAL", alpha(P.surface, .55), P.surface)

        -- Northern-light glow behind the title, strongest at the top left.
        local glow = layer(frame, "BACKGROUND", -4)
        glow:SetPoint("TOPLEFT", header, "TOPLEFT")
        glow:SetPoint("BOTTOMRIGHT", header, "BOTTOM", 60, 0)
        gradient(glow, "HORIZONTAL", alpha(P.mint, .10), alpha(P.mint, 0))

        frame.auroraBorder = base.Border(frame, P.rim)
        frame.auroraLine = {style.AuroraLine(frame, NRF.auroraVariant == "gold" and 3 or 2)}

        local divider = style.Divider(frame, P.rimSoft)
        divider:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -height)
        divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -height)
        local accent = layer(frame, "BORDER", 2)
        accent:SetHeight(2)
        accent:SetPoint("TOPLEFT", frame, "TOPLEFT", base.Spacing.inset, -height + 1)
        accent:SetWidth(72)
        gradient(accent, "HORIZONTAL", P.mint, alpha(P.mint, 0))
        return frame
    end

    function style.Inset(frame)
        if frame.auroraInset then return frame end
        frame.auroraInset = true
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        gradient(layer(frame, "BACKGROUND", -6), "VERTICAL", P.inset, P.insetTop):SetAllPoints(frame)
        frame.auroraBorder = base.Border(frame, P.rimSoft)
        return frame
    end

    if base.Panel then
        function style.Panel(frame)
            base.Panel(frame)
            frame:SetBackdropColor(rgba(P.inset))
            frame:SetBackdropBorderColor(rgba(P.rimSoft))
            return frame
        end
    end

    local fonts
    local function buttonFonts()
        if fonts or not CreateFont then return fonts end
        fonts = {}
        fontSerial = fontSerial + 1
        for state, color in pairs({Normal = P.ink, Highlight = P.amber, Disabled = P.disabled}) do
            local font = CreateFont("NoRushFlowAuroraButton" .. state .. fontSerial)
            base.Font(font, "button", "", color)
            if font.SetShadowColor then
                font:SetShadowColor(0, .03, .04, .9)
                font:SetShadowOffset(1, -1)
            end
            fonts[state] = font
        end
        return fonts
    end

    local function fillState(button, texture, from, to)
        if not isRegion(texture) then return end
        texture:ClearAllPoints()
        texture:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
        texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        texture:SetDrawLayer("BACKGROUND", 1)
        if texture.SetTexCoord then texture:SetTexCoord(0, 1, 0, 1) end
        if texture.SetDesaturated then texture:SetDesaturated(false) end
        texture:SetVertexColor(1, 1, 1, 1)
        gradient(texture, "VERTICAL", from, to)
    end

    -- Safe to call repeatedly: the base style re-tints its textures on every call, so the state
    -- fills are re-applied each time, while rim, sheen and hover hooks are only created once.
    function style.Button(button)
        base.Button(button)
        local states = buttonFonts()
        if states and button.SetNormalFontObject then
            button:SetNormalFontObject(states.Normal)
            button:SetHighlightFontObject(states.Highlight)
            button:SetDisabledFontObject(states.Disabled)
        end
        hideCaps(button)
        if button.SetNormalTexture and not button:GetNormalTexture() then button:SetNormalTexture(WHITE) end
        if button.SetPushedTexture and not button:GetPushedTexture() then button:SetPushedTexture(WHITE) end
        if button.SetDisabledTexture and not button:GetDisabledTexture() then button:SetDisabledTexture(WHITE) end
        fillState(button, button:GetNormalTexture(), P.surface, P.raised)
        fillState(button, button:GetPushedTexture(), P.raised, P.sunken)
        fillState(button, button:GetDisabledTexture(), alpha(P.inset, .9), alpha(P.inset, .9))
        local highlight = button:GetHighlightTexture()
        if not highlight and button.SetHighlightTexture then
            button:SetHighlightTexture(WHITE, "ADD")
            highlight = button:GetHighlightTexture()
        end
        if isRegion(highlight) then
            highlight:ClearAllPoints()
            highlight:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            highlight:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
            if highlight.SetTexCoord then highlight:SetTexCoord(0, 1, 0, 1) end
            if highlight.SetDesaturated then highlight:SetDesaturated(false) end
            highlight:SetVertexColor(1, 1, 1, 1)
            gradient(highlight, "VERTICAL", alpha(P.mint, .02), alpha(P.mint, .16))
            if highlight.SetBlendMode then highlight:SetBlendMode("ADD") end
        end
        if not button.auroraRim then
            -- Fine top light on the plate, as if lit by the aurora above.
            local sheen = flat(button, "ARTWORK", 1, alpha(P.mint, .10))
            sheen:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            sheen:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
            sheen:SetHeight(1)
            button.auroraSheen = sheen
            button.auroraRim = base.Border(button, P.rim, "OVERLAY", 1)
        end
        if NRF.auroraVariant == "gold" and not button.auroraFoot then
            -- Gold variant: slim plate with a thin gold lower edge, like the swing-timer line.
            local foot = flat(button, "OVERLAY", 2, P.amber)
            foot:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
            foot:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
            foot:SetHeight(2)
            button.auroraFoot = foot
            if button.auroraSheen then button.auroraSheen:Hide() end
        end
        hookHover(button)
        leave(button)
        return button
    end

    -- One close button for every menu window: an Aurora plate with its own cross, centred in
    -- the header. Independent of the base styles, and callers do not size or place it.
    local function closeState(button, hovered)
        recolor(button.auroraRim, hovered and P.amber or P.rim)
        for _, line in ipairs(button.auroraCross) do
            line:SetColorTexture(rgba(hovered and P.amber or P.glyph))
        end
    end

    function style.Close(button)
        for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture",
            "GetHighlightTexture"}) do
            local texture = button[method] and button[method](button)
            if isRegion(texture) then texture:SetAlpha(0) end
        end
        if not button.auroraCross then
            local plate = layer(button, "BACKGROUND", 1)
            plate:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            plate:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
            gradient(plate, "VERTICAL", P.surface, P.raised)
            button.auroraRim = base.Border(button, P.rim, "OVERLAY", 1)
            local cross = {}
            for index, corners in ipairs({{"TOPLEFT", "BOTTOMRIGHT", -1}, {"BOTTOMLEFT", "TOPRIGHT", 1}}) do
                local line = button:CreateLine(nil, "OVERLAY", nil, 2)
                line:SetThickness(1.6)
                line:SetStartPoint(corners[1], button, 8, 8 * corners[3])
                line:SetEndPoint(corners[2], button, -8, -8 * corners[3])
                cross[index] = line
            end
            button.auroraCross = cross
            if button.HookScript then
                button:HookScript("OnEnter", function(self) closeState(self, true) end)
                button:HookScript("OnLeave", function(self) closeState(self, false) end)
                button:HookScript("OnHide", function(self) closeState(self, false) end)
            end
        end
        closeState(button, false)
        button:SetSize(24, 24)
        local window = button.GetParent and button:GetParent()
        if window and window.auroraHeader then
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", window, "TOPRIGHT", -12, -math.floor((window.auroraHeader - 24) / 2))
        end
        return button
    end

    function style.Select(button, selected)
        selected = selected and true or false
        if selected and not button.auroraSelectFill then
            local fill = layer(button, "BACKGROUND", 2)
            fill:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
            fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
            gradient(fill, "VERTICAL", alpha(P.mint, .16), alpha(P.mint, .04))
            local marker = layer(button, "OVERLAY", 2)
            marker:SetHeight(2)
            marker:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
            marker:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
            gradient(marker, "HORIZONTAL", P.mint, P.amber)
            -- Own fields: the base Button() resets styleSelection to false on every call.
            button.auroraSelectFill, button.auroraSelectMarker = fill, marker
        end
        if button.auroraSelectFill then
            button.auroraSelectFill:SetShown(selected)
            button.auroraSelectMarker:SetShown(selected)
        end
        button.auroraSelected = selected
        recolor(button.auroraRim, rimColor(button))
    end

    function style.Icon(button)
        button.styleSelection = false
        if not button.auroraRim then
            local background = layer(button, "BACKGROUND", -5)
            background:SetAllPoints(button)
            gradient(background, "VERTICAL", P.sunken, P.surface)
            button.auroraIconBackground = background
            button.auroraRim = base.Border(button, P.rim, "OVERLAY", 2)
        end
        if not button:GetHighlightTexture() then
            button:SetHighlightTexture(WHITE, "ADD")
            local highlight = button:GetHighlightTexture()
            if highlight then highlight:SetVertexColor(rgba(alpha(P.mint, .16))) end
        end
        hookHover(button)
        return button
    end

    -- Move and remove buttons: the icon plate with a drawn chevron or cross in the theme colours.
    -- Drawn lines instead of Blizzard textures, which turn into grey smudges once tinted.
    local glyphs = {
        up = {{-5, -3, 0, 3}, {0, 3, 5, -3}},
        down = {{-5, 3, 0, -3}, {0, -3, 5, 3}},
        remove = {{-5, 5, 5, -5}, {-5, -5, 5, 5}},
    }

    local function glyphState(button)
        local enabled = not button.IsEnabled or button:IsEnabled()
        local color = not enabled and P.disabled or button.auroraGlyphHover and P.amber or P.glyph
        local r, g, b = rgba(color)
        for _, line in ipairs(button.auroraGlyph) do line:SetColorTexture(r, g, b, enabled and 1 or .45) end
    end

    function style.Glyph(button, kind)
        if not glyphs[kind] or not button.CreateLine then return end
        style.Icon(button)
        if not button.auroraGlyph then
            button.auroraGlyph = {}
            for index, points in ipairs(glyphs[kind]) do
                local line = button:CreateLine(nil, "OVERLAY", nil, 3)
                line:SetThickness(1.6)
                line:SetStartPoint("CENTER", button, points[1], points[2])
                line:SetEndPoint("CENTER", button, points[3], points[4])
                button.auroraGlyph[index] = line
            end
            button:HookScript("OnEnter", function(self) self.auroraGlyphHover = true; glyphState(self) end)
            button:HookScript("OnLeave", function(self) self.auroraGlyphHover = nil; glyphState(self) end)
            button:HookScript("OnEnable", glyphState)
            button:HookScript("OnDisable", glyphState)
        end
        glyphState(button)
        return button
    end

    -- Independent of the base as well: the HUD base would turn the check box into a button plate.
    -- Check boxes share the plate, rim and hover of the close button. The client still shows and
    -- hides the checked textures, so the state needs no hooks.
    function style.Check(button)
        local label = button.Text or button.text
        if isRegion(label) then base.Font(label, "body", nil, P.ink) end
        for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture"}) do
            local texture = button[method] and button[method](button)
            if isRegion(texture) then texture:SetAlpha(0) end
        end
        if not button.auroraBox then
            local box = layer(button, "BACKGROUND", 1)
            box:SetSize(18, 18)
            box:SetPoint("CENTER", button, "CENTER", 0, 0)
            gradient(box, "VERTICAL", P.sunken, P.surface)
            button.auroraBox = box
            local rim = {}
            for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
                local edge = flat(button, "BORDER", 1, P.rim)
                local horizontal = side == "TOP" or side == "BOTTOM"
                edge:SetPoint(horizontal and side .. "LEFT" or "TOP" .. side, box,
                    horizontal and side .. "LEFT" or "TOP" .. side)
                edge:SetPoint(horizontal and side .. "RIGHT" or "BOTTOM" .. side, box,
                    horizontal and side .. "RIGHT" or "BOTTOM" .. side)
                if horizontal then edge:SetHeight(1) else edge:SetWidth(1) end
                rim[#rim + 1] = edge
            end
            button.auroraRim = rim
            hookHover(button)
        end
        for method, color in pairs({GetCheckedTexture = P.mint, GetDisabledCheckedTexture = P.disabled}) do
            local texture = button[method] and button[method](button)
            if isRegion(texture) then
                tint(texture, color)
                texture:ClearAllPoints()
                texture:SetPoint("CENTER", button, "CENTER", 1, 1)
                texture:SetSize(22, 22)
            end
        end
        leave(button)
        return button
    end

    if base.EditBox then
        function style.EditBox(box)
            base.EditBox(box)
            for _, key in ipairs({"Left", "Middle", "Right"}) do
                tint(box[key], {.55, .78, .71, 1})
            end
            if box.SetTextColor then box:SetTextColor(rgba(P.ink)) end
            return box
        end
    end

    if base.Tooltip then
        function style.Tooltip(owner, anchor)
            local tooltip = base.Tooltip(owner, anchor)
            if not tooltip then return tooltip end
            local slice = tooltip.NineSlice
            if isRegion(slice) and slice.SetCenterColor then
                slice:SetCenterColor(rgba(P.petrol))
                if slice.SetBorderColor then slice:SetBorderColor(rgba(P.rim)) end
            elseif tooltip.SetBackdropColor then
                tooltip:SetBackdropColor(rgba(P.petrol))
                if tooltip.SetBackdropBorderColor then tooltip:SetBackdropBorderColor(rgba(P.rim)) end
            end
            return tooltip
        end
    end

    cache[base] = style
    return style
end

-- Classic Blizzard look for menu windows: native frame, buttons, check boxes and fonts in gold
-- and white. Wraps any Forever base style and keeps its spacing and helpers. Used by Forever only.
local native = {}
function NRF.NativeMenu(base)
    if base.forever then return base end -- NoRushFlow Forever supplies its own full menu style.
    if native[base] then return native[base] end
    local gold, white, grey = {1, .82, 0, 1}, {1, 1, 1, 1}, {.5, .5, .5, 1}
    local fonts = {title = "GameFontNormalLarge", heading = "GameFontNormal", body = "GameFontHighlight",
        small = "GameFontHighlightSmall"}
    local blizzard = setmetatable({}, {__index = base})
    blizzard.Color = setmetatable({
        gold = gold, amber = gold, text = white, muted = {.78, .72, .6, 1}, disabled = grey,
        mint = {.4, .82, 1, 1}, highlight = {1, .82, 0, .22},
    }, {__index = base.Color})
    function blizzard.Text(parent, role, color)
        local fs = parent:CreateFontString(nil, "OVERLAY", fonts[role] or fonts.body)
        local heading = role == "title" or role == "heading"
        local tint = color or (heading and gold or white)
        fs:SetTextColor(tint[1], tint[2], tint[3], tint[4] or 1)
        return fs
    end
    function blizzard.Button(button)
        if button.SetNormalFontObject then
            button:SetNormalFontObject(GameFontNormal)
            button:SetHighlightFontObject(GameFontHighlight)
            button:SetDisabledFontObject(GameFontDisable)
        end
        return button
    end
    function blizzard.Select(button, selected)
        if selected then button:LockHighlight() else button:UnlockHighlight() end
    end
    function blizzard.Close(button) return button end
    function blizzard.EditBox(box) return box end
    function blizzard.Check(button)
        local label = button.Text or button.text
        if label and type(label) ~= "function" and label.SetFontObject then label:SetFontObject(GameFontHighlightSmall) end
        return button
    end
    -- Window and inset use Blizzard's own bevelled frame pieces where the client has them.
    function blizzard.Window(frame, headerHeight)
        base.Window(frame, headerHeight)
        return frame
    end
    function blizzard.Inset(frame)
        local layout = NineSliceUtil and NineSliceUtil.GetLayout and NineSliceUtil.GetLayout("InsetFrameTemplate")
        if not layout then return base.Inset(frame) end
        local shade = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
        shade:SetPoint("TOPLEFT", 3, -3)
        shade:SetPoint("BOTTOMRIGHT", -3, 3)
        shade:SetColorTexture(.04, .035, .03, .94)
        NineSliceUtil.ApplyLayout(frame, layout)
        return frame
    end
    native[base] = blizzard
    return blizzard
end
