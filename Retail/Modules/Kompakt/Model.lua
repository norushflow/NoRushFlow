local _, NRF = ...
-- Aurora Kompakt: optional HUD preset (Retail only). This file holds only the settings and the colours.
-- It has no game API, so the tests run it as it is. The switch lives in account.ui.kompakt
-- ({enabled, version, fontSize}); nothing else is written, so switching off restores the previous look
-- exactly after /reload. Menu, setup and HUD all read it through this table.
local Model = {SETTINGS_VERSION = 1, DEFAULT_FONT_SIZE = 16, MIN_FONT_SIZE = 10, MAX_FONT_SIZE = 20}
NRF.KompaktModel = Model

function Model.Get(ui)
    return type(ui) == "table" and type(ui.kompakt) == "table" and ui.kompakt or nil
end

function Model.IsEnabled(ui)
    local settings = Model.Get(ui)
    return settings ~= nil and settings.enabled == true
end

-- Additive: creates the table on first use and never touches any other key of ui.
function Model.SetEnabled(ui, enabled)
    if type(ui) ~= "table" then return false end
    if type(ui.kompakt) ~= "table" then ui.kompakt = {} end
    ui.kompakt.enabled = enabled and true or false
    ui.kompakt.version = Model.SETTINGS_VERSION
    return ui.kompakt.enabled
end

-- The look choice of the setup window: exactly three. One truth: the preset switch (kompakt.enabled)
-- and the colour variant (account.ui.auroraVariant) decide, nothing else is stored for the choice.
--   kompakt on            -> "kompakt"
--   variant "gold"        -> "gold"
--   "aurora", "dark" (a variant that is no longer offered, it still renders as saved), nil or any
--   unknown value         -> "aurora"
Model.LOOKS = {"aurora", "kompakt", "gold"}
function Model.Look(ui)
    if Model.IsEnabled(ui) then return "kompakt" end
    return type(ui) == "table" and ui.auroraVariant == "gold" and "gold" or "aurora"
end

-- Colour variant a look sets. Kompakt leaves the variant as it is (nil = do not touch).
function Model.VariantFor(look)
    if look == "gold" then return "gold" end
    if look == "aurora" then return "aurora" end
    return nil
end

-- Name of the layout that was active before Aurora Kompakt created its own (so switching off goes back).
function Model.Previous(ui)
    local settings = Model.Get(ui)
    return settings and type(settings.previousLayout) == "string" and settings.previousLayout or nil
end

function Model.SetPrevious(ui, name)
    -- Never the preset's own layout: going back to it would leave Kompakt without a way out.
    if type(ui) ~= "table" or type(name) ~= "string" or name == Model.LAYOUT_NAME then return end
    if type(ui.kompakt) ~= "table" then ui.kompakt = {} end
    ui.kompakt.previousLayout = name
end

-- Base size of the name text. Everything else is derived from it with fixed offsets.
function Model.FontSize(ui)
    local settings = Model.Get(ui)
    local size = settings and tonumber(settings.fontSize)
    if not size then return Model.DEFAULT_FONT_SIZE end
    return math.max(Model.MIN_FONT_SIZE, math.min(Model.MAX_FONT_SIZE, math.floor(size + .5)))
end

function Model.SetFontSize(ui, size)
    size = tonumber(size)
    if type(ui) ~= "table" or not size then return nil end
    if type(ui.kompakt) ~= "table" then ui.kompakt = {} end
    ui.kompakt.fontSize = math.max(Model.MIN_FONT_SIZE, math.min(Model.MAX_FONT_SIZE, math.floor(size + .5)))
    ui.kompakt.version = Model.SETTINGS_VERSION
    return ui.kompakt.fontSize
end

-- Fira Sans Condensed covers Latin and Cyrillic. Korean and Chinese keep the stock game font of
-- their alphabet, which is what the font family falls back to for those glyphs.
Model.ALPHABETS = {"roman", "korean", "simplifiedchinese", "traditionalchinese", "russian"}
function Model.UsesFira(alphabet)
    return alphabet == "roman" or alphabet == "russian"
end

-- Alphabet that belongs to a game locale (the language the interface text is written in).
function Model.AlphabetFor(locale)
    if locale == "koKR" then return "korean"
    elseif locale == "zhCN" then return "simplifiedchinese"
    elseif locale == "zhTW" then return "traditionalchinese"
    elseif locale == "ruRU" then return "russian" end
    return "roman"
end

local function copy(color, alpha)
    return {color[1], color[2], color[3], alpha or color[4] or 1}
end

