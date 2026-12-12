-- Bag store and bag layout: snapshots, counts across characters, categories, search, sorting, grid.
local project = {}
assert(loadfile("Shared/Modules/NRFBagStore.lua"))("NoRushFlow", project)
assert(loadfile("Shared/Modules/NRFBagLayout.lua"))("NoRushFlow", project)
local Store, Layout = assert(project.BagStore), assert(project.BagLayout)

-- ---- Store with a fake source ----
local fake = {
    bags = {{id = 100, count = 5, quality = 1}, {id = 100, count = 3, quality = 1}, {id = 200, count = 1, quality = 4, link = "|Hitem:200|h[Sword]|h"}},
    bank = {{id = 100, count = 20, quality = 1}},
    warband = {{id = 100, count = 7, quality = 1}, {id = 300, count = 2, quality = 2}},
}
local source = {
    Scan = function(location) return fake[location], 6 end,
    IsShared = function(location) return location == "warband" end,
}
local db = {}
local store = Store.New(db, source)
local ann, bob = Store.Key("Ann", "R1"), Store.Key("Bob", "R1")
assert(ann == "Ann-R1" and Store.Key("", "R1") == nil and Store.Key("X") == "X-?")
store:SetCharacter(ann, {name = "Ann", realm = "R1", class = "MAGE", money = 1234})
assert(store:Scan(ann, "bags") and store:Scan(ann, "bank") and store:Scan(ann, "warband"))
assert(not store:Scan(ann, "mail"), "an unreadable location is not stored")
store:SetCharacter(bob, {name = "Bob", realm = "R1", class = "WARRIOR"})
fake.bags = {{id = 100, count = 2, quality = 1}}
assert(store:Scan(bob, "bags"))

