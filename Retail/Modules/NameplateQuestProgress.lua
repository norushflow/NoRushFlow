local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...

local activeUnits = {}
local indicators = {}
UI.nameplateQuestProgressIndicators = indicators

local function parseCount(text)
    local current, total = text:match("(%d+)%s*/%s*(%d+)")
    current, total = tonumber(current), tonumber(total)
    if not current or not total or total < 1 then return end
    return current, total
end

-- The fallback depends only on the creature name and the current quest log.
local function questLogProgress(needle)
    local log = C_QuestLog
    if not log or not log.GetNumQuestLogEntries or not log.GetQuestIDForLogIndex
        or not log.GetQuestObjectives then return end
    local entries = log.GetNumQuestLogEntries()
    if not UI.Public(entries) or type(entries) ~= "number" then return end
    local completedProgress
    for questIndex = 1, entries do
        local questID = log.GetQuestIDForLogIndex(questIndex)
        if UI.Public(questID) and type(questID) == "number" then
            local objectives = log.GetQuestObjectives(questID)
            if UI.Public(objectives) and type(objectives) == "table" then
                for _, objective in ipairs(objectives) do
                    local text, finished = objective.text, objective.finished
                    if UI.Public(text) and type(text) == "string"
                        and text:lower():find(needle, 1, true) then
                        local current, total = objective.numFulfilled, objective.numRequired
                        if UI.Public(current) and UI.Public(total) and type(current) == "number"
                            and type(total) == "number" and total > 0 then
                            local result = current .. "/" .. total
                            if (UI.Public(finished) and finished == true) or current >= total then
                                completedProgress = result
                            else
                                return result
                            end
                        end
                    end
                end
            end
        end
    end
    return completedProgress
end

local function progressFor(unit, fallback)
    -- The unit tooltip associates the objective with this particular creature,
    -- including loot objectives whose text does not contain the creature name.
    if C_TooltipInfo and type(C_TooltipInfo.GetUnit) == "function" then
        local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
        if ok and UI.Public(data) and type(data) == "table"
            and UI.Public(data.lines) and type(data.lines) == "table" then
            local objectiveType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
            local completedProgress
            for _, line in ipairs(data.lines) do
                if objectiveType and UI.Public(line) and type(line) == "table" and UI.Public(line.type)
                    and line.type == objectiveType then
                    local current, total = line.numFulfilled, line.numRequired
                    if not UI.Public(current) or not UI.Public(total)
                        or type(current) ~= "number" or type(total) ~= "number" then
                        local text = line.leftText
                        if UI.Public(text) and type(text) == "string" then current, total = parseCount(text) end
                    end
                    if UI.Public(current) and UI.Public(total) and type(current) == "number"
                        and type(total) == "number" and total > 0 then
                        local result = current .. "/" .. total
                        if current < total then return result end
                        completedProgress = result
                    end
                end
            end
            if completedProgress then return completedProgress end
        end
    end
    local name = UnitName(unit)
    if not UI.Public(name) or type(name) ~= "string" or name == "" then return end
    local needle = name:lower()
    local cached = fallback and fallback[needle]
    if cached ~= nil then return cached or nil end
    local progress = questLogProgress(needle)
    if fallback then fallback[needle] = progress or false end
    return progress
end

local function makeIndicator()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(48, 20)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(100)
    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local font = (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    frame.text:SetFont(font, 12, "OUTLINE")
    frame.text:SetTextColor(1, 1, 1)
    frame.text:SetPoint("LEFT", frame, "LEFT")
    return frame
end

local function hideIndicator(unit)
    local indicator = indicators[unit]
    if not indicator then return end
    indicator:Hide()
    indicator:ClearAllPoints()
    indicator.relativeTo = nil
end

local function updateUnit(unit, fallback)
    local ok = pcall(function()
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if not UI.Public(plate) or not plate or plate:IsForbidden() then
            hideIndicator(unit)
            return
        end

        local reference = plate.UnitFrame
        if not UI.Public(reference) or (reference and reference:IsForbidden()) then
            hideIndicator(unit)
            return
        end
        reference = reference or plate
        local progress = progressFor(unit, fallback)
        if not progress then
            hideIndicator(unit)
            return
        end

        local indicator = indicators[unit]
        if not indicator then
            indicator = makeIndicator()
            indicators[unit] = indicator
        end
        if indicator.relativeTo ~= reference then
            indicator:ClearAllPoints()
            indicator:SetPoint("LEFT", reference, "RIGHT", 32, 0)
            indicator.relativeTo = reference
        end
        indicator.text:SetText(progress)
        indicator:Show()
    end)
    if not ok then hideIndicator(unit) end
end

local function updateAll()
    if not next(activeUnits) then return end
    -- Share fallback results only within this synchronous refresh. Native
    -- tooltips remain per unit; the next event always reads fresh quest data.
    local fallback = {}
    for unit in pairs(activeUnits) do updateUnit(unit, fallback) end
end

-- Quest events often arrive in bursts; one refresh shortly after the last is enough.
local queued
local function queueAll()
    if queued then return end
    queued = true
    C_Timer.After(.2, function()
        queued = nil
        updateAll()
    end)
end

function UI.CreateNameplateQuestProgress()
    if UI.nameplateQuestProgressFrame then return end
    if not C_NamePlate or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then return end
    local frame = CreateFrame("Frame", "AzerothBuddyUINameplateQuestProgress", UIParent)
    frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    frame:RegisterEvent("QUEST_LOG_UPDATE")
    frame:RegisterEvent("QUEST_WATCH_UPDATE")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
            if not UI.Public(unit) or type(unit) ~= "string" then return end
            if event == "NAME_PLATE_UNIT_ADDED" then
                activeUnits[unit] = true
                updateUnit(unit)
            else
                activeUnits[unit] = nil
                hideIndicator(unit)
            end
        else
            queueAll()
        end
    end)
    UI.nameplateQuestProgressFrame = frame
end
end)