-- Colours: dark, calm surfaces of the preset; every accent, rim and text colour comes from the Aurora Gold
-- palette (`aurora` = NRF.AuroraColors("gold")). Without it the same gold values are the fallback, so the
-- preset never shows another accent colour. Class colours (player, group strips) and red (enemies) are
-- applied where the units are drawn.
local GOLD = {1, .70, 0, 1}
function Model.Palette(aurora)
    local mint = aurora and aurora.mint or GOLD
    local info = aurora and aurora.info or {.86, .78, .55, 1}
    local amber = aurora and aurora.amber or GOLD
    local rim = aurora and aurora.rim or {.27, .25, .21, .9}
    local ink = aurora and aurora.ink or {.95, .93, .87, 1}
    local muted = aurora and aurora.muted or {.72, .70, .64, 1}
    return {
        plate = {.028, .032, .040, .72},     -- soft plate behind text rows
        bodyFill = {.105, .115, .135, 1},    -- neutral dark fill of the group card body (health level)
        track = {.012, .014, .018, .86},     -- empty part of a bar
        rim = copy(rim),                     -- thin frame (slots, icons)
        rimHarm = {.82, .36, .34, .75},      -- harmful auras
        ink = copy(ink),                     -- names, values
        muted = copy(muted),                 -- level, secondary text
        accent = copy(mint),                 -- gold: own health fallback, friendly units, lines, marks
        violet = copy(mint),                 -- casts (gold as well, the name is historic)
        channel = copy(info),
        empower = copy(amber),
        hostile = {.86, .34, .32, 1},        -- attackable targets
        pet = {.34, .74, .40, 1},
        spark = {1, .98, .92, .9},
    }
end

-- Offsets from the base size for each kind of text.
Model.SizeOffsets = {name = 0, value = 0, level = 0, cast = -1, group = -3, key = -3, count = -2,
    cooldown = 0, aura = -3, small = -3, tracker = -2, header = 0}

function Model.Size(ui, kind)
    return Model.FontSize(ui) + (Model.SizeOffsets[kind] or 0)
end

-- Group cards (party in two columns, raid grid): size at scale 1.
Model.CARD_WIDTH, Model.CARD_HEIGHT, Model.CARD_GAP = 84, 46, 3

-- Text row height for a font size, used to size the single unit frames.
function Model.RowHeight(size)
    return math.ceil(size * 1.25)
end

-- Single unit frame: text row, 3 px air, a slim health bar, 1 px air and a thin power line.
Model.BAR_HEIGHT, Model.POWER_HEIGHT = 6, 2
function Model.UnitHeight(size)
    return Model.RowHeight(size) + 3 + Model.BAR_HEIGHT + 1 + Model.POWER_HEIGHT
end

---------------------------------------------------------------------------------------------------
-- Edit Mode layout "Aurora Kompakt". The layout is derived from the shipped NoRushFlow layout string
-- (Blizzard's plain export format: "version count" followed by one record of ten blanks-separated
-- fields per system: system, index, default, point, relativePoint, relativeTo, x, y, -1, settings).
-- Only anchors and the number of icons are changed; every other setting stays as shipped.
-- Anchor points: 0 TOPLEFT, 1 TOP, 2 TOPRIGHT, 3 LEFT, 4 CENTER, 5 RIGHT, 6 BOTTOMLEFT, 7 BOTTOM, 8 BOTTOMRIGHT.
---------------------------------------------------------------------------------------------------
Model.LAYOUT_NAME = "Aurora Kompakt"
local FIELDS = 10
local BAR_STEP = 43.7 -- distance between two stacked action bars of the shipped layout