local total, parts = store:Count(100)
assert(total == 5 + 3 + 20 + 7 + 2, total)
assert(#parts == 4)
assert(parts[1].key == nil and parts[1].location == "warband" and parts[2].key == "Ann-R1" and parts[#parts].key == "Bob-R1")
-- The warband bank is stored once and counted once, whoever scanned it.
assert(select(1, store:Count(300)) == 2)
-- The place the player looks at is left out of a tooltip count.
local others = store:Count(100, {exclude = {key = ann, location = "bags"}})
assert(others == total - 8)
-- A new snapshot replaces the old one.
fake.bags = {{id = 100, count = 1, quality = 1}}
store:Scan(ann, "bags")
assert(store:Count(100) == 1 + 20 + 7 + 2)
local free, size = store:Slots(ann, "bags")
assert(size == 6 and free == 5)
assert(store:Slots(ann, "nowhere") == nil)
-- Character items are merged per id and location.
fake.bank = {{id = 100, count = 4}, {id = 100, count = 6}, {id = 200, count = 1}}
store:Scan(ann, "bank")
local items = store:CharacterItems(ann)
local bankCount
for _, it in ipairs(items) do if it.location == "bank" and it.id == 100 then bankCount = it.count end end
assert(bankCount == 10)
assert(#store:Characters() == 2 and store:Characters()[1].money == 1234)
-- Gold summary: richest first, the current character with the live amount, old data flagged, sum over all.
do
    local day = 86400
    local list = {
        {key = "a-r", name = "Ann", realm = "R", class = "MAGE", money = 500, seen = 1000 * day},
        {key = "b-r", name = "Bob", realm = "R", class = "ROGUE", money = 9000, seen = 1000 * day - 40 * day},
        {key = "c-r", name = "Cid", realm = "R", money = 9000, seen = 1000 * day - 3 * day},
        {key = "d-r", name = "Dan", realm = "R"},
    }
    local summary = Store.GoldSummary(list, "a-r", 1000 * day, 12345)
    assert(summary.total == 12345 + 9000 + 9000 + 0, summary.total)
    local order = {}
    for _, e in ipairs(summary.entries) do order[#order + 1] = e.name end
    assert(table.concat(order, ",") == "Ann,Bob,Cid,Dan", table.concat(order, ","))
    local ann = summary.entries[1]
    assert(ann.current and ann.money == 12345 and ann.age == nil and not ann.stale, "live amount for the current one")
    assert(summary.entries[2].age == 40 and summary.entries[2].stale, "Bob was last seen 40 days ago")
    assert(summary.entries[3].age == 3 and not summary.entries[3].stale)
    assert(summary.entries[4].money == 0 and summary.entries[4].age == nil and not summary.entries[4].stale, "no data: zero, no age")
    -- Custom limit, current character without a record, garbage input.
    assert(Store.GoldSummary(list, "a-r", 1000 * day, 1, 2).entries[2].stale, "custom limit")
    local alone = Store.GoldSummary({}, "z-r", 5, 777)
    assert(#alone.entries == 1 and alone.entries[1].current and alone.total == 777)
    assert(Store.GoldSummary(nil, nil, nil, nil).total == 0)
    -- A clock that went backwards gives no age instead of a negative one.
    assert(Store.GoldSummary({{key = "x", name = "X", money = 1, seen = 100}}, "y", 50).entries[1].age == nil)
end
-- Bad records are dropped, secret values are neutralised.
local secret = {}
issecretvalue = function(v) return v == secret end
store:Snapshot(bob, "bags", {{id = secret, count = 1}, {id = 5, count = secret, link = secret}, {id = -1}, "x", {id = 9}})
issecretvalue = nil
local list = store:Items(bob, "bags")
assert(#list == 2 and list[1].id == 5 and list[1].count == 1 and list[1].link == nil and list[2].id == 9)
store:Remove(bob)
assert(#store:Characters() == 1 and store:Items(bob, "bags") == nil)
-- Persistence shape survives a reload of the same table.
local again = Store.New(db)
assert(again:Count(100) == store:Count(100))

-- ---- Layout ----
local C = Layout.CLASS
local infos = {
    [1] = {name = "Iron Sword", classID = C.weapon}, [2] = {name = "Cloth Robe", classID = C.armor},
    [3] = {name = "Healing Potion", classID = C.consumable}, [4] = {name = "Silver Ore", classID = C.tradeskill},
    [5] = {name = "Old Letter", classID = C.quest}, [6] = {name = "Broken Tooth", classID = C.misc},
    [7] = {name = "Mystery", classID = C.misc, isQuest = true}, [8] = {name = "Ruby", classID = C.gem},
}
local info = function(id) return infos[id] end
local function item(id, count, quality) return {id = id, count = count or 1, quality = quality or 1} end

assert(Layout.Category(item(1), info) == "weapons")
assert(Layout.Category(item(2), info) == "equipment")
assert(Layout.Category(item(3), info) == "consumable")
assert(Layout.Category(item(4), info) == "crafting" and Layout.Category(item(8), info) == "crafting")
assert(Layout.Category(item(5), info) == "quest" and Layout.Category(item(7), info) == "quest")
assert(Layout.Category(item(6), info) == "other")
assert(Layout.Category(item(6, 1, 0), info) == "junk", "grey quality is junk")
assert(Layout.Category(item(99), info) == "other", "an uncached item is not lost")
assert(Layout.Category({id = 99, quality = 1, isQuest = true}, info) == "quest", "quest flag of the slot counts")
assert(Layout.Category(item(1), info, {[1] = "junk"}) == "junk", "player assignment wins")
assert(Layout.Category(item(1), info, {[1] = "bogus"}) == "weapons")
local fresh = {[3] = true}
assert(Layout.Category(item(3), info, nil, function(i) return fresh[i.id] end) == "new")

local bag = {item(4, 10, 1), item(4, 5, 1), item(1, 1, 4), item(2, 1, 2), item(3, 3, 1), item(3, 2, 1), item(6, 1, 0), item(5, 1, 1)}
local sections = Layout.Build(bag, {info = info})
local names = {}
for _, s in ipairs(sections) do names[#names + 1] = s.category end
assert(table.concat(names, ",") == "equipment,weapons,consumable,crafting,quest,junk", table.concat(names, ","))
-- Armor and weapons are separate sections, materials and recipes too.
assert(sections[1].items[1].id == 2 and sections[2].items[1].id == 1)
-- Same item id merges into one tile.
assert(#sections[4].items == 1 and sections[4].items[1].count == 15 and sections[4].items[1].stacks == 2)
assert(#Layout.Build(bag, {info = info, merge = false})[4].items == 2)
infos[20] = {name = "Recipe: Soup", classID = C.recipe}
assert(Layout.Category(item(20), info) == "recipes")
-- Rings, necklaces and trinkets, mounts and openable items have their own sections.
for _, loc in ipairs({"INVTYPE_FINGER", "INVTYPE_NECK", "INVTYPE_TRINKET"}) do
    assert(Layout.Category(item(30), function() return {classID = 4, subClassID = 0, equipLoc = loc} end) == "jewelry", loc)
end
assert(Layout.Category(item(30), function() return {classID = 4, subClassID = 4, equipLoc = "INVTYPE_HEAD"} end) == "equipment")
assert(Layout.Category(item(31), function() return {classID = 15, subClassID = 5} end) == "mounts")
assert(Layout.Category(item(31), function() return {classID = 15, subClassID = 4} end) == "other")
assert(Layout.Category({id = 32, quality = 2, opens = true}, info) == "openable", "openable slot")
assert(Layout.Category({id = 32, quality = 2, opens = true, isQuest = true}, info) == "quest")
-- Search by item name and by category name.
local found = Layout.Build(bag, {info = info, query = "ore"})
assert(#found == 1 and found[1].category == "crafting")
found = Layout.Build(bag, {info = info, query = "JUNK"})
assert(#found == 1 and found[1].category == "junk")
assert(#Layout.Build(bag, {info = info, query = "zzz"}) == 0)
-- Sort inside a category: quality, then name.
infos[21] = {name = "Aardvark Plate", classID = C.armor}
local sorted = Layout.Build({item(2, 1, 2), item(21, 1, 2)}, {info = info})[1].items
assert(sorted[1].id == 21 and sorted[2].id == 2, "Aardvark Plate sorts before Cloth Robe")

-- Grid: header row per section, tiles wrap at the column count.
local tiles, headers, rows = Layout.Grid({{items = {1, 2, 3}}, {items = {1}}}, 2)
assert(#headers == 2 and headers[1].row == 1 and headers[2].row == 4)
assert(#tiles == 4 and tiles[3].row == 3 and tiles[3].col == 1 and tiles[4].row == 5)
assert(rows == 5)
local _, _, none = Layout.Grid({}, 8)
assert(none == 0)
assert(Layout.FreeText(3, 10) == "3/10" and Layout.FreeText(nil, 10) == "")
local lines = Layout.TooltipLines(8, {{key = "Ann-R1", location = "bags", count = 5}, {key = "Ann-R1", location = "bank", count = 1},
    {location = "warband", count = 2}}, {["Ann-R1"] = {name = "Ann"}}, {bags = "Bags", bank = "Bank", warband = "Warband"})
assert(#lines == 3 and lines[1][2] == "8" and lines[2][1] == "Ann" and lines[2][2] == "6 (Bags 5, Bank 1)" and lines[3][1] == "Warband")
assert(#Layout.TooltipLines(0, {}, {}, {}) == 0)
print("test_baglayout: ok")
