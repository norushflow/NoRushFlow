-- Character overview model: guards, time format, filters, sorting, class statistics.
time = os.time
local project = {}
assert(loadfile("Shared/Modules/CharactersModel.lua"))("NoRushFlow", project)
local M = assert(project.CharactersModel)

assert(M.SafeNum("12") == 12 and M.SafeNum(nil) == 0 and M.SafeNum("x") == 0)
assert(M.SafeStr("") == "—" and M.SafeStr(nil) == "—" and M.SafeStr("a") == "a")
assert(M.Round1(1.25) == 1.3 and M.Round1(2.04) == 2)
assert(M.SecToDH(0) == "—" and M.SecToDH(90000) == "1d 1h")
assert(M.SecToDHM(90061) == "1d 1h 1m")

-- Secret values are neutralised instead of compared.
local secret = {}
issecretvalue = function(v) return v == secret end
assert(M.SafeNum(secret) == 0 and M.SafeStr(secret) == "—")
issecretvalue = nil

local state = {key = "level", asc = false}
M.ToggleSort(state, "level"); assert(state.asc == true)
M.ToggleSort(state, "name"); assert(state.key == "name" and state.asc == false)

local a = {name = "Ann", realm = "R1", class = "MAGE", faction = "Alliance", prof1_name = "Mining", level = 60, playtime_sec = 100, restxp_pct = 10}
local b = {name = "Bob", realm = "R1", class = "WARRIOR", faction = "Horde", prof2_name = "Mining", level = 60, playtime_sec = 300, restxp_pct = 50}
local c = {name = "Cy", realm = "R0", class = "MAGE", faction = "Horde", level = 20, playtime_sec = 50, restxp_pct = 0}
local broken = {name = "NoRealm"}
local chars = {x = a, y = b, z = c, w = broken}

assert(M.MatchesFilters(a, {class = "MAGE"}) and not M.MatchesFilters(b, {class = "MAGE"}))
assert(M.MatchesFilters(b, {prof = "Mining"}) and not M.MatchesFilters(c, {prof = "Mining"}))
assert(M.MatchesFilters(c, {faction = "Horde"}) and not M.MatchesFilters(a, {faction = "Horde"}))

local function names(list) local t = {} for i, v in ipairs(list) do t[i] = v.name end return table.concat(t, ",") end
local value = function(ch, key) return ch[key] end
-- Level descending, ties by realm then name.
assert(names(M.BuildSortedList(chars, {}, {key = "level", asc = false}, {value = value})) == "Ann,Bob,Cy")
assert(names(M.BuildSortedList(chars, {}, {key = "level", asc = true}, {value = value})) == "Cy,Ann,Bob")
assert(names(M.BuildSortedList(chars, {}, {key = "name", asc = true}, {value = value})) == "Ann,Bob,Cy")
assert(names(M.BuildSortedList(chars, {class = "MAGE"}, {key = "playtime_sec", asc = false}, {value = value})) == "Ann,Cy")
-- Rested XP from the client estimate drives the sort, a missing value sorts last when descending.
local rested = {[a] = 5, [b] = nil, [c] = 40}
local list, values = M.BuildSortedList(chars, {}, {key = "restxp_pct", asc = false},
    {value = value, rested = function(ch) return rested[ch] end, now = 1})
assert(names(list) == "Cy,Ann,Bob" and values[c] == 40 and values[b] == nil)

local stats = M.ClassStats(chars)
assert(stats[1].class == "WARRIOR" and stats[1].time == 300 and stats[2].class == "MAGE" and stats[2].time == 150)
-- Item level: average first, then paper doll, then the slot average; secret or zero values are skipped.
issecretvalue = function(v) return v == secret end
assert(M.ItemLevel({average = function() return 612.4 end}) == 612)
assert(M.ItemLevel({average = function() return secret end, paperdoll = function() return 600 end}) == 600)
assert(M.ItemLevel({average = function() return 0 end, paperdoll = function() return nil end,
    slots = function() return {600, 610, secret, 0} end}) == 605)
assert(M.ItemLevel({average = function() error("boom") end}) == nil)
assert(M.ItemLevel({average = function() return 0 end}) == nil)
issecretvalue = nil
print("test_characters_model: ok")