-- `wide` is the exact anchor of the ultrawide layout (offsets from the screen centre, taken from the
-- player's own adjusted layout); the other screens get an edge based anchor that means the same.
-- Setting ids of an action bar: 2 = number of icons. Settings are pairs of characters (id, value), each
-- written as the code 35 + number.
Model.BAR_ICONS = 10
Model.Rules = {
    -- Action bars: the main bar (index 0) above bar 2 (index 1, hangs below it as shipped), both 10 icons,
    -- centred at the bottom. Bar 3 is parked quietly to the right of them, nothing is hidden.
    {0, 0, anchor = {7, 7, "UIParent", 0, 10 + BAR_STEP}, settings = {[2] = Model.BAR_ICONS}},
    {0, 1, settings = {[2] = Model.BAR_ICONS}},
    {0, 2, anchor = {6, 0, "MainActionBar", 0, 4}, settings = {[2] = Model.BAR_ICONS}}, -- bar 3 above the main bar
    {0, 3, anchor = {8, 6, "MicroMenuContainer", -4, 0}},        -- bar 4 left of the micro menu (mouseover)
    -- Bar 5 keeps its place at the right edge but is stored as placed by hand: Blizzard rescales the right
    -- bars to the space between minimap and micro menu only while they are in their default position, and a
    -- layout with the minimap and micro menu at the bottom leaves no such space ("Scale must be > 0").
    {0, 4, anchor = {5, 5, "UIParent", -5, -77}},
    {0, 10, anchor = {6, 0, "MultiBarBottomRight", 0, 4}},       -- stance bar above bar 3
    {0, 11, anchor = {8, 2, "MultiBarBottomRight", 0, 4}},       -- pet bar above bar 3, right side
    {2, -1, anchor = {8, 8, "UIParent", -16, 56}},               -- minimap bottom right
    {6, 0, anchor = {0, 0, "UIParent", 24, -28}},                -- buffs top left
    {6, 1, anchor = {2, 8, "BuffFrame", -15, -4}},               -- debuffs right-aligned under the buffs
    -- Default tooltip place (Edit Mode system "Tooltip"): where the player put it by hand, to the left of the
    -- minimap column; other screens get the same distance from the right edge.
    {11, -1, anchor = {5, 5, "UIParent", -420, -144.2}, wide = {4, 4, "UIParent", 1300, -144.2}},
    {12, -1, anchor = {2, 2, "UIParent", 0, -2}, wide = {1, 1, "UIParent", 1301.3, -2}}, -- quest tracker top right
    {13, -1, anchor = {8, 8, "UIParent", 0, 2}, wide = {7, 7, "UIParent", 1266.8, 2},    -- micro menu bottom right, smaller
        settings = {[2] = 6}},
    {16, -1, anchor = {5, 5, "UIParent", -300, 484.2}, wide = {4, 4, "UIParent", 1100, 484.2}}, -- durability, upper right
}

local function split(text)
    local tokens = {}
    for token in text:gmatch("%S+") do tokens[#tokens + 1] = token end
    return tokens
end

-- Returns the records of a layout string, or nil and a reason.
function Model.ParseLayout(text)
    if type(text) ~= "string" then return nil, "no text" end
    local tokens = split(text)
    local version, count = tonumber(tokens[1]), tonumber(tokens[2])
    if not version or not count or #tokens ~= 2 + count * FIELDS then return nil, "unexpected layout format" end
    local entries = {}
    for slot = 1, count do
        local first = 3 + (slot - 1) * FIELDS
        local entry = {}
        for field = 1, FIELDS do entry[field] = tokens[first + field - 1] end
        entries[slot] = entry
    end
    return {version = tokens[1], entries = entries}
end

function Model.FormatLayout(layout)
    local parts = {layout.version, tostring(#layout.entries)}
    for _, entry in ipairs(layout.entries) do
        for field = 1, FIELDS do parts[#parts + 1] = entry[field] end
    end
    return table.concat(parts, " ")
end

local function number(value)
    local text = string.format("%.1f", value)
    return text
end

-- Sets one setting of a record (adds it when missing); the pairs stay sorted by id.
function Model.SetSetting(entry, id, value)
    local settings = entry[10]
    if #settings % 2 ~= 0 then return false end
    local pairsList, found = {}, false
    for position = 1, #settings, 2 do
        local key = settings:byte(position) - 35
        local current = settings:byte(position + 1) - 35
        if key == id then current, found = value, true end
        pairsList[#pairsList + 1] = {key, current}
    end
    if not found then pairsList[#pairsList + 1] = {id, value} end
    table.sort(pairsList, function(a, b) return a[1] < b[1] end)
    local out = {}
    for _, item in ipairs(pairsList) do
        if item[1] < 0 or item[1] > 59 or item[2] < 0 or item[2] > 59 then return false end
        out[#out + 1] = string.char(35 + item[1], 35 + item[2])
    end
    entry[10] = table.concat(out)
    return true
end

function Model.GetSetting(entry, id)
    local settings = entry[10]
    for position = 1, #settings - 1, 2 do
        if settings:byte(position) - 35 == id then return settings:byte(position + 1) - 35 end
    end
end

-- The Kompakt layout string for a shipped layout string, or nil and a reason. Each rule must find its
-- record exactly once; a changed template never produces a half-moved layout.
function Model.KompaktLayout(template, kind)
    local layout, reason = Model.ParseLayout(template)
    if not layout then return nil, reason end
    for _, rule in ipairs(Model.Rules) do
        local found
        for _, entry in ipairs(layout.entries) do
            if tonumber(entry[1]) == rule[1] and tonumber(entry[2]) == rule[2] then
                if found then return nil, "duplicate record" end
                found = entry
            end
        end
        if not found then return nil, "missing record " .. rule[1] .. "/" .. rule[2] end
        local anchor = (kind == "ultrawide" and rule.wide) or rule.anchor
        if anchor then
            found[3], found[4], found[5], found[6] = "0", tostring(anchor[1]), tostring(anchor[2]), anchor[3]
            found[7], found[8] = number(anchor[4]), number(anchor[5])
        end
        for id, value in pairs(rule.settings or {}) do
            if not Model.SetSetting(found, id, value) then return nil, "bad settings" end
        end
    end
    return Model.FormatLayout(layout)
end
