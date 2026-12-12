local _, Project = ...
-- Bag store: snapshots of item locations (bags, bank, reagent bank, warband bank, guild bank) per
-- character, kept in NoRushFlowDB. No WoW frames and no game calls: the game side hands in
-- snapshots (see Source below), so the queries run in plain Lua tests. This replaces what
-- Syndicator provided: item counts across characters and locations, and the stored contents.
local Store = {}
Project.BagStore = Store
Store.__index = Store

-- Location keys. "bags" is the backpack plus carried bags, "bank" the character bank (bank tab
-- bags on Retail), "warband" the account-wide warband bank, "guild:<name>" one guild bank.
Store.LOCATIONS = {"bags", "bank", "reagents", "warband", "mail", "equipped", "guild"}

local function isSecret(value) return issecretvalue and issecretvalue(value) end

local function number(value)
    if isSecret(value) then return nil end
    value = tonumber(value)
    return value
end

-- One compact record per filled slot: {id, count, quality, link, bag, isQuest, opens}. Anything unreadable (secret
-- values, missing id) is dropped instead of stored.
local function clean(entry)
    if type(entry) ~= "table" then return nil end
    local id, count = number(entry.id), number(entry.count)
    if not id or id <= 0 then return nil end
    local quality = number(entry.quality)
    local link = entry.link
    if isSecret(link) or type(link) ~= "string" then link = nil end
    local bag = number(entry.bag)
    return {id = id, count = (count and count > 0) and count or 1, quality = quality, link = link,
        bag = bag, isQuest = entry.isQuest == true or nil, opens = entry.opens == true or nil}
end

function Store.Key(name, realm)
    if type(name) ~= "string" or name == "" then return nil end
    return name .. "-" .. ((type(realm) == "string" and realm ~= "") and realm or "?")
end

-- db: the table that persists (account.bags). source: optional adapter, see Store:Scan.
function Store.New(db, source)
    db.chars = type(db.chars) == "table" and db.chars or {}
    db.shared = type(db.shared) == "table" and db.shared or {}
    return setmetatable({db = db, source = source}, Store)
end

local function record(self, key)
    local rec = self.db.chars[key]
    if not rec then
        rec = {locations = {}}
        self.db.chars[key] = rec
    end
    rec.locations = type(rec.locations) == "table" and rec.locations or {}
    return rec
end

-- Sets the character's identity (class, faction, money) shown in the character view.
function Store:SetCharacter(key, info)
    if not key then return end
    local rec = record(self, key)
    info = info or {}
    rec.name, rec.realm, rec.class = info.name or rec.name, info.realm or rec.realm, info.class or rec.class
    rec.faction = info.faction or rec.faction
    rec.money = number(info.money) or rec.money
    rec.seen = number(info.seen) or rec.seen
end

