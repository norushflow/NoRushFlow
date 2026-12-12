local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
local Color = Style.Color
-- XP bar in the style of the swing timers: a slim line at the place of Blizzard's status bar
-- (Edit Mode keeps positioning it). Gold is the current XP, blue the rested bonus and green how
-- far the finished quests in the log carry. A short line below names the values.
local XP = {}
UI.XPBar = XP

local SEGMENTS, LINE = 20, 4
local GOLD, AMBER = Color.gold or {1, .82, .44}, {.93, .66, .32}
local RESTED, QUESTS = Color.info or {.55, .80, .94}, Color.success or {.51, .84, .44}
local de = GetLocale() == "deDE"
local COMMA = {deDE = true, frFR = true, esES = true, itIT = true, ptBR = true, ruRU = true}
local function tr(german, english) return de and german or NRF.Inline(german, english) end

local function number(value) return UI.Public(value) and type(value) == "number" and value or nil end
local function percent(value, maximum) return maximum > 0 and value / maximum * 100 or 0 end
local function format(value)
    local text = string.format("%.1f", value)
    return COMMA[GetLocale()] and text:gsub("%.", ",") or text
end
local function hex(color) return string.format("%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255) end

-- Finished quests: the XP of every complete quest in the log. Reading the reward needs the
-- quest selected, so the scan restores the player's selection and only runs when the set of
-- finished quests changes.
local questCache = {key = nil, xp = 0, count = 0}
function XP.FinishedQuests()
    local entries = number(GetNumQuestLogEntries and GetNumQuestLogEntries())
    if not entries then return 0, 0 end
    local finished = {}
    for index = 1, entries do
        local _, _, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(index)
        if not isHeader and (isComplete == 1 or isComplete == true) and number(questID) then
            finished[#finished + 1] = {index = index, id = questID}
        end
    end
    local ids = {}
    for i, quest in ipairs(finished) do ids[i] = quest.id end
    local key = table.concat(ids, ",") .. "|" .. tostring(UnitLevel("player"))
    if key == questCache.key then return questCache.xp, questCache.count end
    local total = 0
    if #finished > 0 and GetQuestLogRewardXP then
        local selected = GetQuestLogSelection and GetQuestLogSelection()
        for _, quest in ipairs(finished) do
            if SelectQuestLogEntry then SelectQuestLogEntry(quest.index) end
            local ok, reward = pcall(GetQuestLogRewardXP, quest.id)
            total = total + (ok and number(reward) or 0)
        end
        if SelectQuestLogEntry and selected then SelectQuestLogEntry(selected) end
    end
    questCache.key, questCache.xp, questCache.count = key, total, #finished
    return total, #finished
end

-- Current values, or nil at the level cap.
function XP.State()
    local level = number(UnitLevel("player"))
    local cap = number(GetMaxPlayerLevel and GetMaxPlayerLevel())
    if not level or (cap and level >= cap) or (IsXPUserDisabled and IsXPUserDisabled()) then return end
    local current, maximum = number(UnitXP("player")), number(UnitXPMax("player"))
    if not current or not maximum or maximum <= 0 then return end
    local rested = number(GetXPExhaustion and GetXPExhaustion()) or 0
    local quests, count = XP.FinishedQuests()
    return {level = level, current = current, maximum = maximum, rested = rested, quests = quests, count = count}
end

function XP.Summary(state)
    local parts = {string.format("%s %d · %s %%", tr("Stufe", "Level"), state.level,
        format(percent(state.current, state.maximum)))}
    if state.rested > 0 then
        parts[#parts + 1] = string.format("|cff%s%s +%s %%|r", hex(RESTED), tr("Erholt", "Rested"),
            format(percent(state.rested, state.maximum)))
    end
    if state.quests > 0 then
        local text = string.format("|cff%s%s (%d) +%s %%", hex(QUESTS), tr("Quests", "Quests"), state.count,
            format(percent(state.quests, state.maximum)))
        if state.current + state.quests >= state.maximum then
            text = text .. " → " .. tr("Stufe ", "level ") .. (state.level + 1)
        end
        parts[#parts + 1] = text .. "|r"
    end
    return table.concat(parts, "   ·   ")
end

local frame
local function container() return _G.MainStatusTrackingBarContainer end

-- Blizzard's main status bar and its bars. Blizzard resets their alpha when bars change, so each
-- one keeps alpha 0 while ours is shown.
local muted = setmetatable({}, {__mode = "k"})
local function blizzardFrames()
    local list, seen = {}, {}
    local function add(object)
        if object and not seen[object] and object.SetAlpha then seen[object] = true; list[#list + 1] = object end
    end
    local main = container()
    local manager = _G.StatusTrackingBarManager
    if not main and manager and type(manager.barContainers) == "table" then main = manager.barContainers[1] end
    add(main)
    for _, bar in pairs(main and type(main.bars) == "table" and main.bars or {}) do add(bar) end
    return list
end
local function muteBlizzard(hide)
    for _, object in ipairs(blizzardFrames()) do
        if not muted[object] then
            muted[object] = true
            local busy
            hooksecurefunc(object, "SetAlpha", function(self)
                if busy or not (frame and frame:IsShown()) then return end
                busy = true; self:SetAlpha(0); busy = false
            end)
        end
        object:SetAlpha(hide and 0 or 1)
    end
end

local function bar(parent, color, alpha, level)
    local status = CreateFrame("StatusBar", nil, parent)
    status:SetAllPoints(parent)
    status:SetFrameLevel(parent:GetFrameLevel() + level)
    status:SetStatusBarTexture(Style.WHITE)
    status:SetStatusBarColor(color[1], color[2], color[3], alpha)
    status:SetMinMaxValues(0, 1)
    status:SetValue(0)
    return status
end

local function create()
    if frame then return frame end
    frame = CreateFrame("Frame", "NoRushFlowXPBar", UIParent)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)
    frame:SetHeight(LINE + 5)
    frame:EnableMouse(true)
    local line = CreateFrame("Frame", nil, frame)
    line:SetPoint("TOPLEFT", 0, -2)
    line:SetPoint("TOPRIGHT", 0, -2)
    line:SetHeight(LINE)
    frame.line = line
    local track = line:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(line)
    track:SetColorTexture(0, 0, 0, .55)
    frame.quests = bar(line, QUESTS, .55, 1)
    frame.rested = bar(line, RESTED, .45, 2)
    frame.xp = bar(line, GOLD, 1, 3)
    -- Gold with a warm amber end, like the HUD accents.
    local fill = frame.xp:GetStatusBarTexture()
    if fill.SetGradient and CreateColor then
        fill:SetGradient("HORIZONTAL", CreateColor(AMBER[1], AMBER[2], AMBER[3], 1), CreateColor(GOLD[1], GOLD[2], GOLD[3], 1))
    end
    local top = CreateFrame("Frame", nil, line)
    top:SetAllPoints(line)
    top:SetFrameLevel(line:GetFrameLevel() + 5)
    local sheen = top:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT")
    sheen:SetPoint("TOPRIGHT")
    sheen:SetHeight(1)
    sheen:SetColorTexture(1, 1, 1, .12)
    frame.ticks = {}
    for i = 1, SEGMENTS - 1 do
        local tick = top:CreateTexture(nil, "OVERLAY")
        tick:SetColorTexture(0, 0, 0, .55)
        tick:SetWidth(1)
        frame.ticks[i] = tick
    end
    frame.spark = top:CreateTexture(nil, "OVERLAY", nil, 2)
    frame.spark:SetColorTexture(1, .95, .80, .9)
    frame.spark:SetSize(2, LINE + 4)
    frame.text = Style.Text(frame, "small", Color.text)
    frame.text:SetPoint("TOP", line, "BOTTOM", 0, -3)
    frame.text:Hide()
    frame:SetScript("OnHide", function(self) self.text:Hide() end)
    frame:SetScript("OnSizeChanged", function() XP.Update() end)
    frame:SetScript("OnEnter", function(self)
        local state = self.state
        if not state then return end
        self.text:Show()
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText(tr("Erfahrung", "Experience"), GOLD[1], GOLD[2], GOLD[3])
        GameTooltip:AddDoubleLine(tr("Aktuell", "Current"), string.format("%d / %d", state.current, state.maximum), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine(tr("Bis zur nächsten Stufe", "To next level"), state.maximum - state.current, 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine(tr("Erholt", "Rested"), state.rested, RESTED[1], RESTED[2], RESTED[3], 1, 1, 1)
        GameTooltip:AddDoubleLine(string.format("%s (%d)", tr("Fertige Quests", "Finished quests"), state.count), state.quests,
            QUESTS[1], QUESTS[2], QUESTS[3], 1, 1, 1)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function(self) self.text:Hide(); GameTooltip:Hide() end)
    return frame
end

local function anchor()
    frame:ClearAllPoints()
    local blizzard = container()
    if blizzard then
        frame:SetPoint("TOPLEFT", blizzard, "TOPLEFT", 0, 0)
        frame:SetPoint("TOPRIGHT", blizzard, "TOPRIGHT", 0, 0)
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -2)
        frame:SetWidth(900)
    end
end

function XP.Update()
    local state = XP.State()
    if not state then
        if frame then frame:Hide(); frame.state = nil end
        muteBlizzard(false)
        return
    end
    create()
    anchor()
    frame.state = state
    local maximum = state.maximum
    frame.xp:SetMinMaxValues(0, maximum)
    frame.rested:SetMinMaxValues(0, maximum)
    frame.quests:SetMinMaxValues(0, maximum)
    frame.xp:SetValue(state.current)
    frame.rested:SetValue(math.min(maximum, state.current + state.rested))
    frame.quests:SetValue(math.min(maximum, state.current + state.quests))
    local width = frame.line:GetWidth() or 0
    for i, tick in ipairs(frame.ticks) do
        tick:ClearAllPoints()
        tick:SetPoint("TOPLEFT", frame.line, "TOPLEFT", width * i / SEGMENTS, 0)
        tick:SetPoint("BOTTOMLEFT", frame.line, "BOTTOMLEFT", width * i / SEGMENTS, 0)
    end
    frame.spark:ClearAllPoints()
    frame.spark:SetPoint("CENTER", frame.line, "LEFT", width * state.current / maximum, 0)
    frame.spark:SetShown(state.current > 0)
    frame.text:SetText(XP.Summary(state))
    frame:Show()
    muteBlizzard(true)
end

local pending
local function schedule()
    if pending then return end
    pending = true
    C_Timer.After(.2, function() pending = nil; if UI.started then XP.Update() end end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP",
    "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "DISABLE_XP_GAIN", "ENABLE_XP_GAIN", "EDIT_MODE_LAYOUTS_UPDATED"}) do
    pcall(events.RegisterEvent, events, event)
end
-- Blizzard builds and swaps its bars after login; mute every bar it shows from then on.
local watched
local function watchBlizzard()
    if watched then return end
    local manager = _G.StatusTrackingBarManager
    local main = container()
    for _, object in ipairs({manager or false, main or false}) do
        if object then
            for _, method in ipairs({"UpdateBarsShown", "UpdateShownState", "SetShownBar", "UpdateBarVisibility"}) do
                if type(object[method]) == "function" then
                    watched = true
                    hooksecurefunc(object, method, function() if frame and frame:IsShown() then muteBlizzard(true) end end)
                end
            end
        end
    end
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" and UI.started then
        -- On login hide Blizzard's bar right away and again once its layout has settled.
        watchBlizzard()
        XP.Update()
        C_Timer.After(1, XP.Update)
        C_Timer.After(4, XP.Update)
    end
    schedule()
end)
end)
