-- Calls every NRF.AuroraMenu function against mocked frames on all four base styles
-- (Retail/Forever menu and HUD) and all three gradient API generations.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local unpack = unpack or table.unpack

local function close(a, b)
    return math.abs(a - b) < 1e-6
end

local function sameColor(color, r, g, b, a)
    return close(color[1], r) and close(color[2], g) and close(color[3], b) and close(color[4] or 1, a or 1)
end

local function newEnv(gradientMode)
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.unpack = unpack
    env.GetLocale = function() return "deDE" end
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a, mixin = true } end
    env.C_Texture = { GetAtlasInfo = function() return gradientMode == "mixin" and {} or nil end }

    local textures = 0
    local Texture = {}
    Texture.__index = Texture
    local function texture(owner, drawLayer, subLevel)
        textures = textures + 1
        return setmetatable({ owner = owner, layer = drawLayer, sub = subLevel, shown = true }, Texture)
    end
    function Texture:SetTexture(file) self.file, self.atlas, self.color, self.gradient = file, nil, nil, nil end
    function Texture:SetAtlas(atlas) self.atlas, self.file, self.gradient = atlas, nil, nil end
    function Texture:SetColorTexture(...) self.color, self.file, self.atlas, self.gradient = { ... }, nil, nil, nil end
    function Texture:SetVertexColor(...) self.vertex, self.gradient = { ... }, nil end
    function Texture:SetPoint(...) self.points = (self.points or 0) + 1 end
    function Texture:ClearAllPoints() self.points = 0 end
    function Texture:SetAllPoints() self.points = 1 end
    function Texture:SetHeight(value) self.height = value end
    function Texture:SetSize(w, h) self.width, self.height = w, h end
    function Texture:SetWidth(value) self.width = value end
    function Texture:SetDrawLayer(drawLayer, subLevel) self.layer, self.sub = drawLayer, subLevel end
    function Texture:SetDesaturated(value) self.desaturated = value end
    function Texture:SetTexCoord() end
    function Texture:SetBlendMode(mode) self.blend = mode end
    function Texture:SetAlpha(value) self.alpha = value end
    function Texture:SetShown(value) self.shown = value end
    function Texture:Show() self.shown = true end
    function Texture:Hide() self.shown = false end
    function Texture:SetHorizTile() end
    function Texture:SetVertTile() end
    if gradientMode == "mixin" then
        function Texture:SetGradient(orientation, from, to)
            assert(type(from) == "table" and from.mixin and type(to) == "table" and to.mixin, "ColorMixin expected")
            self.gradient = { orientation, from, to }
        end
    elseif gradientMode == "alpha" then
        -- Older clients: numeric SetGradient without alpha, plus SetGradientAlpha.
        function Texture:SetGradient(orientation, r1, g1, b1, r2, g2, b2)
            assert(type(r1) == "number", "Usage: SetGradient(orientation, r, g, b, r, g, b)")
            self.gradient = { orientation, r1, g1, b1, r2, g2, b2 }
        end
        function Texture:SetGradientAlpha(orientation, ...)
            assert(select("#", ...) == 8)
            self.gradient = { orientation, ... }
        end
    end

    local Font = {}
    Font.__index = Font
    function Font:SetFont(path, size, flags) self.font = { path, size, flags }; return true end
    function Font:SetTextColor(...) self.textColor = { ... } end
    function Font:SetShadowColor(...) self.shadow = { ... } end
    function Font:SetShadowOffset() end
    function Font:SetPoint() end
    function Font:SetText(value) self.text = value end
    env.CreateFont = function(name)
        assert(not env[name], "duplicate font object " .. name)
        local font = setmetatable({ name = name }, Font)
        env[name] = font
        return font
    end
    env.GameFontNormal = setmetatable({}, Font)
    function env.GameFontNormal:GetFont() return "Fonts\\FRIZQT__.TTF" end

    local Frame = {}
    Frame.__index = Frame
    function Frame:CreateTexture(_, drawLayer, _, subLevel)
        local region = texture(self, drawLayer, subLevel)
        self.regions[#self.regions + 1] = region
        return region
    end
    function Frame:CreateFontString() return setmetatable({}, Font) end
    function Frame:SetBackdrop(value) self.backdrop = value end
    function Frame:SetBackdropColor(...) self.backdropColor = { ... } end
    function Frame:SetBackdropBorderColor(...) self.backdropBorder = { ... } end
    function Frame:HookScript(event, handler)
        self.hooks[event] = self.hooks[event] or {}
        table.insert(self.hooks[event], handler)
    end
    function Frame:Fire(event)
        for _, handler in ipairs(self.hooks[event] or {}) do handler(self) end
    end
    function Frame:SetSize(width, height) self.width, self.height = width, height end
    function Frame:GetParent() return self.parent end
    function Frame:CreateLine()
        return setmetatable({ SetThickness = function() end, SetStartPoint = function() end,
            SetEndPoint = function() end, SetColorTexture = function() end }, { __index = function() return function() end end })
    end
    function Frame:IsEnabled() return not self.disabled end
    function Frame:SetFont(...) return Font.SetFont(self, ...) end
    function Frame:SetTextColor(...) self.textColor = { ... } end
    for _, state in ipairs({ "Normal", "Pushed", "Disabled", "Highlight", "Checked", "DisabledChecked" }) do
        local key = "tex" .. state
        Frame["Get" .. state .. "Texture"] = function(self) return self[key] end
        Frame["Set" .. state .. "Texture"] = function(self, file, blend)
            self[key] = self[key] or texture(self, state == "Highlight" and "HIGHLIGHT" or "ARTWORK")
            self[key]:SetTexture(file)
            if blend then self[key].blend = blend end
        end
        Frame["Set" .. state .. "Atlas"] = function(self, atlas)
            self[key] = self[key] or texture(self, "ARTWORK")
            self[key]:SetAtlas(atlas)
        end
    end
    for _, state in ipairs({ "Normal", "Highlight", "Disabled" }) do
        Frame["Set" .. state .. "FontObject"] = function(self, font) self.fonts[state] = font end
    end
    function Frame:SetOwner(owner) self.owner = owner end
    function Frame:GetOwner() return self.owner end
    function Frame:ClearLines() end
    function Frame:NumLines() return 0 end
    function Frame:Show() end
    function Frame:Hide() end

    local function frame(kind, template)
        local result = setmetatable({ kind = kind, regions = {}, hooks = {}, fonts = {} }, Frame)
        if template == "UIPanelButtonTemplate" or template == "InputBoxTemplate" then
            for _, key in ipairs({ "Left", "Middle", "Right" }) do result[key] = texture(result, "BACKGROUND") end
        end
        if template == "UIPanelButtonTemplate" then
            result:SetNormalAtlas("128-RedButton-Up")
            result:SetPushedAtlas("128-RedButton-Pressed")
            result:SetDisabledAtlas("128-RedButton-Disable")
            result:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight", "ADD")
        elseif template == "UIPanelCloseButton" then
            result:SetNormalAtlas("RedButton-Exit")
            result:SetPushedAtlas("RedButton-exit-pressed")
            result:SetDisabledAtlas("RedButton-Exit-Disabled")
            result:SetHighlightAtlas("RedButton-Highlight")
        elseif template == "UICheckButtonTemplate" then
            result:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
            result:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
            result:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
            result:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
            result:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
            result.Text = setmetatable({}, Font)
        elseif template == "GameTooltipTemplate" then
            if gradientMode ~= "none" then
                result.NineSlice = {
                    SetCenterColor = function(self, ...) self.center = { ... } end,
                    SetBorderColor = function(self, ...) self.border = { ... } end,
                }
            end
        end
        return result
    end
    env.CreateFrame = function(kind, _, _, template) return frame(kind, template) end
    env.UIParent = frame("Frame")
    env.hooksecurefunc = function() end
    env.InCombatLockdown = function() return false end
    env.NewFrame = frame
    env.TextureCount = function() return textures end
    return env
end

local function load(env, file, ...)
    local chunk
    if setfenv then
        chunk = setfenv(assert(loadfile(file)), env)
    else
        chunk = assert(loadfile(file, "t", env))
    end
    return chunk(...)
end

local bases = {
    { "Retail", "NRF", "Retail/Modules/Menu/Style.lua" },
    { "Retail", "UI", "Retail/Modules/HUD/Style.lua" },
    { "Forever", "NRF", "Forever/Modules/Menu/Style.lua" },
    { "Forever", "UI", "Forever/Modules/HUD/Style.lua" },
}

local runs = 0
for _, gradientMode in ipairs({ "mixin", "alpha", "none" }) do
    local env = newEnv(gradientMode)
    local project = {}
    project.Register = function(flavor, component, loader)
        project.loaders = project.loaders or {}
        project.loaders[flavor .. component] = loader
    end
    load(env, "Shared/Aurora.lua", "NoRushFlow", project)
    for _, entry in ipairs(bases) do
        local flavor, component, file = unpack(entry)
        load(env, file, "NoRushFlow", project)
        local ns = {}
        project.loaders[flavor .. component]("NoRushFlow" .. flavor .. component, ns)
        local base = ns.Style
        local style = project.AuroraMenu(base)
        local label = ("%s %s (%s)"):format(flavor, component, gradientMode)
        assert(project.AuroraMenu(base) == style, label .. ": style is cached")

        -- No bronze or gold token may fall through to the base palette.
        for key, value in pairs(base.Color) do
            if key ~= "transparent" and key ~= "cooldown" and key ~= "strip" then
                assert(style.Color[key] ~= value, label .. ": Color." .. key .. " falls back to the base")
            end
        end
        assert(sameColor(style.Color.gold, 248/255, 217/255, 149/255, 1), label .. ": gold is amber")

        local window = env.CreateFrame("Frame", nil, env.UIParent, "BackdropTemplate")
        style.Window(window, 56)
        local count = #window.regions
        style.Window(window, 56)
        assert(#window.regions == count, label .. ": Window() does not stack textures")
        assert(window.auroraLine[1] and window.auroraLine[2], label .. ": aurora line")
        local line = window.auroraLine[1]
        if gradientMode == "none" then
            assert(line.vertex and not line.gradient, label .. ": flat fallback")
        else
            assert(line.gradient and line.file == WHITE, label .. ": gradient applied")
        end
        style.Inset(env.CreateFrame("Frame"))
        if style.Panel then style.Panel(env.CreateFrame("Frame")) end
        assert(style.Text(window, "title").textColor[2] == 217/255, label .. ": heading is amber")
        assert(style.Text(window, "body").textColor[1] == .95, label .. ": body is ink")
        style.Divider(window)

        for _, template in ipairs({ "UIPanelButtonTemplate", false }) do
            local button = env.CreateFrame("Button", nil, window, template or nil)
            style.Button(button)
            local rim, sheen, normal = button.auroraRim, button.auroraSheen, button:GetNormalTexture()
            local own = #button.regions
            style.Select(button, true)
            style.Button(button)
            style.Select(button, false)
            style.Select(button, true)
            assert(button.auroraRim == rim and button.auroraSheen == sheen, label .. ": rim created once")
            assert(button:GetNormalTexture() == normal, label .. ": normal texture reused")
            assert(#button.hooks.OnEnter == 1 and #button.hooks.OnLeave == 1, label .. ": hover hooked once")
            local baseGrowth = #button.regions - own - 2 -- select fill and marker
            assert(baseGrowth == 0 or (component == "UI" and flavor == "Retail" and baseGrowth == 4),
                label .. ": Button() adds no Aurora textures on repeat")
            for _, state in ipairs({ "Normal", "Pushed", "Disabled", "Highlight" }) do
                local region = button["Get" .. state .. "Texture"](button)
                assert(region and region.file == WHITE and not region.atlas, label .. ": " .. state .. " plate")
                if gradientMode ~= "none" then assert(region.gradient, label .. ": " .. state .. " gradient") end
            end
            if template then
                for _, key in ipairs({ "Left", "Middle", "Right" }) do
                    assert(button[key].alpha == 0, label .. ": template cap " .. key .. " hidden")
                end
            end
            assert(button.fonts.Highlight == button.fonts.Highlight and button.fonts.Normal, label .. ": fonts")
            assert(button.fonts.Highlight.textColor[2] == 217/255, label .. ": hover text is amber")
            assert(button.fonts.Disabled.textColor[1] == .45, label .. ": disabled text")
            button:Fire("OnEnter")
            assert(sameColor(rim[1].color, .46, .78, .67, 1), label .. ": hover brightens the rim")
            button:Fire("OnLeave")
            assert(sameColor(rim[1].color, 148/255, 237/255, 205/255, 1), label .. ": selected rim is mint")
            style.Select(button, false)
            assert(not button.auroraSelectFill.shown and not button.auroraSelectMarker.shown)
            assert(sameColor(rim[1].color, .25, .46, .40, .9), label .. ": idle rim")
            button.disabled = true
            button:Fire("OnEnter")
            assert(sameColor(rim[1].color, .25, .46, .40, .9), label .. ": disabled buttons do not light up")
        end

        local closeButton = style.Close(env.CreateFrame("Button", nil, window, "UIPanelCloseButton"))
        style.Close(closeButton)
        assert(closeButton.auroraCross and #closeButton.auroraCross == 2, label .. ": close draws its own cross")
        assert(closeButton.width == 24 and closeButton.height == 24, label .. ": close is 24 points")
        local closeRegions = #closeButton.regions
        style.Close(closeButton)
        assert(#closeButton.regions == closeRegions and #closeButton.hooks.OnEnter == 1, label .. ": Close() is idempotent")

        for _, kind in ipairs({"up", "down", "remove"}) do
            local glyph = env.CreateFrame("Button", nil, window)
            assert(style.Glyph(glyph, kind) == glyph, label .. ": glyph " .. kind)
            assert(#glyph.auroraGlyph == 2 and glyph.auroraRim, label .. ": glyph draws two lines on the icon plate")
            local regions = #glyph.regions
            style.Glyph(glyph, kind)
            assert(#glyph.regions == regions, label .. ": Glyph() is idempotent")
        end
        assert(style.Glyph(env.CreateFrame("Button", nil, window), "nonsense") == nil, label .. ": unknown glyph")

        local icon = env.CreateFrame("Button", nil, window)
        style.Icon(icon); style.Icon(icon)
        assert(#icon.regions == 5 and #icon.hooks.OnEnter == 1, label .. ": Icon() is idempotent")
        style.Select(icon, true)

        local check = env.CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
        style.Check(check); style.Check(check)
        assert(check.auroraBox, label .. ": check box draws its own plate")
        local checkRegions = #check.regions
        style.Check(check)
        assert(#check.regions == checkRegions, label .. ": Check() is idempotent")
        assert(sameColor(check:GetCheckedTexture().vertex, 148/255, 237/255, 205/255, 1), label .. ": mint tick")
        assert(check.Text.textColor[1] == .95, label .. ": check label is ink")

        if style.EditBox then
            local box = style.EditBox(env.CreateFrame("EditBox", nil, window, "InputBoxTemplate"))
            assert(box.Left.desaturated and box.textColor[1] == .95, label .. ": edit box")
        end
        if style.Tooltip then
            local tooltip = style.Tooltip(window, "ANCHOR_RIGHT")
            if tooltip.NineSlice then
                assert(close(tooltip.NineSlice.center[1], 16/255), label .. ": petrol tooltip")
                assert(close(tooltip.NineSlice.border[1], .25), label .. ": tooltip rim")
            else
                assert(close(tooltip.backdropColor[1], 16/255), label .. ": backdrop tooltip fallback")
            end
        end
        runs = runs + 1
    end
end
assert(runs == 12)
print("NoRushFlow Aurora: 4 base styles x 3 gradient APIs pass.")