-- Replaces one location of a character. items: list of {id, count, quality, link, slot}; slot
-- (a running index of the whole location) is kept so the layout can show the real order.
function Store:Snapshot(key, location, items, size)
    if not key or type(location) ~= "string" then return false end
    local rec = record(self, key)
    local slots = {}
    for i, entry in ipairs(items or {}) do
        local item = clean(entry)
        if item then
            item.slot = number(entry.slot) or i
            slots[#slots + 1] = item
        end
    end
    rec.locations[location] = {items = slots, size = number(size) or #slots}
    return true
end

-- Account-wide locations (warband bank) are stored once, not per character.
function Store:SnapshotShared(location, items, size)
    local slots = {}
    for i, entry in ipairs(items or {}) do
        local item = clean(entry)
        if item then
            item.slot = number(entry.slot) or i
            slots[#slots + 1] = item
        end
    end
    self.db.shared[location] = {items = slots, size = number(size) or #slots}
    return true
end

-- Reads one location through the source adapter and stores it. The adapter is the only part
-- that touches the game: source.Scan(location) returns items, size (nil when the location is
-- not readable right now, for example a closed bank).
function Store:Scan(key, location)
    local source = self.source
    if not (source and source.Scan) then return false end
    local items, size = source.Scan(location)
    if not items then return false end
    if source.IsShared and source.IsShared(location) then return self:SnapshotShared(location, items, size) end
    return self:Snapshot(key, location, items, size)
end

function Store:Remove(key)
    self.db.chars[key] = nil
end

-- Sorted list of {key, name, realm, class, faction, money}.
function Store:Characters()
    local list = {}
    for key, rec in pairs(self.db.chars) do
        list[#list + 1] = {key = key, name = rec.name, realm = rec.realm, class = rec.class,
            faction = rec.faction, money = rec.money or 0, seen = rec.seen}
    end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

-- Gold overview of the whole account (pure, for the tooltip of the gold display): every stored character
-- with its gold, the current one with the live amount, richest first, plus the sum. `age` is the number
-- of whole days since the character was last seen (nil for the current one or without data); entries
-- older than `staleDays` (default 14) are flagged so the display can say the number may be outdated.
function Store.GoldSummary(list, currentKey, now, liveMoney, staleDays)
    staleDays = number(staleDays) or 14
    local entries, total, seenCurrent = {}, 0, false
    for _, c in ipairs(type(list) == "table" and list or {}) do
        local money = number(c.money) or 0
        local current = c.key ~= nil and c.key == currentKey
        if current then
            seenCurrent = true
            if number(liveMoney) then money = liveMoney end
        end
        local age
        if not current and number(c.seen) and number(now) and now >= c.seen then
            age = math.floor((now - c.seen) / 86400)
        end
        entries[#entries + 1] = {key = c.key, name = c.name or c.key, realm = c.realm, class = c.class,
            money = money, current = current, age = age, stale = age ~= nil and age >= staleDays}
        total = total + money
    end
    if not seenCurrent and currentKey and number(liveMoney) then
        entries[#entries + 1] = {key = currentKey, name = currentKey, money = liveMoney, current = true, stale = false}
        total = total + liveMoney
    end
    table.sort(entries, function(a, b)
        if a.money ~= b.money then return a.money > b.money end
        return tostring(a.name) < tostring(b.name)
    end)
    return {entries = entries, total = total}
end

-- Items of one location; nil if never stored. key is ignored for shared locations.
function Store:Items(key, location)
    local shared = self.db.shared[location]
    if shared then return shared.items, shared.size end
    local rec = self.db.chars[key]
    local loc = rec and rec.locations[location]
    if loc then return loc.items, loc.size end
    return nil
end

-- Count of an item over everything stored. Returns total, and a list of
-- {key, location, count} (key nil for shared locations) sorted by character, then location.
-- opts.exclude = {key=, location=} leaves out the place the player is looking at right now.
function Store:Count(itemID, opts)
    local total, parts = 0, {}
    local exclude = opts and opts.exclude
    local function add(key, location, items)
        local sum = 0
        for _, item in ipairs(items) do
            if item.id == itemID then sum = sum + item.count end
        end
        if sum > 0 and not (exclude and exclude.key == key and exclude.location == location) then
            total = total + sum
            parts[#parts + 1] = {key = key, location = location, count = sum}
        end
    end
    for key, rec in pairs(self.db.chars) do
        for location, loc in pairs(rec.locations) do add(key, location, loc.items) end
    end
    for location, loc in pairs(self.db.shared) do add(nil, location, loc.items) end
    table.sort(parts, function(a, b)
        if (a.key or "") ~= (b.key or "") then return (a.key or "") < (b.key or "") end
        return a.location < b.location
    end)
    return total, parts
end

-- Items of a character across all its locations (for the character view): list of
-- {id, count, quality, link, location}, merged by id and location.
function Store:CharacterItems(key)
    local rec = self.db.chars[key]
    local out = {}
    if not rec then return out end
    local names = {}
    for location in pairs(rec.locations) do names[#names + 1] = location end
    table.sort(names)
    for _, location in ipairs(names) do
        local merged, order = {}, {}
        for _, item in ipairs(rec.locations[location].items) do
            local entry = merged[item.id]
            if entry then
                entry.count = entry.count + item.count
            else
                entry = {id = item.id, count = item.count, quality = item.quality, link = item.link, location = location}
                merged[item.id] = entry
                order[#order + 1] = entry
            end
        end
        for _, entry in ipairs(order) do out[#out + 1] = entry end
    end
    return out
end

-- Free and total slots of a location, for the "free slots" display.
function Store:Slots(key, location)
    local items, size = self:Items(key, location)
    if not items then return nil end
    return math.max((size or #items) - #items, 0), size or #items
end
