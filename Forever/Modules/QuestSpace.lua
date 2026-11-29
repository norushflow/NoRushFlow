local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI, config = ...
local uiDB = config.account.ui
-- Space confirms the obvious step while a quest or gossip window is open.
-- The key is bound only outside combat (SetOverrideBindingClick is protected) and released again
-- as soon as the window closes, so jumping stays untouched everywhere else.
local Q = {}
UI.QuestSpace = Q

local CHAT_ICON = 132053 -- plain blue gossip bubble; vendors, trainers, flight masters etc. use other icons
local owner = CreateFrame("Frame", nil, UIParent)
local button = CreateFrame("Button", "NoRushFlowQuestSpaceButton", UIParent)
button:RegisterForClicks("AnyDown", "AnyUp")
local bound, lastClick = false, 0

local function shown(frame)
    return type(frame) == "table" and frame.IsShown and frame:IsShown()
end

local function enabled()
    return uiDB and uiDB.questSpace ~= false
end

local function wanted()
    return enabled() and (shown(GossipFrame) or shown(QuestFrame))
end

local function refresh()
    if InCombatLockdown() then return end
    local want = wanted()
    if want and not bound then
        SetOverrideBindingClick(owner, false, "SPACE", "NoRushFlowQuestSpaceButton")
        bound = true
    elseif not want and bound then
        ClearOverrideBindings(owner)
        bound = false
    end
end

local function questFrame()
    if shown(QuestFrameRewardPanel) then
        local choices = GetNumQuestChoices()
        if choices > 1 then return true end -- the player picks the reward
        GetQuestReward(choices == 1 and 1 or 0)
        return true
    elseif shown(QuestFrameProgressPanel) then
        if IsQuestCompletable() then CompleteQuest() end
        return true
    elseif shown(QuestFrameDetailPanel) then
        AcceptQuest()
        return true
    elseif shown(QuestFrameGreetingPanel) then
        for index = 1, GetNumActiveQuests() do
            local _, complete = GetActiveTitle(index)
            if complete then SelectActiveQuest(index) return true end
        end
        if GetNumAvailableQuests() > 0 then SelectAvailableQuest(1) return true end
        return true
    end
end

local function gossipFrame()
    local gossip = C_GossipInfo
    if gossip and gossip.GetOptions then
        for _, quest in ipairs(gossip.GetActiveQuests() or {}) do
            if quest.isComplete and quest.questID then gossip.SelectActiveQuest(quest.questID) return true end
        end
        local available = gossip.GetAvailableQuests() or {}
        if available[1] and available[1].questID then gossip.SelectAvailableQuest(available[1].questID) return true end
        local options = gossip.GetOptions() or {}
        local only = #options == 1 and options[1]
        for _, option in ipairs(options) do
            if option.gossipOptionID and (option == only or option.icon == CHAT_ICON) then
                gossip.SelectOption(option.gossipOptionID)
                return true
            end
        end
        return true
    end
    -- Older gossip API: flat lists with positional selection.
    if GetGossipActiveQuests then
        local active = {GetGossipActiveQuests()}
        local step = 6 -- title, level, trivial, complete, legendary, ... per quest; the count is derived below
        local count = GetNumGossipActiveQuests and GetNumGossipActiveQuests() or 0
        if count > 0 then step = math.max(1, math.floor(#active / count)) end
        for index = 1, count do
            if active[(index - 1) * step + 4] then SelectGossipActiveQuest(index) return true end
        end
    end
    if GetNumGossipAvailableQuests and GetNumGossipAvailableQuests() > 0 then
        SelectGossipAvailableQuest(1)
        return true
    end
    if GetGossipOptions then
        local list = {GetGossipOptions()}
        local count = GetNumGossipOptions and GetNumGossipOptions() or #list / 2
        for index = 1, count do
            if list[index * 2] == "gossip" or count == 1 then SelectGossipOption(index) return true end
        end
    end
    return true
end

-- Returns true when the key was used for the dialog, false when the window offers nothing to confirm.
local function act()
    if shown(QuestFrame) then return questFrame() end
    if shown(GossipFrame) then return gossipFrame() end
end

button:SetScript("OnClick", function()
    local now = GetTime()
    if now - lastClick < 0.15 then return end -- key down and up both arrive
    lastClick = now
    local ok, handled = pcall(act)
    if not (ok and handled) and not (shown(QuestFrame) or shown(GossipFrame)) then
        -- A window closed during combat leaves the binding until combat ends: keep jumping working.
        pcall(JumpOrAscendStart)
    end
end)

function Q.SetEnabled(value)
    uiDB.questSpace = value and true or false
    refresh()
end

function Q.IsEnabled()
    return enabled()
end

local events = CreateFrame("Frame")
for _, event in ipairs({"GOSSIP_SHOW", "GOSSIP_CLOSED", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
    "QUEST_COMPLETE", "QUEST_FINISHED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function() refresh() C_Timer.After(0, refresh) end)
for _, frame in ipairs({GossipFrame, QuestFrame}) do
    if frame and frame.HookScript then
        frame:HookScript("OnShow", refresh)
        frame:HookScript("OnHide", refresh)
    end
end
end)
