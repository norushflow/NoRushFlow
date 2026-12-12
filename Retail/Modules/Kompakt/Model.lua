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

-- Since 1.3.0-beta.5 the compact UI is the only Retail UI: always on. A saved switch, colour variant or
-- previousLayout from older versions stays in the saved variables untouched and is simply not read.
function Model.IsEnabled(ui)
    return true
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
--   everything else       -> "aurora": "aurora", "dark" and "gold" (variants that are no longer offered, they
--   keep rendering as saved until the next choice), nil or any unknown value.
Model.LOOKS = {"kompakt"}
function Model.Look(ui)
    return "kompakt"
end

-- Colour variant a look sets. Kompakt leaves the variant as it is (nil = do not touch).
function Model.VariantFor(look)
    if look == "aurora" then return "aurora" end
    return nil
end

-- The compact font file. With the preset on it is also the font of the whole NoRushFlow UI (menus, bags,
-- meters, beacon) and of Blizzard's default font objects; Korean and Chinese clients keep the game font.
Model.FONT_FILE = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\FiraSansCondensed-Medium.ttf"
function Model.UIFont(ui, locale)
    if Model.IsEnabled(ui) and Model.UsesFira(Model.AlphabetFor(locale)) then return Model.FONT_FILE end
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
Model.LAYOUT_NAME = "NoRushFlow"
-- Layout names of earlier versions: still recognised as the compact layout (an "Aurora Kompakt" layout keeps
-- working as it is and is never deleted); a freshly built "NoRushFlow" layout takes over on the next question.
Model.LEGACY_LAYOUTS = {"Aurora Kompakt"}
function Model.IsLegacyLayout(name)
    for _, legacy in ipairs(Model.LEGACY_LAYOUTS) do
        if name == legacy then return true end
    end
    return false
end
local FIELDS = 10
local BAR_STEP = 43.7 -- distance between two stacked action bars of the shipped layout

-- `wide` is the exact anchor of the ultrawide layout (offsets from the screen centre, taken from the
-- player's own adjusted layout); the other screens get an edge based anchor that means the same.
-- Setting ids of an action bar: 2 = number of icons. Settings are pairs of characters (id, value), each
-- written as the code 35 + number.
Model.BAR_ICONS = 10
Model.MINIMAP_RIGHT = 16 -- distance of the minimap column (cluster) from the right screen edge in the preset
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
    {2, -1, anchor = {8, 8, "UIParent", -Model.MINIMAP_RIGHT, 56}},               -- minimap bottom right
    {6, 0, anchor = {0, 0, "UIParent", 24, -28}},                -- buffs top left
    {6, 1, anchor = {2, 8, "BuffFrame", -15, -4}},               -- debuffs right-aligned under the buffs
    -- Default tooltip place (Edit Mode system "Tooltip"): where the player put it by hand, to the left of the
    -- minimap column; other screens get the same distance from the right edge.
    {11, -1, anchor = {5, 5, "UIParent", -420, -144.2}, wide = {4, 4, "UIParent", 1300, -144.2}},
    -- Quest tracker top right, its right edge in line with the minimap's: moved in from the screen edge by the
    -- minimap's own distance plus the space between the minimap and its column (`alignRight`, measured in the
    -- game when the layout is built). A deliberate difference from the player's own export (x 0 / 1301.3).
    {12, -1, anchor = {2, 2, "UIParent", 0, -2}, wide = {1, 1, "UIParent", 1301.3, -2}, alignRight = true},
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

