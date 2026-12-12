local _, Project = ...
-- Bag layout: sorts items into categories, searches and orders them, and places them on a grid.
-- No WoW frames and no game calls: item facts come in through an info function, so the rules
-- run in plain Lua tests. Retail item class ids follow Enum.ItemClass.
local Layout = {}
Project.BagLayout = Layout

Layout.CATEGORIES = {"new", "equipment", "weapons", "jewelry", "openable", "mounts", "consumable", "crafting", "recipes", "quest", "junk", "other"}
local ORDER = {}
for i, name in ipairs(Layout.CATEGORIES) do ORDER[name] = i end
Layout.ORDER = ORDER

-- Display names for the section headers (English default, the window localises them).
Layout.NAMES = {new = "New", equipment = "Armor", weapons = "Weapons", jewelry = "Jewelry", openable = "Openable", mounts = "Mounts",
    consumable = "Consumables",
    crafting = "Materials", recipes = "Recipes", quest = "Quest", junk = "Junk", other = "Other"}

local CLASS = {consumable = 0, container = 1, weapon = 2, gem = 3, armor = 4, reagent = 5,
    tradeskill = 7, recipe = 9, quest = 12, misc = 15, glyph = 16, battlepet = 17, profession = 19}
Layout.CLASS = CLASS

-- Rings, necklaces and trinkets are armor for the game; they get a section of their own.
local JEWELRY = {INVTYPE_FINGER = true, INVTYPE_NECK = true, INVTYPE_TRINKET = true}
local MOUNT_SUBCLASS = 5 -- Enum.ItemMiscellaneousSubclass.Mount

local BY_CLASS = {
    [CLASS.weapon] = "weapons", [CLASS.armor] = "equipment",
    [CLASS.consumable] = "consumable",
    [CLASS.tradeskill] = "crafting", [CLASS.gem] = "crafting", [CLASS.reagent] = "crafting",
    [CLASS.profession] = "equipment", [CLASS.recipe] = "recipes",
    [CLASS.quest] = "quest",
}

-- info(id) -> {name, classID, subClassID, equipLoc, isQuest}; may return nil while the item is not cached.
-- item.opens: the game says this slot can be opened (chests, bags of loot, lockboxes).
-- overrides: {[itemID] = category} chosen by the player. isNew(item) tells fresh loot.
function Layout.Category(item, info, overrides, isNew)
    local override = overrides and overrides[item.id]
    if override and ORDER[override] then return override end
    if isNew and isNew(item) then return "new" end
    if item.quality == 0 then return "junk" end
    if item.isQuest then return "quest" end
    local data = info and info(item.id)
    if data and data.isQuest then return "quest" end
    if item.opens then return "openable" end
    if not data then return "other" end
    if JEWELRY[data.equipLoc] then return "jewelry" end
    if data.classID == CLASS.misc and data.subClassID == MOUNT_SUBCLASS then return "mounts" end
    return BY_CLASS[data.classID] or "other"
end

-- Case-insensitive plain match on name or category name; empty query matches everything.
function Layout.Matches(item, query, info, categoryName)
    if not query or query == "" then return true end
    query = query:lower()
    local data = info and info(item.id)
    local name = data and data.name
    if type(name) == "string" and name:lower():find(query, 1, true) then return true end
    if categoryName and categoryName:lower():find(query, 1, true) then return true end
    return false
end

local function sortKey(a, b, info)
    local qa, qb = a.quality or 1, b.quality or 1
    if qa ~= qb then return qa > qb end
    local da, db = info and info(a.id), info and info(b.id)
    local na, nb = da and da.name or "", db and db.name or ""
    if na ~= nb then return na < nb end
    if a.id ~= b.id then return a.id < b.id end
    return (a.count or 1) > (b.count or 1)
end

-- Returns an ordered list of sections {category, items = {...}, matched}. opts:
-- info, overrides, isNew, query, merge (stack identical item ids into one tile, default true).
-- With a query, items that do not match are dropped; empty sections are never listed.
function Layout.Build(items, opts)
    opts = opts or {}
    local info = opts.info
    local buckets = {}
    for _, name in ipairs(Layout.CATEGORIES) do buckets[name] = {} end
    local merged = {}
    for _, item in ipairs(items or {}) do
        local category = Layout.Category(item, info, opts.overrides, opts.isNew)
        local entry = item
        if opts.merge ~= false and item.id then
            local key = category .. ":" .. item.id .. ":" .. tostring(item.quality)
            local previous = merged[key]
            if previous then
                previous.count = previous.count + (item.count or 1)
                previous.stacks = previous.stacks + 1
                entry = nil
            else
                entry = {id = item.id, count = item.count or 1, quality = item.quality, link = item.link,
                    slot = item.slot, opens = item.opens, stacks = 1, source = item}
                merged[key] = entry
            end
        end
        if entry and Layout.Matches(entry, opts.query, info, Layout.NAMES[category]) then
            local list = buckets[category]
            list[#list + 1] = entry
        end
    end
    local sections = {}
    for _, name in ipairs(Layout.CATEGORIES) do
        local list = buckets[name]
        if #list > 0 then
            table.sort(list, function(a, b) return sortKey(a, b, info) end)
            sections[#sections + 1] = {category = name, items = list}
        end
    end
    return sections
end

-- Places sections on a grid of `columns` tiles. Each section starts on its own row below a
-- header row. Returns placements {section = i, index = j, row = r, col = c} (1-based, header
-- rows excluded from the list) and headers {section = i, row = r}, plus the total row count.
function Layout.Grid(sections, columns)
    columns = math.max(math.floor(columns or 1), 1)
    local tiles, headers = {}, {}
    local row = 0
    for s, section in ipairs(sections) do
        row = row + 1
        headers[#headers + 1] = {section = s, row = row}
        local col = 0
        for j = 1, #section.items do
            if col == 0 then row = row + 1 end
            col = col + 1
            tiles[#tiles + 1] = {section = s, index = j, row = row, col = col}
            if col == columns then col = 0 end
        end
    end
    return tiles, headers, row
end

-- Free-slot summary for a header: "12/48".
function Layout.FreeText(free, size)
    if not free or not size then return "" end
    return string.format("%d/%d", free, size)
end

-- Tooltip lines for the stored counts of an item. parts: Store:Count result; characters: map
-- key -> {name}; locations: map location -> display name. Returns a list of {left, right} pairs
-- (a total line first, then one line per character and shared place), empty if nothing is stored.
function Layout.TooltipLines(total, parts, characters, locations, totalLabel)
    local lines = {}
    if not total or total <= 0 then return lines end
    lines[1] = {totalLabel or "Total", tostring(total)}
    local order, byKey = {}, {}
    for _, part in ipairs(parts) do
        local key = part.key or "\0shared"
        local entry = byKey[key]
        if not entry then
            local who = part.key and characters[part.key] and characters[part.key].name or part.key
            entry = {who = who or (locations[part.location] or part.location), count = 0, where = {}}
            byKey[key] = entry
            order[#order + 1] = entry
        end
        entry.count = entry.count + part.count
        entry.where[#entry.where + 1] = (locations[part.location] or part.location) .. " " .. part.count
    end
    for _, entry in ipairs(order) do
        lines[#lines + 1] = {entry.who, entry.count .. " (" .. table.concat(entry.where, ", ") .. ")"}
    end
    return lines
end
