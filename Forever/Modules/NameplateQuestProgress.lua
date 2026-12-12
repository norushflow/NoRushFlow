local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local activeUnits = {}
local indicators = {}
UI.nameplateQuestProgressIndicators = indicators
local indicator, selected, shownCount, shownQuest, shownIndex
local function number(value)
    if UI.Public(value) and type(value) == "number" then return value end
end
local function positive(value)
    if number(value) and value > 0 then return value end
end
local function parseCount(text)
    if not UI.Public(text) or type(text) ~= "string" then return end
    local current, total = text:match("(%d+)%s*/%s*(%d+)")
    return tonumber(current), tonumber(total)
end

-- Some tooltips provide a quest ID without an objective index. Only an exact,
-- unambiguous text match within that quest can fill the gap. A creature name
-- alone may supply a count, but never permission to hide guide information.
local function fromLog(questID, objective, needle)
    if not GetNumQuestLogEntries or not GetQuestLogTitle
        or not GetNumQuestLeaderBoards or not GetQuestLogLeaderBoard then return end
    local count, index
    for q = 1, number(GetNumQuestLogEntries()) or 0 do
        local _, _, _, header, _, _, _, id = GetQuestLogTitle(q)
        if UI.Public(header) and not header and (not questID or number(id) == questID) then
            for i = 1, number(GetNumQuestLeaderBoards(q)) or 0 do
                local text, _, finished = GetQuestLogLeaderBoard(i, q)
                if not UI.Public(text) or not UI.Public(finished) then return end
                if type(text) == "string" and not finished
                    and (text == objective or (needle and text:lower():find(needle, 1, true))) then
                    if index then return end
                    index = i
                    local current, total = parseCount(text)
                    if current and total and current < total then count = current .. " / " .. total end
                end
            end
        end
    end
    return count, index
end

-- Forever can expose an item objective only as formatted text. Match the
-- label independently of whether the count comes before or after the item.
local function clean(text)
    if not UI.Public(text) or type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t","")
        :gsub("|A.-|a",""):gsub("%d+%s*/%s*%d+",""):gsub("^[%s:%-]+","")
        :gsub("[%s:]+$",""):lower())
end

local function matchText(lines)
    local candidates, titles = {}, {}
    for _,line in ipairs(lines) do
        if not UI.Public(line) or not UI.Public(line.leftText) then return end
        local text = line.leftText
        local label = clean(text)
        local a,b = parseCount(text)
        if a and b and a<b and label~="" then
            candidates[label] = {a,b}
        elseif label~="" then
            titles[label] = true
        end
    end
    if not next(candidates) then return end
    local log = C_QuestLog or {}
    local entries = log.GetNumQuestLogEntries or GetNumQuestLogEntries
    if not entries then return end
    local count, quest, index
    for q=1,number(entries()) or 0 do
        local title,id
        if log.GetInfo then
            local info = log.GetInfo(q)
            if UI.Public(info) and info and UI.Public(info.isHeader) and not info.isHeader then
                title,id = info.title,positive(info.questID)
            end
        elseif GetQuestLogTitle then
            local name,_,_,header,_,_,_,key = GetQuestLogTitle(q)
            if UI.Public(header) and not header then title,id = name,positive(key) end
        end
        if titles[clean(title)] then
            local rows = id and log.GetQuestObjectives and log.GetQuestObjectives(id)
            if not UI.Public(rows) then return end
            local n = rows and #rows or 0
            if n==0 and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
                rows = nil
                n = number(GetNumQuestLeaderBoards(q)) or 0
            end
            for i=1,n do
                local text,finished,a,b
                if rows then
                    local row = rows[i]
                    if not UI.Public(row) then return end
                    text,finished = row.text,row.finished
                    a,b = number(row.numFulfilled),positive(row.numRequired)
                else
                    local objective,_,done = GetQuestLogLeaderBoard(i,q)
                    text,finished = objective,done
                end
                local pair = candidates[clean(text)]
                if pair and UI.Public(finished) and not finished then
                    if not a or not b then a,b = parseCount(text) end
                    a,b = a or pair[1],b or pair[2]
                    if a>=0 and a<b and b==pair[2] then
                        if count then return end
                        count,quest,index = a.." / "..b,id,i
                    end
                end
            end
        end
    end
    return count,quest,index
end