-- Blizzard rescales the right action bars from the minimap's bottom edge to the micro menu whenever the minimap
-- (or a right bar) is flagged "default position" (Blizzard_EditMode EditModeManager.lua UpdateRightActionBarPositions:
-- available = (MinimapCluster default and its bottom - 10 or UIParent top) - (MicroButtonAndBagsBar top + 24),
-- newScale = available / bar height when the bar is higher, SetScale(newScale) for default bars). With the minimap
-- and micro menu at the bottom that space is <= 0. These records must therefore never carry the default flag.
Model.NOT_DEFAULT = {"0/3", "0/4", "2/-1", "13/-1"}
-- `systems` = the list of an Edit Mode layout ({system, systemIndex, isInDefaultPosition}); returns the keys of
-- records that are flagged default although they must not be (an old "Aurora Kompakt" layout).
function Model.StaleDefaults(systems)
    local stale = {}
    if type(systems) ~= "table" then return stale end
    local wanted = {}
    for _, key in ipairs(Model.NOT_DEFAULT) do wanted[key] = true end
    for _, record in ipairs(systems) do
        if type(record) == "table" then
            local key = tostring(record.system) .. "/" .. tostring(record.systemIndex == nil and -1 or record.systemIndex)
            if wanted[key] and record.isInDefaultPosition then stale[#stale + 1] = key end
        end
    end
    return stale
end
-- Blizzard's scale for the right bars (same formula) for given measures; used by the tests.
function Model.RightBarScale(topLimit, bottomLimit, barHeight)
    local available = topLimit - bottomLimit
    return barHeight > available and available / barHeight or 1
end

-- Offset of the group column and the raid grid (they share one anchor), in screen units against the anchor of beta.2
-- (one card column left of the player bar, 66 above it): x positive = right, y positive = up. The default is the one the
-- player fine-tuned in the game (60 to the left); a hand-set value is stored additively in account.ui.kompakt
-- (groupOffsetX / groupOffsetY), a value equal to the default is not stored.
Model.GROUP_OFFSET_LIMIT = 800
Model.GROUP_OFFSET_DEFAULT_X, Model.GROUP_OFFSET_DEFAULT_Y = -60, 0
local function clampOffset(value)
    return math.max(-Model.GROUP_OFFSET_LIMIT, math.min(Model.GROUP_OFFSET_LIMIT, value))
end
function Model.GroupOffset(ui)
    local settings = type(ui) == "table" and type(ui.kompakt) == "table" and ui.kompakt or {}
    return clampOffset(tonumber(settings.groupOffsetX) or Model.GROUP_OFFSET_DEFAULT_X),
        clampOffset(tonumber(settings.groupOffsetY) or Model.GROUP_OFFSET_DEFAULT_Y)
end
function Model.SetGroupOffset(ui, x, y)
    if type(ui) ~= "table" then return end
    if type(ui.kompakt) ~= "table" then ui.kompakt = {} end
    x = clampOffset(math.floor((x or 0) + .5))
    y = clampOffset(math.floor((y or 0) + .5))
    ui.kompakt.groupOffsetX = x ~= Model.GROUP_OFFSET_DEFAULT_X and x or nil
    ui.kompakt.groupOffsetY = y ~= Model.GROUP_OFFSET_DEFAULT_Y and y or nil
    if ui.kompakt.groupOffsetX ~= nil or ui.kompakt.groupOffsetY ~= nil then ui.kompakt.version = Model.SETTINGS_VERSION end
    return Model.GroupOffset(ui)
end
-- Reads the argument of `/nrf ui kompakt gruppe ...` and returns the new offset or an action:
--   ""                 -> {show = true}
--   "reset"            -> back to the default offset
--   "<x> <y>"          -> absolute (plain numbers, "-20" is absolute); a number with a leading "+" is added to the current one
--   "links|rechts|hoch|runter <n>" (left, right, up, down; also english) -> nudge by n (default 10)
-- Returns nil when the text is not understood.
function Model.ParseGroupCommand(text, currentX, currentY)
    text = (text or ""):lower():match("^%s*(.-)%s*$")
    if text == "" then return {show = true} end
    if text == "reset" or text == "auto" then return {x = Model.GROUP_OFFSET_DEFAULT_X, y = Model.GROUP_OFFSET_DEFAULT_Y} end
    local word, amount = text:match("^(%a+)%s*(%-?%d*%.?%d*)$")
    local directions = {links = {-1, 0}, left = {-1, 0}, rechts = {1, 0}, right = {1, 0}, hoch = {0, 1}, up = {0, 1},
        runter = {0, -1}, down = {0, -1}}
    if word and directions[word] then
        local n = tonumber(amount) or 10
        return {x = clampOffset(currentX + directions[word][1] * n), y = clampOffset(currentY + directions[word][2] * n)}
    end
    local first, second = text:match("^(%S+)%s+(%S+)$")
    if not first then first, second = text:match("^(%S+)$"), "0" end
    if not first then return nil end
    local function value(token, current)
        local relative, number = token:match("^(%+?)(%-?%d*%.?%d+)$")
        number = tonumber(number)
        if not number then return nil end
        return relative == "+" and current + number or number
    end
    local x, y = value(first, currentX), value(second, currentY)
    if x == nil or y == nil then return nil end
    return {x = clampOffset(x), y = clampOffset(y)}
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
-- opts.minimapInset: distance between the minimap's right edge and the right edge of its column (measured in
-- the game, 0 when unknown), added to the tracker's distance from the screen edge.
function Model.KompaktLayout(template, kind, opts)
    local inset = type(opts) == "table" and tonumber(opts.minimapInset) or 0
    if inset < 0 or inset > 80 then inset = 0 end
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
        if anchor and rule.alignRight then
            -- Moving the right edge in by `shift`: from the right corner anchor the offset goes down (left),
            -- from the centre based ultrawide anchor the offset (measured from the centre) goes down as well.
            local shift = Model.MINIMAP_RIGHT + inset
            anchor = {anchor[1], anchor[2], anchor[3], anchor[4] - shift, anchor[5]}
        end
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
