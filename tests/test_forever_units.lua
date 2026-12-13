-- Real Forever module loaders with only the WoW frame and data surface stubbed.
local secret = {}
local function noop() end
local function widget()
    local frame = {scripts = {}, attributes = {}, alpha = 1, visible = true}
    function frame:SetScript(name, fn) self.scripts[name] = fn end
    function frame:SetAttribute(name, value) self.attributes[name] = value end
    function frame:SetSize(w, h) self.width, self.height = w, h end
    function frame:SetHeight(h) self.height = h end
    function frame:SetScale(scale) self.scale = scale end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:SetStatusBarColor(r,g,b,a) self.r, self.g, self.b, self.opacity = r,g,b,a end
    function frame:SetMinMaxValues(_,max) self.max=max end
    function frame:SetValue(value) self.value = value end
    function frame:SetAlpha(value) self.alpha = value end
    function frame:SetTimerDuration(duration, _, direction) self.timer, self.direction = duration, direction end
    function frame:SetFormattedText(format, ...) self.format, self.args = format, {...} end
    function frame:SetText(text) self.text = text end
    function frame:SetPoint(...) self.point = {...} end
    function frame:GetFrameLevel() return 1 end
    function frame:IsVisible() return self.visible end
    function frame:IsForbidden() return self.forbidden or false end
    function frame:GetEffectiveAlpha() return self.alpha end
    function frame:Show() self.visible = true end
    function frame:Hide() self.visible = false end
    function frame:EnableMouse(on) self.mouse = on end
    frame.CreateTexture, frame.GetStatusBarTexture, frame.CreateLine = widget, widget, widget
    return setmetatable(frame, {__index = function(_, k)
        if k:match("^Set") or k:match("^Register") or k == "ClearAllPoints" then return noop end
    end})
