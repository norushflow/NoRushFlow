-- The delve helper and the omnium window open where the quest panel does.
local NRF = {}
local project = {Register = function(_, _, fn) fn("NoRushFlow", NRF) end}
local chunk = assert(loadfile("Retail/Modules/Menu/Layout.lua"))
UIParent = {GetEffectiveScale = function() return 1 end}
QuestFrame = {IsForbidden = function() return false end, GetWidth = function() return 338 end, GetScale = function() return 1 end}
chunk("NoRushFlow", project)
local point
local panel = {GetEffectiveScale = function() return .5 end, ClearAllPoints = function() end,
    SetPoint = function(_, ...) point = {...} end}
NRF.PlaceAtQuest(panel)
assert(point[1] == "TOPRIGHT" and point[3] == "TOPRIGHT" and point[4] == -1176 and point[5] == -500, "scaled panel at the quest panel")
-- A dragged delve helper keeps its place.
point = nil
NRF.db, NRF.Tiefen = {}, {panel = panel, db = {position = {}}}
NRF.PlaceAutomatic()
assert(point == nil, "own position stays")
print("test_questspot: ok")