-- Some clients populate only the GameTooltip font strings. Never borrow
-- the visible mouse tooltip or change its owner.
local scanner
local function scanTarget(token)
    if not scanner then return end
    scanner:SetOwner(UIParent,"ANCHOR_NONE")
    scanner:ClearLines()
    scanner:SetUnit(token)
    local lines = {}
    for i=1,scanner:NumLines() do
        local region = _G["NoRushFlowPlateScanTextLeft"..i]
        if region then lines[#lines+1] = {leftText=region:GetText()} end
    end
    return matchText(lines)
end

local function progressFor(unit,token)
    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local ok,data = pcall(C_TooltipInfo.GetUnit,token)
        if ok and not UI.Public(data) then return end
        if not ok or not data then
            ok,data = pcall(C_TooltipInfo.GetUnit,unit)
            if not ok then data = nil end
        end
        if not UI.Public(data) then return end
        if data and not UI.Public(data.lines) then return end
        if data and type(data.lines) == "table" then
            local types = Enum and Enum.TooltipDataLineType or {}
            local questID, sawComplete
            for _, line in ipairs(data.lines) do
                if not UI.Public(line) or type(line) ~= "table" or not UI.Public(line.type) then return end
                if types.QuestTitle and line.type == types.QuestTitle then
                    questID = positive(line.questID)
                elseif line.type == (types.QuestObjective or 8) then
                    if not UI.Public(line.leftText) or not UI.Public(line.questID) or not UI.Public(line.objectiveIndex)
                        or not UI.Public(line.numFulfilled) or not UI.Public(line.numRequired) then return end
                    local current, total = number(line.numFulfilled), positive(line.numRequired)
                    if not current or not total then current, total = parseCount(line.leftText) end
                    local quest = positive(line.questID) or questID
                    local objective = positive(line.objectiveIndex)
                    if (not current or not total) and quest and objective and C_QuestLog and C_QuestLog.GetQuestObjectives then
                        local list = C_QuestLog.GetQuestObjectives(quest)
                        local row = UI.Public(list) and list and list[objective]
                        if UI.Public(row) and row and UI.Public(row.finished) and not row.finished then
                            current, total = number(row.numFulfilled), positive(row.numRequired)
                        end
                    end
                    if current and total and current >= total then sawComplete = true end
                    if current and total and current >= 0 and current < total then
                        local id, index = quest, objective
                        if id and not index and UI.Public(line.leftText) and type(line.leftText) == "string" then
                            local _, found = fromLog(id, line.leftText)
                            index = found
                        end
                        return current .. " / " .. total, id, index
                    end
                else
                    questID = nil
                end
            end
            if sawComplete then return end
            local count,id,index = matchText(data.lines)
            if count then return count,id,index end
        end
    end
    if scanner then
        local ok,count,id,index = pcall(scanTarget,token)
        scanner:Hide()
        if ok and count then return count,id,index end
    end
    local name = UnitName(unit)
    if UI.Public(name) and type(name) == "string" and name ~= "" then
        local count = fromLog(nil, nil, name:lower())
        return count
    end
end

local function makeIndicator()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(104, 20)
    if UIParent.GetHeight then frame:SetScale(math.max(.85,math.min(1.35,(UIParent:GetHeight() or 1080)/1080))) end
    -- Gold reticle from the HUD reference. No extra mouse region.
    if frame.CreateLine then
        local function stroke(x,y,dx,dy)
            local line = frame:CreateLine(nil,"ARTWORK")
            line:SetStartPoint("LEFT",frame,8+x,y)
            line:SetEndPoint("LEFT",frame,8+dx,dy)
            line:SetThickness(1.4)
            line:SetColorTexture(unpack(UI.Style.Color.gold))
        end
        for i=0,15 do
            local a,b = i*math.pi/8,(i+1)*math.pi/8
            stroke(5*math.cos(a),5*math.sin(a),5*math.cos(b),5*math.sin(b))
        end
        for _,sign in ipairs({-1,1}) do
            stroke(sign*4,0,sign*7,0)
            stroke(0,sign*4,0,sign*7)
        end
    end
    frame:SetFrameStrata("HIGH")
    frame:EnableMouse(false)
    frame.text = UI.Text(frame, 14, "LEFT", nil, 22, 0, UI.Style.Color.gold, "OUTLINE")
    frame.text:SetWordWrap(false)
    return frame
end

local function isTarget(unit)
    local same = UnitIsUnit(unit, "target")
    return UI.Public(same) and same
end

local function readable(frame)
    if not UI.Public(frame) or not frame then return false end
    local forbidden = frame:IsForbidden()
    if not UI.Public(forbidden) or forbidden then return false end
    local visible = frame:IsVisible()
    return UI.Public(visible) and visible and (number(frame:GetEffectiveAlpha()) or 0) > 0
end

-- One marker. Preview the hovered plate while exploring, lock to the
-- selected target in combat. Never read a different unit's tooltip.
local function focus()
    local target,hover
    for unit in pairs(activeUnits) do
        if isTarget(unit) then target = unit end
        local over = UnitIsUnit(unit,"mouseover")
        if UI.Public(over) and over then hover = unit end
    end
    if hover and not InCombatLockdown() then return hover,"mouseover" end
    return target,"target"
end

local function display()
    local unit,token = focus()
    if unit then
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if not readable(plate) or not UI.Public(plate.UnitFrame) then return end
        local reference = UI.PlateHealth and UI.PlateHealth(unit) or plate.UnitFrame or plate
        if not readable(reference) then return end
        local count, questID, index = progressFor(unit,token)
        if not count then return end
        if not indicator then indicator = makeIndicator() end
        if indicator.relativeTo ~= reference then
            indicator:ClearAllPoints()
            indicator:SetPoint("LEFT", reference, "RIGHT", 15, 0)
            indicator.relativeTo = reference
        end
        indicator.text:SetText(count)
        indicator:Show()
        if not InCombatLockdown() then return unit,count,nil,nil,token end
        return unit, count, questID, index
    end
end

local function stillVisible()
    return InCombatLockdown() and isTarget(selected) and readable(indicator) and readable(indicator.relativeTo)
end

function UI.HasTargetQuestProgress(questID, objectiveIndex)
    if not selected or not positive(questID) or not positive(objectiveIndex)
        or questID ~= shownQuest or objectiveIndex ~= shownIndex then return false end
    local ok, visible = pcall(stillVisible)
    return ok and visible == true
end

local refresh
local elapsed = 0
local function checkHover(_,dt)
    elapsed=elapsed+dt
    if elapsed<.1 then return end
    elapsed=0
    local over=UnitIsUnit(selected,"mouseover")
    if not UI.Public(over) or not over then refresh() end
end

refresh=function()
    local ok, unit, count, questID, index, token = pcall(display)
    if indicator then indicator:SetScript("OnUpdate",token=="mouseover" and checkHover or nil) end
    if not ok or not unit then
        unit = nil
        if indicator then
            indicator:Hide()
            indicator:ClearAllPoints()
            indicator.relativeTo = nil
        end
    end
    if selected == unit and shownCount == count and shownQuest == questID and shownIndex == index then return end
    if selected then indicators[selected] = nil end
    if unit then indicators[unit] = indicator end
    selected, shownCount, shownQuest, shownIndex = unit, count, questID, index
    if UI.OnTargetQuestProgressChanged then UI.OnTargetQuestProgressChanged() end
end

-- Coalesce quest log bursts. Target and plate changes need immediate feedback.
local queued
local function refreshSoon()
    if queued then return end
    queued = true
    C_Timer.After(.2, function()
        queued = nil
        refresh()
    end)
end

function UI.CreateNameplateQuestProgress()
    if UI.nameplateQuestProgressFrame then return end
    if not C_NamePlate or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then return end
    if GameTooltip then
        local ok,tip = pcall(CreateFrame,"GameTooltip","NoRushFlowPlateScan",UIParent,"GameTooltipTemplate")
        if ok then scanner = tip end
    end
    if UI.StartPlates then UI.StartPlates() end
    local frame = CreateFrame("Frame", "ForeverbuddyuiNameplateQuestProgress", UIParent)
    frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    frame:RegisterEvent("PLAYER_TARGET_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("QUEST_LOG_UPDATE")
    frame:RegisterEvent("QUEST_WATCH_UPDATE")
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:SetScript("OnEvent", function(_, event, unit)
        if not UI.Public(unit) then return end
        if event == "NAME_PLATE_UNIT_ADDED" and type(unit) == "string" then
            activeUnits[unit] = true
            if isTarget(unit) or (not InCombatLockdown() and focus() == unit) then
                refresh()
                -- A newly created plate can still be fading in on its first event.
                if not selected then refreshSoon() end
            end
        elseif event == "NAME_PLATE_UNIT_REMOVED" and type(unit) == "string" then
            activeUnits[unit] = nil
            if selected == unit then refresh() end
        elseif event == "UPDATE_MOUSEOVER_UNIT" or event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_REGEN_DISABLED"
            or event == "PLAYER_REGEN_ENABLED" then
            refresh()
            if not selected and focus() then refreshSoon() end
        else
            refreshSoon()
        end
    end)
    UI.nameplateQuestProgressFrame = frame
end
end)
