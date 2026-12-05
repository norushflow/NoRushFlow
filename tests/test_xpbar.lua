-- Forever XP bar: values, rested bonus and the XP of finished quests.
local selected, selects = 2, 0
local quests = {
    {title = "Kopf", header = true},
    {title = "A", complete = 1, id = 11, xp = 300},
    {title = "B", complete = nil, id = 12, xp = 500},
    {title = "C", complete = 1, id = 13, xp = 450},
}
local level = 12
local env = setmetatable({
    GetLocale = function() return "deDE" end,
    CreateFrame = function() return setmetatable({}, {__index = function() return function() end end}) end,
    UnitLevel = function() return level end,
    GetMaxPlayerLevel = function() return 60 end,
    UnitXP = function() return 4000 end,
    UnitXPMax = function() return 8000 end,
    GetXPExhaustion = function() return 1000 end,
    GetNumQuestLogEntries = function() return #quests end,
    GetQuestLogTitle = function(i) local q = quests[i] return q.title, 10, nil, q.header, nil, q.complete, nil, q.id end,
    GetQuestLogSelection = function() return selected end,
    SelectQuestLogEntry = function(i) selected = i selects = selects + 1 end,
    GetQuestLogRewardXP = function() return quests[selected].xp end,
}, {__index = _G})
local loader
local nrf = {Register = function(target, component, load) assert(target == "Forever" and component == "UI") loader = load end}
local chunk = setfenv and setfenv(assert(loadfile("Forever/Modules/XPBar.lua")), env)
    or assert(loadfile("Forever/Modules/XPBar.lua", "t", env))
chunk("NoRushFlow", nrf)
local UI = {Style = {Color = {}}, Public = function() return true end}
loader("NoRushFlow", UI)
local XP = UI.XPBar

local state = XP.State()
assert(state.current == 4000 and state.maximum == 8000 and state.rested == 1000)
assert(state.quests == 750 and state.count == 2)
assert(selected == 2) -- the player's selection is restored
-- Unchanged finished quests: no second scan.
local before = selects
XP.State()
assert(selects == before)
local summary = XP.Summary(state)
assert(summary:find("Stufe 12 · 50,0 %%") and summary:find("Erholt %+12,5 %%") and summary:find("Quests %(2%) %+9,4 %%"))
-- Enough for the next level.
quests[4].xp = 4000
quests[4].id = 14
state = XP.State()
assert(XP.Summary(state):find("→ Stufe 13"))
-- Level cap: no bar.
level = 60
assert(XP.State() == nil)
print("test_xpbar: ok")
