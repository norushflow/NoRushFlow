-- Aurora Kompakt shape building block (cut corners, octagon icons, glyphs): geometry and drawing calls.
local addon = {}
local function load(path, env, ...)
    local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
    return chunk(...)
end

-- A frame that records what is created on it.
local function region(kind)
    local r = {kind = kind, points = {}, calls = {}}
    setmetatable(r, {__index = function(self, key)
        return function(object, ...) self.calls[#self.calls + 1] = {key, ...}; return object end
    end})
    r.SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end
    r.SetTexture = function(self, file) self.file = file end
    r.SetTexCoord = function(self, ...) self.coord = {...} end
    r.SetVertexColor = function(self, ...) self.color = {...} end
    r.SetColorTexture = function(self, ...) self.color = {...} end
    r.SetStartPoint = function(self, ...) self.start = {...} end
    r.SetEndPoint = function(self, ...) self["end"] = {...} end
    r.SetThickness = function(self, value) self.thickness = value end
    r.AddMaskTexture = function(self, mask) self.mask = mask end
    r.Show = function(self) self.shown = true end
    r.Hide = function(self) self.shown = false end
    return r
end
local function frame()
    local f = region("Frame")
    f.textures, f.lines, f.children, f.masks = {}, {}, {}, {}
    local function checkSub(sub) assert(sub == nil or (sub >= -8 and sub <= 7), "sublevel must be between -8 and 7: " .. tostring(sub)) end
    f.CreateTexture = function(self, _, _, _, sub) checkSub(sub); local t = region("Texture"); self.textures[#self.textures + 1] = t; return t end
    f.CreateLine = function(self, _, _, _, sub) checkSub(sub); local l = region("Line"); self.lines[#self.lines + 1] = l; return l end
    f.CreateMaskTexture = function(self) local m = region("Mask"); self.masks[#self.masks + 1] = m; return m end
    f.GetFrameLevel = function() return 5 end
    return f
end
local registered
local addon = {Register = function(_, _, fn) registered = fn end}
local env = setmetatable({CreateFrame = function() return frame() end, unpack = unpack or table.unpack}, {__index = _G})
load("Retail/Modules/Kompakt/Shape.lua", env, "NoRushFlow", addon)
registered("NoRushFlow", {})
local Shape = assert(addon.KompaktShape)

-- Corner parsing: words, "all", tables, garbage.
local c = Shape.Corners("tl, br")
assert(c.tl and c.br and not c.tr and not c.bl)
c = Shape.Corners("all")
assert(c.tl and c.tr and c.bl and c.br)
c = Shape.Corners({tr = true, bl = true, xx = true})
assert(c.tr and c.bl and not c.tl and not c.br)
c = Shape.Corners(nil)
assert(not (c.tl or c.tr or c.bl or c.br))
assert(not Shape.Corners("nonsense").tl)

-- Border segments start behind each cut corner and end in front of the next one.
local seg = Shape.Segments(Shape.Corners("tl,br"), 6)
assert(seg.top[1] == 6 and seg.top[2] == 0 and seg.bottom[1] == 0 and seg.bottom[2] == 6)
assert(seg.left[1] == 6 and seg.left[2] == 0 and seg.right[1] == 0 and seg.right[2] == 6)
assert(#seg.diagonals == 2 and seg.diagonals[1] == "tl" and seg.diagonals[2] == "br")
seg = Shape.Segments(Shape.Corners("all"), 4)
assert(#seg.diagonals == 4 and seg.top[1] == 4 and seg.top[2] == 4)

-- A plate: nine surface pieces, border strips and one line per cut corner; cut corners use the tile.
local host = frame()
local plate = Shape.Plate(host, {cut = 8, corners = "tl,br", fill = {.1, .2, .3, .9}, border = {1, .7, 0, 1}, outset = {2, 3, 4, 5}})
local holder = plate.holder
assert(holder ~= host and #holder.textures == 9 + 4 and #holder.lines == 2, #holder.textures .. "/" .. #holder.lines)
assert(#plate.fill == 9 and #plate.edges == 4 and plate.cut == 8)
local tiles = {}
for _, texture in ipairs(plate.fill) do if texture.file == Shape.CORNER then tiles[#tiles + 1] = texture end end
assert(#tiles == 2, "two cut corners use the tile")
assert(tiles[1].coord[1] == 0 and tiles[2].coord[1] == 1 and tiles[2].coord[3] == 1, "tile mirrored for the bottom right")
assert(plate.fill[1].color[1] == .1 and plate.fill[1].color[4] == .9, "fill colour")
assert(plate.edges[1].color[2] == .7 and plate.lines[1].color[1] == 1, "border colour on strips and lines")
local top = holder.points
assert(top[1][1] == "TOPLEFT" and top[1][2] == host and top[1][4] == -2 and top[1][5] == 3, "outset left/top")
assert(top[2][1] == "BOTTOMRIGHT" and top[2][4] == 4 and top[2][5] == -5, "outset right/bottom")
assert(plate.lines[1].start[1] == "TOPLEFT" and plate.lines[1].start[3] == 0 and plate.lines[1].start[4] == -8
    and plate.lines[1]["end"][3] == 8 and plate.lines[1]["end"][4] == 0, "diagonal across the top left corner")
-- Border strips stop at the cut corners.
assert(plate.edges[1].points[1][4] == 8 and plate.edges[1].points[2][4] == 0, "top strip starts after the cut")
plate:SetFill({1, 1, 1, 1}):SetBorder({0, 0, 0, 1})
assert(plate.fill[5].color[1] == 1 and plate.edges[2].color[1] == 0 and plate.lines[2].color[1] == 0)
plate:SetShown(false)
assert(plate.regions[1].shown == false and plate.lines[1].shown == false)

-- Geometry: the nine surface pieces tile the plate exactly (no gap, no overlap) and the border strips are one pixel
-- thick. Every two-point piece is a TOPLEFT/BOTTOMRIGHT pair (two anchors on one side contradict each other).
do
    local W, H = 120, 70
    local at = {TOPLEFT = {0, H}, TOP = {W / 2, H}, TOPRIGHT = {W, H}, LEFT = {0, H / 2}, CENTER = {W / 2, H / 2},
        RIGHT = {W, H / 2}, BOTTOMLEFT = {0, 0}, BOTTOM = {W / 2, 0}, BOTTOMRIGHT = {W, 0}}
    local function rect(region, size)
        local a = region.points
        if #a == 2 then
            assert(a[1][1] == "TOPLEFT" and a[2][1] == "BOTTOMRIGHT", "two anchors must be TOPLEFT and BOTTOMRIGHT")
            local l, t = at[a[1][3]][1] + a[1][4], at[a[1][3]][2] + a[1][5]
            local r, b = at[a[2][3]][1] + a[2][4], at[a[2][3]][2] + a[2][5]
            return l, b, r, t
        end
        assert(#a == 1 and size, "single anchored piece needs a size")
        local ax, ay = at[a[1][3]][1] + a[1][4], at[a[1][3]][2] + a[1][5]
        local l = a[1][1]:find("LEFT") and ax or ax - size
        local b = a[1][1]:find("BOTTOM") and ay or ay - size
        return l, b, l + size, b + size
    end
    for _, spec in ipairs({{cut = 8, corners = "tl,br"}, {cut = 6, corners = "all"}, {cut = 5, corners = nil}}) do
        local geo = frame()
        local plate = Shape.Plate(geo, {cut = spec.cut, corners = spec.corners, fill = {1, 1, 1, 1}, border = {1, 1, 1, 1}, direct = true})
        local area, grid = 0, {}
        for index, piece in ipairs(plate.fill) do
            local calls = piece.calls
            local size
            for _, call in ipairs(calls) do if call[1] == "SetSize" then size = call[2] end end
            local l, b, r, t = rect(piece, size)
            assert(r > l and t > b, "piece " .. index .. " has a size")
            assert(l >= 0 and b >= 0 and r <= W and t <= H, "piece inside the plate")
            area = area + (r - l) * (t - b)
        end
        assert(area == W * H, "surface tiles the plate exactly: " .. area .. " vs " .. W * H)
        local edgeArea = 0
        for _, piece in ipairs(plate.edges) do
            local l, b, r, t = rect(piece)
            assert(math.min(r - l, t - b) == 1, "border strip is one pixel thick: " .. (r - l) .. "x" .. (t - b))
            edgeArea = edgeArea + (r - l) * (t - b)
        end
        local seg = Shape.Segments(Shape.Corners(spec.corners), spec.cut)
        local expected = (W - seg.top[1] - seg.top[2]) + (W - seg.bottom[1] - seg.bottom[2])
            + (H - seg.left[1] - seg.left[2]) + (H - seg.right[1] - seg.right[2])
        assert(edgeArea == expected, "border strips span the sides: " .. edgeArea .. " vs " .. expected)
    end
end
-- Input line vs. window: the plate that follows the chat frame has the same left and right edge as the window's own plate
-- (both 6 px beyond the frame), sits 8 px below its bottom edge (4 px under the window plate) and is as high as asked.
do
    local chat, box = frame(), frame()
    local window = Shape.Plate(chat, {cut = 10, corners = "tl,br", fill = {0, 0, 0, 1}, outset = {6, 4, 6, 4}})
    local input = Shape.Plate(box, {cut = 6, corners = "tl,br", fill = {0, 0, 0, 1}, follow = {frame = chat, outset = 6, drop = 8, height = 22}})
    local w, i = window.holder.points, input.holder.points
    assert(w[1][2] == chat and i[1][2] == chat and w[2][2] == chat and i[2][2] == chat, "both anchored to the chat frame")
    assert(w[1][4] == -6 and i[1][4] == -6 and w[2][4] == 6 and i[2][4] == 6, "same left and right edge")
    assert(i[1][3] == "BOTTOMLEFT" and i[1][5] == -8 and i[2][5] == -8 - 22, "4 px under the window plate, 22 px high")
    assert(w[2][5] == -4, "window plate reaches 4 px below")
end
-- Sublevels outside the range the game accepts are clamped (the bag window once asked for -9).
Shape.Plate(frame(), {cut = 6, corners = "tl", fill = {0, 0, 0, 1}, border = {1, 1, 1, 1}, direct = true, sub = -9, borderSub = 12})
Shape.Line(frame(), {1, 1, 1, 1}, 1, "BACKGROUND", -12)
-- No border: no strips and no lines; direct drawing uses the frame itself.
local direct = Shape.Plate(host, {cut = 5, corners = "all", fill = {0, 0, 0, 1}, direct = true})
assert(direct.holder == host and #host.textures == 9 and #host.lines == 0 and #direct.edges == 0)
assert(#direct.fill == 9)
-- A tiny cut never gets below two pixels.
assert(Shape.Plate(frame(), {cut = 0, direct = true}).cut == 2)

-- Octagon icon: icon, back plate and extra parts share one mask; the ring is tinted separately.
local button = frame()
local icon, highlight = region("Texture"), region("Texture")
local oct = Shape.Octagon(button, {icon = icon, parts = {icon, highlight}, backColor = {0, 0, 0, 1}, ringColor = {1, 1, 1, 1}})
assert(#button.masks == 1 and oct.mask == button.masks[1] and icon.mask == oct.mask and highlight.mask == oct.mask)
assert(button.textures[1].mask == oct.mask, "back plate is clipped too")
assert(button.textures[2].file == Shape.RING and button.textures[2].color[1] == 1, "ring")
oct.SetRing({.3, .4, .5, 1})
assert(button.textures[2].color[1] == .3)
-- No mask support: the octagon degrades to plate and ring without an error.
local plain = frame()
plain.CreateMaskTexture = false
assert(Shape.Octagon(plain, {icon = icon}).mask == nil)

-- Glyphs: one smooth texture per symbol, tinted in the given colour, no pixel snapping, 24 units square.
local chat = frame()
local glyph = Shape.Glyph(chat, "bubble", {1, .7, 0, 1})
local gt = glyph.texture
assert(gt and gt.file == Shape.GlyphFile("bubble") and gt.color[2] == .7, "texture and colour")
local sizes = {}
for _, call in ipairs(gt.calls) do sizes[call[1]] = call end
assert(sizes.SetSize[2] == 24 and sizes.SetSize[3] == 24 and sizes.SetSnapToPixelGrid[2] == false and sizes.SetTexelSnappingBias[2] == 0,
    "square, linear, no snapping")
assert(Shape.Glyph(frame(), "channels").texture and Shape.Glyph(frame(), "unknown") == nil)
glyph:SetColor({0, 1, 0, 1}, .5)
assert(gt.color[2] == 1 and gt.color[4] == .5)
-- Without texture support the lines are drawn instead.
local plainFrame = frame()
plainFrame.CreateTexture = false
local fallback = Shape.Glyph(plainFrame, "bubble", {1, .7, 0, 1})
assert(#fallback.lines == #Shape.GLYPHS.bubble and fallback.lines[1].color[2] == .7 and fallback.lines[1].thickness == 1.5)
-- Every glyph texture of the shape list exists in the media folder (the package carries them), 128 px, 32 bit.
for kind in pairs(Shape.GLYPHS) do
    local file = assert(io.open("Retail/Media/Glyph-" .. kind .. ".tga", "rb"), "texture for " .. kind)
    local header = file:read(18)
    file:close()
    local width, height, bits = header:byte(13) + header:byte(14) * 256, header:byte(15) + header:byte(16) * 256, header:byte(17)
    assert(width == 128 and height == 128 and bits == 32, kind .. " texture is 128 x 128, 32 bit")
end
for _, name in ipairs({"Octagon-Mask", "Octagon-Ring"}) do
    local file = assert(io.open("Retail/Media/" .. name .. ".tga", "rb"))
    local header = file:read(18)
    file:close()
    assert(header:byte(13) + header:byte(14) * 256 >= 128, name .. " at least 128 px")
end
-- Every glyph point stays inside a 24 px button.
for kind, shape in pairs(Shape.GLYPHS) do
    for _, p in ipairs(shape) do for _, v in ipairs(p) do assert(math.abs(v) <= 10, kind) end end
end
print("test_shape: ok")
