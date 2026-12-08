local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
-- Aurora Kompakt shape language: plates with cut corners ("Schnitt-Ecken"), octagon icons and drawn
-- glyphs. One building block instead of single cases: windows, tabs, buttons, edit lines and item
-- slots all use the same pieces. Everything is drawn with own textures (Media/Cut-Corner.tga,
-- Octagon-Mask.tga, Octagon-Ring.tga, made by tools/make-shapes.py) and lines, never with
-- Blizzard artwork. Only drawing: no frame is moved, no click or secure behaviour is changed.
local Shape = {}
NRF.KompaktShape = Shape

local unpack = unpack or table.unpack
local MEDIA = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
Shape.CORNER = MEDIA .. "Cut-Corner.tga"
Shape.MASK = MEDIA .. "Octagon-Mask.tga"
Shape.RING = MEDIA .. "Octagon-Ring.tga"
Shape.KEYS = {"tl", "tr", "bl", "br"}

-- "tl,br" | {tl = true} | "all" | nil -> {tl=, tr=, bl=, br=} (booleans). Unknown words are ignored.
function Shape.Corners(spec)
    local result = {tl = false, tr = false, bl = false, br = false}
    if type(spec) == "string" then
        if spec == "all" then spec = {tl = true, tr = true, bl = true, br = true}
        else
            local list = {}
            for word in spec:gmatch("%a+") do list[word:lower()] = true end
            spec = list
        end
    end
    if type(spec) == "table" then
        for _, key in ipairs(Shape.KEYS) do result[key] = spec[key] == true end
    end
    return result
end

