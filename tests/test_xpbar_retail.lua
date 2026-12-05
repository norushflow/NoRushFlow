-- Retail XP bar: values, rested bonus and the XP of finished quests.
local quests = {
    {header = true},
    {id = 11, done = true, xp = 300},
    {id = 12, done = false, xp = 500},
    {id = 13, done = true, xp = 450},
}
local level, capped = 12, false
local env = setmetatable({
    GetLocale = function() return "deDE" end,
    CreateFrame = function() return setmetatable({}, {__index = function() return function() end end}) end,
    UnitLevel = function() return level end,
    IsPlayerAtEffectiveMaxLevel = function() return capped end,
    GetMaxLevelForPlayerExpansion = function() return 90 end,
    UnitXP = function() return 4000 end,
    UnitXPMax = function() return 8000 end,
    GetXPExhaustion = function() return 1000 end,
    C_QuestLog = {
        GetNumQuestLogEntries = function() return #quests end,
        GetInfo = function(i) local q = quests[i] return {isHeader = q.header, questID = q.id} end,
        IsComplete = function(id) for _, q in ipairs(quests) do if q.id == id then return q.done end end end,
    },
    GetQuestLogRewardXP = function(id) for _, q in ipairs(quests) do if q.id == id then return q.xp end end end,
}, {__index = _G})
local loader
local nrf = {Register = function(target, component, load) assert(target == "Retail" and component == "UI") loader = load end}
local chunk = setfenv and setfenv(assert(loadfile("Retail/Modules/XPBar.lua")), env)
    or assert(loadfile("Retail/Modules/XPBar.lua", "t", env))
chunk("NoRushFlow", nrf)
local UI = {Style = {Color = {}}, Public = function() return true end}
loader("NoRushFlow", UI)
local XP = UI.XPBar
local state = XP.State()
assert(state.current == 4000 and state.maximum == 8000 and state.rested == 1000)
assert(state.quests == 750 and state.count == 2)
assert(XP.Summary(state):find("Stufe 12 · 50,0 %%"))
assert(XP.Details(state):find("Erholt %+12,5 %%") and XP.Details(state):find("Quests %(2%) %+9,4 %%"))
quests[4].xp = 4000
quests[4].id = 14
assert(XP.Details(XP.State()):find("→ Stufe 13"))
capped = true
assert(XP.State() == nil)
print("test_xpbar_retail: ok")