end
local selected, tooltip, plate = "nameplate1", {}, widget()
local combat, members, manual = false, 10
local duration = {GetRemainingDuration = function() return secret end}
local mode, frames, lastCreated = "cast", {}
local env = setmetatable({
    unpack = unpack or table.unpack,
    UIParent = widget(),
    InCombatLockdown = function() return combat end,
    GetNumGroupMembers = function() return members end,
    CreateFrame = function(_, name)
        lastCreated = widget()
        if name then frames[name] = lastCreated end
        return lastCreated
    end,
    UnitPower = function() return secret end,
    UnitPowerMax = function(unit) return unit == "player" and secret or 0 end,
    UnitPowerType = function() return 0,"MANA" end, MANA = "Mana",
    UnitHealth = function() return secret end, UnitHealthMax = function() return secret end,
    UnitHealthPercent = function() return secret end, CurveConstants = {ScaleTo100 = {}},
    C_CurveUtil = {CreateCurve = function()
        return {SetType = noop, AddPoint = function(self,x,y) self[#self+1]={x,y} end}
    end},
    UnitName = function(unit) return unit end, UnitLevel = function() return 5 end,
    UnitCanAttack = function(_,unit) return unit == "target" end,
    UnitIsFriend = function() return true end, UnitGroupRolesAssigned = function() return "HEALER" end,
    RegisterUnitWatch = noop, RegisterStateDriver = noop, MAX_BOSS_FRAMES = 1,
    UnitCastingInfo = function()
        if mode == "cast" then return "Cast", nil,nil,nil,nil,nil,nil,nil,nil,12 end
    end,
    UnitChannelInfo = function()
        if mode == "channel" then return "Channel", nil,nil,nil,nil,nil,nil,nil,false,nil,13 end
    end,
    UnitCastingDuration = function() return duration end, UnitChannelDuration = function() return duration end,
    Enum = {LuaCurveType = {Step = 1}, StatusBarTimerDirection = {ElapsedTime = 1, RemainingTime = 2},
        StatusBarInterpolation = {Immediate = 3}, TooltipDataLineType = {QuestTitle = 7, QuestObjective = 8}},
    C_Timer = {After = function(_, fn) fn() end},
    C_NamePlate = {GetNamePlateForUnit = function() return plate end},
    C_TooltipInfo = {GetUnit = function() return {lines = tooltip} end},
    UnitIsUnit = function(unit, target) return unit == selected and target == "target" end,
}, {__index = _G})
local Color = {success = {.5,1,1}, danger = {1,.5,.5}, gold = {.9,.8,.5}, text = {1,1,1}, muted = {.8,.8,.8},
    info = {.2,.2,1}, background = {0,0,0,1}}
local UI = {Style = {Color = Color, Font = noop, Border = noop}, Text = widget, StyleStatusBar = noop,
    Public = function(v) return v ~= secret end, CreateGroupDebuffs = function(f) f.debuffs = true end}
UI.Style.BarTexture = noop
function UI.Anchor(frame, key, point, x, y)
    assert(key == "raid")
    if manual then frame:SetPoint("CENTER", env.UIParent, "BOTTOMLEFT", manual.x, manual.y)
    else frame:SetPoint(point, env.UIParent, point, x, y) end
end
local settings = {}
local function loadModule(module)
    local file = "Forever/Modules/" .. module .. ".lua"
    local chunk = setfenv and setfenv(assert(loadfile(file)), env) or assert(loadfile(file,"t",env))
    chunk("NoRushFlow", {Register = function(flavor, component, loader)
        assert(flavor == "Forever" and component == "UI")
        loader("NoRushFlow", UI, {account = {ui = settings}})
    end})
end

loadModule("UnitFrames/Units")
UI.CreateUnits()
assert(UI.player.width == 300 and UI.player.height == 46)
assert(UI.player.health.height == 12 and UI.player.power.height == 4 and UI.player.health.value == secret)
assert(UI.player.powerText.args[1] == secret and UI.target.powerText.text == "" and UI.target.power.alpha == 0)
assert(UI.player.percentLow.args[1] == secret and UI.player.percentLow.alpha == secret)
assert(UI.player.percentLow.format == "! %.0f%%" and UI.target.percentLow.format == "%.0f%%")
assert(UI.player.health.r == Color.success[1] and UI.target.health.r == Color.danger[1])
env.UnitExists = function() return true end
env.UnitClass = function() return "Mage","MAGE" end
env.UnitIsPlayer = function() return true end
env.RAID_CLASS_COLORS = {MAGE={r=.23,g=.8,b=1},ROGUE={r=1,g=.96,b=.4}}
UI.SetUnitFrameStyle("class")
assert(settings.unitFrameStyle=="class" and UI.player.health.r==.23 and UI.raid[1].health.r==.23)
assert(UI.target.health.r==Color.danger[1])
UI.SetUnitFrameStyle("dark")
assert(UI.player.health.r==.22 and UI.player.health.flowAccent.visible)
assert(UI.target.health.r==Color.danger[1] and not UI.target.health.flowAccent)
UI.SetUnitFrameStyle("flow")
assert(not UI.player.health.flowAccent.visible and UI.player.health.r==Color.success[1])
env.UnitCanAttack = function() return false end
UI.target.scripts.OnEvent(UI.target, "UNIT_FACTION")
assert(UI.target.health.r == Color.success[1] and UI.target.level.text == "+ 5")
local party = frames.Foreverbuddyui_party1Group
assert(party.auraStrip.debuffs and party.attributes.type1 == "target" and party.attributes.type2 == "togglemenu")
assert(party.role.text == "+" and party.health.height == 8 and UI.raid[40].debuffs)

assert(UI.group.width==436 and party.width==84 and party.height==56 and not party.power)
assert(party.partyTints.warn.alpha==secret and party.auraStrip.unit=="party1")
assert(party.partyTints.high.value==secret and party.partyTints.low.max==secret)
assert(party.partyTints.low.height==46 and party.partyTints.low.width==party.health.width)
assert(not UI.raid[1].partyTints and not UI.player.partyTints)
local hp,maximum,percent=env.UnitHealth,env.UnitHealthMax,env.UnitHealthPercent
env.UnitHealthMax=function() return 200 end
env.UnitHealthPercent=function(unit,_,curve)
    if curve==env.CurveConstants.ScaleTo100 then return env.UnitHealth(unit)/2 end
    for i=#curve,1,-1 do
        if env.UnitHealth(unit)/200>=curve[i][1] then return curve[i][2] end
    end
end
UI.SetUnitFrameStyle("class")
combat=true
for _,sample in ipairs({{100,"high"},{60,"high"},{59,"warn"},{41,"warn"},{40,"low"},{0,"low"},{85,"high"}}) do
    env.UnitHealth=function() return sample[1]*2 end
    party.scripts.OnEvent(party,"UNIT_HEALTH")
    assert(party.health.r==.23 and party.health.value==sample[1]*2)
    for k,tint in pairs(party.partyTints) do
        assert(tint.alpha==(k==sample[2] and 1 or 0) and tint.value==party.health.value and tint.max==200)
    end
end
combat=false
env.UnitHealth,env.UnitHealthMax,env.UnitHealthPercent=hp,maximum,percent
assert(frames.Foreverbuddyui_playerGroup.point[4]==352)
loadModule("UnitFrames/RaidTest")
UI.RaidTest("5")
assert(UI.partyPreview.visible and #UI.partyPreview.cells==5 and not UI.raidPreview)
assert(UI.partyPreview.cells[3].health.value==54 and UI.partyPreview.cells[3].point[4]==176)
UI.SetUnitFrameStyle("class")
local cells=UI.partyPreview.cells
assert(cells[2].health.r==.23 and cells[3].health.g==.96)
assert(cells[3].partyTints.warn.alpha==1 and cells[3].partyTints.warn.r==Color.gold[1])
assert(cells[5].partyTints.low.alpha==1 and cells[5].partyTints.low.g==Color.danger[2])
assert(cells[5].partyTints.low.value==32 and cells[5].health.value==32)
UI.SetUnitFrameStyle("flow")
UI.RaidTest("off")
assert(not UI.partyPreview.visible)
for _, size in ipairs({{1366,768}, {1920,1080}, {2560,1440}, {3440,1440}}) do
    env.UIParent:SetSize(size[1],size[2])
    for _, count in ipairs({10,20,40}) do
        members = count
        UI.PositionRaid(true)
        local anchor, scale = UI.raidAnchor, UI.raidSlotScale
        assert(anchor.point[1] == "TOPLEFT" and anchor.point[4] > 0 and anchor.point[5] <= -216)
        assert(-anchor.point[5] + anchor.height <= size[2]*.8 + .001)
        assert(anchor.width == (4*59+56)*scale and anchor.height == (7*60+58)*scale)
        UI.RaidTest(tostring(count))
        assert(UI.raidPreview.width == anchor.width and UI.raidPreview.height == anchor.height)
        for i = 1,40 do
            local slot, preview = UI.raid[i], UI.raidPreview.cells[i]
            assert(slot.scale == scale and preview.scale == scale and preview.visible == (i <= count))
            assert(slot.point[4] == ((i-1)%5)*59 and slot.point[5] == -math.floor((i-1)/5)*60)
            assert(preview.point[4] == slot.point[4] and preview.point[5] == slot.point[5])
        end
        local previous = anchor.point
        combat, members = true, 40
        UI.PositionRaid(true)
        assert(anchor.point == previous and UI.raid[40].scale == scale)
        combat = false
    end
end
manual = {x=220, y=490}
UI.PositionRaid(true)
UI.RaidTest("10")
assert(UI.raidAnchor.point[1] == "CENTER" and UI.raidAnchor.point[4] == 220 and UI.raidPreview.point[5] == 490)
UI.raidPreview.scripts.OnEvent(UI.raidPreview, "PLAYER_REGEN_DISABLED")
assert(not UI.raidPreview.visible)

loadModule("Castbars")
local cast = UI.CreateCastBar(env.UIParent, "player", 296, 22)
assert(cast.visible and cast.fill.height == 5 and cast.fill.timer == duration and cast.fill.direction == 1)
assert(cast.timeText.args[1] == secret)
mode = "channel"
cast.Refresh()
assert(cast.fill.direction == 2 and cast.fill.r == Color.success[1])
duration.GetRemainingDuration = nil
cast.scripts.OnUpdate(cast, .1)
assert(cast.visible and cast.timeText.text == "" and not cast.scripts.OnUpdate)
mode = "idle"
cast.Refresh()
assert(not cast.visible and not cast.scripts.OnUpdate)

local mini=UI.CreateCastBar(plate,"nameplate1",270,23,true)
assert(not mini.visible and not mini.scripts.OnEvent)
mode="cast"
mini.Refresh()
assert(mini.visible and mini.width==270 and mini.fill.height==4 and mini.label.text=="Cast")
local normal=env.UnitCastingInfo
for _,locked in ipairs({true,secret}) do
    env.UnitCastingInfo=function() return "Protected",nil,nil,nil,nil,nil,nil,locked,nil,12 end
    mini.Refresh()
    assert(not mini.visible)
end
env.UnitCastingInfo=normal
mode="channel"
mini.Refresh()
assert(mini.visible and mini.fill.direction==2)
mode="idle"
mini.Refresh()
assert(not mini.visible)
loadModule("NameplateQuestProgress")
local changes = 0
UI.OnTargetQuestProgressChanged = function() changes = changes + 1 end
env.GameTooltip=widget()
env._G=env
UI.CreateNameplateQuestProgress()
local scanner=frames.NoRushFlowPlateScan
scanner.ClearLines=noop
scanner.NumLines=function() return 0 end
local function fire(...) UI.nameplateQuestProgressFrame.scripts.OnEvent(nil, ...) end
tooltip = {{type = 8, questID = 33, objectiveIndex = 2, numFulfilled = 3, numRequired = 7}}
fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
assert(changes == 0)
fire("NAME_PLATE_UNIT_ADDED", selected)
assert(changes == 1 and not UI.HasTargetQuestProgress(33, 2))
assert(UI.nameplateQuestProgressIndicators[selected].text.text == "3 / 7")
changes = 0
combat = true
fire("PLAYER_REGEN_DISABLED")
local marker = lastCreated
assert(UI.nameplateQuestProgressIndicators[selected] == marker)
env.C_QuestLog={GetQuestObjectives=function() return {{},{numFulfilled=4,numRequired=7}} end}
tooltip[1].numFulfilled,tooltip[1].numRequired=nil,nil
fire("QUEST_WATCH_UPDATE")
assert(marker.text.text=="4 / 7" and UI.HasTargetQuestProgress(33,2))
env.C_QuestLog=nil
tooltip[1].numFulfilled,tooltip[1].numRequired=3,7
fire("QUEST_WATCH_UPDATE")
assert(changes==3)
assert(marker.mouse == false and marker.text.text == "3 / 7" and UI.HasTargetQuestProgress(33, 2))
assert(not UI.HasTargetQuestProgress(33, 1) and not UI.HasTargetQuestProgress(34, 2))
fire("QUEST_LOG_UPDATE")
assert(changes == 3)
plate.alpha = 0
assert(not UI.HasTargetQuestProgress(33, 2))
plate.alpha = 1
tooltip = {{type = 7, questID = 33}, {type = 8, leftText = "Wolf 4/7"}}
env.GetNumQuestLogEntries = function() return 1 end
env.GetQuestLogTitle = function() return "Quest", nil, nil, false, nil, nil, nil, 33 end
env.GetNumQuestLeaderBoards = function() return 2 end
env.GetQuestLogLeaderBoard = function(i) return i == 2 and "Wolf 4/7" or "Other 0/1" end
fire("QUEST_WATCH_UPDATE")
assert(changes == 4 and UI.HasTargetQuestProgress(33, 2))
tooltip[2].objectiveIndex = secret
fire("QUEST_WATCH_UPDATE")
assert(not marker.visible and not UI.HasTargetQuestProgress(33, 2))
tooltip[2].objectiveIndex = nil
env.GetQuestLogLeaderBoard = function() return "Wolf 4/7" end
fire("QUEST_WATCH_UPDATE")
assert(not UI.HasTargetQuestProgress(33, 2))
tooltip[2].leftText = secret
fire("QUEST_WATCH_UPDATE")
assert(not marker.visible)
tooltip[2].leftText = "Wolf 7 / 7"
fire("QUEST_WATCH_UPDATE")
assert(not marker.visible)
tooltip[2].leftText, tooltip[2].objectiveIndex = "Wolf 5 / 7", 2
fire("QUEST_WATCH_UPDATE")
assert(UI.HasTargetQuestProgress(33, 2))
selected = nil
fire("PLAYER_TARGET_CHANGED")
assert(not marker.visible and not UI.HasTargetQuestProgress(33, 2))
selected = "nameplate2"
fire("PLAYER_TARGET_CHANGED")
assert(UI.HasTargetQuestProgress(33, 2))
combat = false
fire("PLAYER_REGEN_ENABLED")
assert(marker.visible and not UI.HasTargetQuestProgress(33, 2))
combat = true
fire("PLAYER_REGEN_DISABLED")
assert(UI.HasTargetQuestProgress(33, 2))
-- Forever item drop: the unit's name is unrelated to the item.
tooltip={{type=0,leftText="Defias Rogue Wizard"},{type=0,leftText="|cffffff00Red Linen Goods|r"},
    {type=0,leftText="- 5/6 Red Linen Bandana"}}
env.C_QuestLog={
    GetNumQuestLogEntries=function() return 1 end,
    GetInfo=function() return {title="Red Linen Goods",questID=83} end,
    GetQuestObjectives=function() return {{text="Red Linen Bandana: 5/6",numFulfilled=5,numRequired=6}} end,
}
fire("QUEST_WATCH_UPDATE")
assert(marker.visible and marker.text.text=="5 / 6" and UI.HasTargetQuestProgress(83,1))
tooltip[2].leftText="Different quest"
fire("QUEST_LOG_UPDATE")
assert(not marker.visible)
tooltip[2].leftText="Red Linen Goods"
env.C_QuestLog.GetQuestObjectives=function() return {{text="Red Linen Bandana: 6/6",finished=true}} end
fire("QUEST_LOG_UPDATE")
assert(not marker.visible)
env.C_QuestLog=nil
env.GetQuestLogTitle=function() return "Red Linen Goods",nil,nil,false,nil,nil,nil,83 end
env.GetNumQuestLeaderBoards=function() return 1 end
env.GetQuestLogLeaderBoard=function() return "Red Linen Bandana: 5/6" end
fire("QUEST_LOG_UPDATE")
assert(marker.visible and marker.text.text=="5 / 6" and UI.HasTargetQuestProgress(83,1))
env.C_TooltipInfo=nil
scanner.NumLines=function() return 2 end
env.NoRushFlowPlateScanTextLeft1={GetText=function() return "Red Linen Goods" end}
env.NoRushFlowPlateScanTextLeft2={GetText=function() return "- 5/6 Red Linen Bandana" end}
fire("QUEST_LOG_UPDATE")
assert(marker.visible and marker.text.text=="5 / 6" and not scanner.visible)
assert(env.GameTooltip.visible)
fire("NAME_PLATE_UNIT_REMOVED", selected)
assert(not marker.visible and not UI.HasTargetQuestProgress(33, 2))
assert(not next(UI.nameplateQuestProgressIndicators))
combat,selected = false,nil
local hovered,token
env.UnitIsUnit=function(unit,key)
    return (key=="mouseover" and unit==hovered) or (key=="target" and unit==selected)
end
env.C_TooltipInfo={GetUnit=function(key)
    token=key
    return {lines={{type=8,leftText=key=="mouseover" and "0/8 Kobold Geomancer slain" or "3/8 Kobold Geomancer slain"}}}
end}
hovered="nameplate1"
fire("UPDATE_MOUSEOVER_UNIT")
assert(marker.visible and token=="mouseover" and marker.text.text=="0 / 8")
hovered=nil
marker.scripts.OnUpdate(marker,.11)
assert(not marker.visible and not marker.scripts.OnUpdate)
selected="nameplate1"
fire("PLAYER_TARGET_CHANGED")
assert(marker.visible and token=="target" and marker.text.text=="3 / 8")
combat=true
fire("PLAYER_REGEN_DISABLED")
assert(marker.visible and marker.text.text=="3 / 8")
print("Forever: unit rows, group buttons, raid preview and joins, cast timers and single target quest progress OK")