-- Where the straight border pieces start and end (distance from the plate corner) and which corners
-- get a diagonal. Pure data, tested without a game.
function Shape.Segments(corners, cut)
    local function inset(key) return corners[key] and cut or 0 end
    return {
        top = {inset("tl"), inset("tr")},
        bottom = {inset("bl"), inset("br")},
        left = {inset("tl"), inset("bl")},
        right = {inset("tr"), inset("br")},
        diagonals = (function()
            local list = {}
            for _, key in ipairs(Shape.KEYS) do if corners[key] then list[#list + 1] = key end end
            return list
        end)(),
    }
end

-- Texture coordinates of the corner tile (a tile drawn for the top left corner) for each corner.
Shape.TILE = {tl = {0, 1, 0, 1}, tr = {1, 0, 0, 1}, bl = {0, 1, 1, 0}, br = {1, 0, 1, 0}}
local DIAGONAL = {
    tl = {"TOPLEFT", 0, -1, "TOPLEFT", 1, 0},
    tr = {"TOPRIGHT", -1, 0, "TOPRIGHT", 0, -1},
    bl = {"BOTTOMLEFT", 0, 1, "BOTTOMLEFT", 1, 0},
    br = {"BOTTOMRIGHT", -1, 0, "BOTTOMRIGHT", 0, 1},
}
local CORNER_POINT = {tl = {"TOPLEFT", 1, -1}, tr = {"TOPRIGHT", -1, -1}, bl = {"BOTTOMLEFT", 1, 1}, br = {"BOTTOMRIGHT", -1, 1}}

local function paint(region, color)
    if color then region:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
end

-- A plate with cut corners made of nine pieces (centre, four strips, four corner tiles) plus a one pixel
-- border (four strips and one drawn line per cut corner). Options:
--   cut      size of the cut and of the corner tiles (default 8)
--   corners  which corners are cut ("tl,br", "all", table)
--   fill     colour of the surface, border  colour of the rim (nil = no border)
--   edge     border thickness (default 1)
--   direct   draw on the frame itself (otherwise on a child frame just below it, anchored to the frame
--            widened by `outset` = {left, top, right, bottom}) -- a child frame keeps the plate behind
--            the text and icons of foreign frames
--   follow   {frame = other frame, outset = px left/right, drop = px below its bottom edge, height = px}: the plate
--            takes its left and right edges from another frame (the input line follows the chat window, so both
--            plates always have the same width and x position, whatever size the player gives the window)
--   height   a band along the top of the frame instead of the whole frame (e.g. a window header)
--   layer, sub  draw layer of the surface (default BACKGROUND, -8); borderSub for the border (default sub + 1)
-- Returns the plate: :SetFill(c) :SetBorder(c) :SetShown(b), .holder, .regions
-- A plate is all or nothing: when the build fails half way, everything created so far is hidden and the
-- error is raised again, so nothing half drawn stays behind (the caller decides whether to try again).
local function buildPlate(frame, opts, plate)
    local cut = math.max(2, opts.cut or 8)
    local corners = Shape.Corners(opts.corners)
    local holder, canvas = frame, frame
    if opts.height then
        -- An anchor box only; the pieces are drawn on the frame itself when `direct`.
        holder = CreateFrame("Frame", nil, frame)
        holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        holder:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        plate.own = holder
        holder:SetHeight(opts.height)
        if holder.EnableMouse then holder:EnableMouse(false) end
        if not opts.direct then canvas = holder end
    elseif not opts.direct then
        holder = CreateFrame("Frame", nil, frame)
        plate.own = holder
        local o = opts.outset or {0, 0, 0, 0}
        local f = opts.follow
        if type(f) == "table" and f.frame then
            local side, drop, tall = f.outset or 0, f.drop or 0, f.height or 24
            holder:SetPoint("TOPLEFT", f.frame, "BOTTOMLEFT", -side, -drop)
            holder:SetPoint("BOTTOMRIGHT", f.frame, "BOTTOMRIGHT", side, -drop - tall)
        else
            holder:SetPoint("TOPLEFT", frame, "TOPLEFT", -o[1], o[2])
            holder:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o[3], -o[4])
        end
        if holder.EnableMouse then holder:EnableMouse(false) end
        local level = frame.GetFrameLevel and frame:GetFrameLevel()
        if type(level) == "number" and holder.SetFrameLevel then holder:SetFrameLevel(math.max(0, level - 1)) end
        canvas = holder
    end
    -- The game accepts sublevels from -8 to 7 only; anything else raises an error inside CreateTexture.
    local function sublevel(value) return math.max(-8, math.min(7, value)) end
    local layer, sub = opts.layer or "BACKGROUND", sublevel(opts.sub or -8)
    local borderSub = sublevel(opts.borderSub or sub + 1)
    plate.holder, plate.cut, plate.corners = holder, cut, corners
    local function region()
        local texture = canvas:CreateTexture(nil, layer, nil, sub)
        plate.regions[#plate.regions + 1] = texture
        return texture
    end
    -- A rectangle between two corner points: the region's TOPLEFT sits at `a` of the holder, its BOTTOMRIGHT at
    -- `b` ({holder point, x, y} each). Two anchors on the same side of a region contradict each other (the
    -- game then picks a size of its own: thick, mitred frames), so every piece is a TOPLEFT/BOTTOMRIGHT pair.
    local function strip(list, a, b)
        local texture = region()
        texture:SetTexture(WHITE)
        texture:SetPoint("TOPLEFT", holder, a[1], a[2], a[3])
        texture:SetPoint("BOTTOMRIGHT", holder, b[1], b[2], b[3])
        list[#list + 1] = texture
        return texture
    end
    -- Surface: centre, four strips between the corner tiles.
    strip(plate.fill, {"TOPLEFT", cut, -cut}, {"BOTTOMRIGHT", -cut, cut})
    strip(plate.fill, {"TOPLEFT", cut, 0}, {"TOPRIGHT", -cut, -cut})
    strip(plate.fill, {"BOTTOMLEFT", cut, cut}, {"BOTTOMRIGHT", -cut, 0})
    strip(plate.fill, {"TOPLEFT", 0, -cut}, {"BOTTOMLEFT", cut, cut})
    strip(plate.fill, {"TOPRIGHT", -cut, -cut}, {"BOTTOMRIGHT", 0, cut})
    for _, key in ipairs(Shape.KEYS) do
        local texture = region()
        local anchor = CORNER_POINT[key]
        texture:SetSize(cut, cut)
        texture:SetPoint(anchor[1], holder, anchor[1], 0, 0)
        if corners[key] then
            texture:SetTexture(Shape.CORNER)
            texture:SetTexCoord(unpack(Shape.TILE[key]))
        else
            texture:SetTexture(WHITE)
        end
        plate.fill[#plate.fill + 1] = texture
    end
    -- Border.
    if opts.border then
        local edge, seg = opts.edge or 1, Shape.Segments(corners, cut)
        strip(plate.edges, {"TOPLEFT", seg.top[1], 0}, {"TOPRIGHT", -seg.top[2], -edge})
        strip(plate.edges, {"BOTTOMLEFT", seg.bottom[1], edge}, {"BOTTOMRIGHT", -seg.bottom[2], 0})
        strip(plate.edges, {"TOPLEFT", 0, -seg.left[1]}, {"BOTTOMLEFT", edge, seg.left[2]})
        strip(plate.edges, {"TOPRIGHT", -edge, -seg.right[1]}, {"BOTTOMRIGHT", 0, seg.right[2]})
        for _, key in ipairs(seg.diagonals) do
            local line = canvas.CreateLine and canvas:CreateLine(nil, layer, nil, borderSub)
            if line then
                local d = DIAGONAL[key]
                line:SetThickness(edge)
                line:SetStartPoint(d[1], holder, d[2] * cut, d[3] * cut)
                line:SetEndPoint(d[4], holder, d[5] * cut, d[6] * cut)
                plate.lines[#plate.lines + 1] = line
                plate.regions[#plate.regions + 1] = line
            end
        end
        for _, texture in ipairs(plate.edges) do texture:SetDrawLayer(layer, borderSub) end
    end
    function plate:SetFill(color)
        for _, texture in ipairs(self.fill) do paint(texture, color) end
        return self
    end
    function plate:SetBorder(color)
        if not color then return self end
        for _, texture in ipairs(self.edges) do paint(texture, color) end
        for _, line in ipairs(self.lines) do line:SetColorTexture(color[1], color[2], color[3], color[4] or 1) end
        return self
    end
    function plate:SetShown(shown)
        for _, item in ipairs(self.regions) do if shown then item:Show() else item:Hide() end end
        return self
    end
    plate:SetFill(opts.fill)
    plate:SetBorder(opts.border)
    return plate
end

function Shape.Plate(frame, opts)
    local plate = {regions = {}, fill = {}, edges = {}, lines = {}}
    local ok, err = pcall(buildPlate, frame, opts or {}, plate)
    if ok then return plate end
    for _, item in ipairs(plate.regions) do if item.Hide then pcall(item.Hide, item) end end
    if plate.own and plate.own.Hide then pcall(plate.own.Hide, plate.own) end
    error(err, 0)
end

-- Octagon icon: the icon (and any more textures given) is clipped by an octagon mask, a dark octagon sits
-- behind it, a thin ring in the item colour around it. `parts` = the textures of the button to clip.
-- Returns {SetRing(color), SetBack(color), mask}.
function Shape.Octagon(button, opts)
    opts = opts or {}
    local mask = button.CreateMaskTexture and button:CreateMaskTexture()
    local result = {}
    local target = opts.icon or button
    if mask then
        mask:SetTexture(Shape.MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(target)
        result.mask = mask
        for _, texture in ipairs(opts.parts or {}) do
            if type(texture) == "table" and texture.AddMaskTexture then texture:AddMaskTexture(mask) end
        end
    end
    local back = button:CreateTexture(nil, "BACKGROUND", nil, -6)
    back:SetAllPoints(target)
    back:SetColorTexture(1, 1, 1, 1)
    if mask then back:AddMaskTexture(mask) end
    local ring = button:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetAllPoints(target)
    ring:SetTexture(Shape.RING)
    result.back, result.ring = back, ring
    function result.SetBack(color) paint(back, color) end
    function result.SetRing(color) paint(ring, color) end
    result.SetBack(opts.backColor)
    result.SetRing(opts.ringColor)
    return result
end

-- Glyphs drawn with lines (x, y from the centre of the button): the chat menu bubble and the channel
-- hash. Each entry is one line {x1, y1, x2, y2}.
Shape.GLYPHS = {
    bubble = {
        {-7, 2, -4, 6}, {-4, 6, 4, 6}, {4, 6, 7, 2}, {7, 2, 7, -2}, {7, -2, 4, -5},
        {4, -5, -1, -5}, {-1, -5, -5, -8}, {-5, -8, -5, -5}, {-5, -5, -7, -2}, {-7, -2, -7, 2},
    },
    channels = {
        {-2, 7, -4, -7}, {4, 7, 2, -7}, {-7, 2, 7, 2}, {-7, -3, 7, -3},
    },
    close = {{-4, 4, 4, -4}, {-4, -4, 4, 4}},
    -- Contacts: a head (small octagon) over shoulders.
    contacts = {
        {-2, 7, 2, 7}, {2, 7, 3.5, 5.5}, {3.5, 5.5, 3.5, 3.5}, {3.5, 3.5, 2, 2}, {2, 2, -2, 2}, {-2, 2, -3.5, 3.5},
        {-3.5, 3.5, -3.5, 5.5}, {-3.5, 5.5, -2, 7},
        {-7, -6, -7, -3}, {-7, -3, -3, -1}, {-3, -1, 3, -1}, {3, -1, 7, -3}, {7, -3, 7, -6}, {-7, -6, 7, -6},
    },
    -- Voice: microphone (mute) and headset (deafen).
    mic = {
        {-2, 7, 2, 7}, {2, 7, 2, 0}, {2, 0, -2, 0}, {-2, 0, -2, 7},
        {-5, 3, -5, -1}, {-5, -1, -3, -3}, {-3, -3, 3, -3}, {3, -3, 5, -1}, {5, -1, 5, 3}, {0, -3, 0, -7}, {-3, -7, 3, -7},
    },
    headset = {
        {-6, -1, -6, 3}, {-6, 3, -4, 6}, {-4, 6, 4, 6}, {4, 6, 6, 3}, {6, 3, 6, -1},
        {-7, -1, -4, -1}, {-4, -1, -4, -6}, {-4, -6, -7, -6}, {-7, -6, -7, -1},
        {7, -1, 4, -1}, {4, -1, 4, -6}, {4, -6, 7, -6}, {7, -6, 7, -1},
    },
    -- Scroll: chevron up, chevron down, chevron down over a bar (to the newest line).
    up = {{-5, -2, 0, 3}, {0, 3, 5, -2}},
    down = {{-5, 3, 0, -2}, {0, -2, 5, 3}},
    bottom = {{-5, 5, 0, 0}, {0, 0, 5, 5}, {-5, -3, 5, -3}},
    -- Fold marks of the quest tracker.
    minus = {{-5, 0, 5, 0}},
    plus = {{-5, 0, 5, 0}, {0, -5, 0, 5}},
}

Shape.GLYPH_SIZE = 24 -- the texture covers a 24 x 24 unit square around the centre of the button
function Shape.GlyphFile(kind) return MEDIA .. "Glyph-" .. kind .. ".tga" end

-- A glyph is one smooth texture (Media/Glyph-<kind>.tga, white on transparent, drawn by tools/make-shapes.py from
-- the lines above) tinted with the vertex colour: linear filtering and no snapping to the pixel grid keep it clean at
-- any UI scale. Without texture support the lines are drawn instead. Returns {SetColor(c, alpha), texture or lines}.
function Shape.Glyph(button, kind, color, thickness, size)
    local shape = Shape.GLYPHS[kind]
    if not shape then return end
    local glyph = {lines = {}}
    local texture = button.CreateTexture and button:CreateTexture(nil, "OVERLAY", nil, 4)
    if type(texture) == "table" and texture.SetTexture then
        texture:SetTexture(Shape.GlyphFile(kind))
        texture:SetSize(size or Shape.GLYPH_SIZE, size or Shape.GLYPH_SIZE)
        texture:SetPoint("CENTER", button, "CENTER", 0, 0)
        if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
        if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
        glyph.texture = texture
    elseif button.CreateLine then
        for _, points in ipairs(shape) do
            local line = button:CreateLine(nil, "OVERLAY", nil, 4)
            if line then
                line:SetThickness(thickness or 1.5)
                line:SetStartPoint("CENTER", button, points[1], points[2])
                line:SetEndPoint("CENTER", button, points[3], points[4])
                glyph.lines[#glyph.lines + 1] = line
            end
        end
    else
        return
    end
    function glyph:SetColor(c, alpha)
        local a = alpha or c[4] or 1
        if self.texture then self.texture:SetVertexColor(c[1], c[2], c[3], a) end
        for _, line in ipairs(self.lines) do line:SetColorTexture(c[1], c[2], c[3], a) end
    end
    if color then glyph:SetColor(color) end
    return glyph
end
-- A flat button on a cut-corner plate. The native art (textures of the template) is made invisible, the plate
-- sits behind the label. Colours (all optional, {r, g, b, a}):
--   fill, hover, down, selectedFill, border, hoverBorder, selectedBorder
-- `selected(button)` says when the selected look applies; `disabledIsSelected` makes a disabled button look
-- selected (the bag tabs: the open view is the disabled one). Font objects per state go in `fonts`
-- ({normal, highlight, disabled}). Click handlers and secure behaviour are not touched.
function Shape.Button(button, opts)
    if button.nrfShape then return button.nrfShape end
    opts = opts or {}
    local c = opts.colors or {}
    for _, key in ipairs({"Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled"}) do
        local texture = button[key]
        if type(texture) == "table" and texture.SetAlpha then texture:SetAlpha(0) end
    end
    for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
        local texture = button[getter] and button[getter](button)
        if texture and texture.SetAlpha then texture:SetAlpha(0) end
    end
    local fonts = opts.fonts
    if fonts then
        if fonts.normal and button.SetNormalFontObject then button:SetNormalFontObject(fonts.normal) end
        if fonts.highlight and button.SetHighlightFontObject then button:SetHighlightFontObject(fonts.highlight) end
        if fonts.disabled and button.SetDisabledFontObject then button:SetDisabledFontObject(fonts.disabled) end
    end
    local plate = Shape.Plate(button, {cut = opts.cut or 5, corners = opts.corners or "tl,br", fill = c.fill,
        border = c.border, outset = opts.outset})
    local state = {plate = plate}
    local function selected()
        if opts.selected then return opts.selected(button) end
        return opts.disabledIsSelected and button.IsEnabled and not button:IsEnabled() or false
    end
    function state.Refresh()
        local chosen = selected()
        plate:SetFill((chosen and c.selectedFill) or (state.down and c.down) or (state.over and c.hover) or c.fill)
        plate:SetBorder((chosen and c.selectedBorder) or (state.over and c.hoverBorder) or c.border)
    end
    if button.HookScript then
        local function watch(script, key, value)
            button:HookScript(script, function() if key then state[key] = value end; state.Refresh() end)
        end
        watch("OnEnter", "over", true)
        watch("OnLeave", "over", false)
        watch("OnMouseDown", "down", true)
        watch("OnMouseUp", "down", false)
        watch("OnEnable")
        watch("OnDisable")
        watch("OnShow")
    end
    state.Refresh()
    button.nrfShape = state
    return state
end

-- A thin line (an accent under a header, a divider): a flat strip anchored between two points of a frame.
function Shape.Line(frame, color, thickness, layer, sub)
    local line = frame:CreateTexture(nil, layer or "ARTWORK", nil, math.max(-8, math.min(7, sub or 1)))
    line:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    line:SetHeight(thickness or 1)
    return line
end
end)
