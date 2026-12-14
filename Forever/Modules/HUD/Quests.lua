local _, Project = ...
Project.Register("Forever", "UI", function(_, UI)
local Style, color = UI.Style, UI.Style.Color
local panel, expanded, native, refresh, pending
local first, selected = 1, 1
local rows, quests = {}, {}

local function public(value)
    assert(UI.Public(value))
    return value
end

-- Read only watched quests. Missing data and actionable items need the native tracker.
local function read(fromGuide)
    local log = C_QuestLog or {}
    local watch = log.GetNumQuestWatches or GetNumQuestWatches
    local n = watch and public(watch())
    if fromGuide and n == 0 then return {},1 end
    if not n or n == 0 or (C_Scenario and C_Scenario.IsInScenario and C_Scenario.IsInScenario()) then return end
    local focus = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and public(C_SuperTrack.GetSuperTrackedQuestID())
    local result, active, watched = {}, 1, {}
    if not log.GetQuestIDForQuestWatchIndex and not GetQuestIndexForWatch and log.GetInfo then
        for index=1,public(log.GetNumQuestLogEntries()) do
            local info = public(log.GetInfo(index))
            if info and not public(info.isHeader) and public(info.questID)
                and public(log.GetQuestWatchType(info.questID)) then
                watched[#watched+1] = {index=index,id=info.questID}
            end
        end
        if #watched ~= n then return end
    end
    for i=1,n do
        local id = log.GetQuestIDForQuestWatchIndex and public(log.GetQuestIDForQuestWatchIndex(i))
        local index = id and log.GetLogIndexForQuestID and public(log.GetLogIndexForQuestID(id))
            or (GetQuestIndexForWatch and public(GetQuestIndexForWatch(i)))
        if watched[i] then id,index = watched[i].id,watched[i].index end
        local item = GetQuestLogSpecialItemInfo or log.GetQuestLogSpecialItemInfo
        if not fromGuide and index and item and public(item(index)) then return end
        local title, done
        if index and GetQuestLogTitle and not log.GetInfo then
            local name, _, _, header, _, complete, _, key = GetQuestLogTitle(index)
            if public(header) then return end
            title, id, done = public(name), id or public(key), public(complete) == 1 or complete == true
        end
        if id and log.GetTitleForQuestID then title = public(log.GetTitleForQuestID(id)) or title end
        if index and log.GetInfo then
            local info = public(log.GetInfo(index))
            if info then
                id = id or public(info.questID)
                title = title or public(info.title)
                done = public(info.isComplete) == true or info.isComplete == 1
            end
        end
        if not title or title == "" then return end
        if id and id == focus then active = i end
        local q = {title=title}
        result[i] = q
        local ready = log.ReadyForTurnIn or log.IsComplete
        if done or (id and ready and public(ready(id))) then
            q[1] = {text=READY_FOR_TURN_IN or QUEST_COMPLETE or title, finished=true}
        elseif index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
            for j=1,public(GetNumQuestLeaderBoards(index)) or 0 do
                local text, _, finished = GetQuestLogLeaderBoard(j,index)
                q[j] = {text=public(text),finished=public(finished)}
            end
        end
        if #q == 0 and id and log.GetQuestObjectives then
            for j,o in ipairs(public(log.GetQuestObjectives(id)) or {}) do
                local text = public(o.text) or ""
                local current, total = public(o.numFulfilled), public(o.numRequired)
                if current and total and total>0 and not text:find("%d+%s*/%s*%d+") then
                    text = text.." "..current.."/"..total
                end
                q[j] = {text=text,finished=public(o.finished)}
            end
        end
    end
    return result,active
end

local draw
local function create()
    panel = CreateFrame("Button",nil,UIParent)
    panel:RegisterForClicks("LeftButtonUp","RightButtonUp")
    panel.header = UI.Text(panel,13,"TOPLEFT",nil,18,-9,color.gold)
    panel.diamond = panel:CreateTexture(nil,"ARTWORK")
    panel.diamond:SetSize(7,7)
    panel.diamond:SetPoint("TOPLEFT",3,-13)
    panel.diamond:SetColorTexture(unpack(color.gold))
    panel.diamond:SetRotation(math.pi/4)
    panel.rule = panel:CreateTexture(nil,"ARTWORK")
    panel.rule:SetPoint("TOPLEFT",6,-34)
    panel.rule:SetColorTexture(1,.85,.55,.42)
    panel.back = panel:CreateTexture(nil,"BACKGROUND")
    panel.back:SetPoint("TOPLEFT",6,-33)
    panel.back:SetPoint("BOTTOMRIGHT")
    panel:SetScript("OnClick",function(_,button)
        if button=="LeftButton" and IsShiftKeyDown and IsShiftKeyDown() and UI.OpenGuideDetails then
            UI.OpenGuideDetails()
            return
        end
        if panel.fromGuide then
            if button=="RightButton" then UI.ToggleGuide() else UI.ToggleGuideQuests() end
            return
        end
        if button == "RightButton" and not InCombatLockdown() then UI.ToggleQuests(); return end
        expanded, first = not expanded, 1
        draw()
    end)
    panel:SetScript("OnMouseWheel",function(_,delta)
        first = math.max(1,math.min(#quests,first-delta))
        draw()
    end)
end

draw = function()
    for _,row in ipairs(rows) do row.label:Hide(); row.value:Hide() end
    local scale = math.max(.85,math.min(1.35,UIParent:GetHeight()/1080))
    panel:SetScale(scale)
    panel:SetPoint("TOPLEFT",UIParent,"TOPLEFT",panel.fromGuide and 76/scale or 36,-63)
    local open = panel.fromGuide or expanded
    panel:EnableMouseWheel(open and #quests>0 or false)
    local y,used = 36,0
    local function line(text,value,title,done)
        used = used+1
        if not rows[used] then
            rows[used] = {label=Style.Text(panel,15),value=Style.Text(panel,15,color.gold)}
        end
        local label,number = rows[used].label,rows[used].value
        label:SetPoint("TOPLEFT",panel,"TOPLEFT",23,-y)
        label:SetWidth(value and 221 or 303)
        label:SetJustifyH("LEFT")
        Style.Font(label,title and 18 or 15,nil,done and color.success or title and color.text or color.muted)
        label:SetText(text)
        label:Show()
        number:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-12,-y)
        number:SetTextColor(unpack(done and color.success or color.gold))
        number:SetText(value or "")
        number:Show()
        y = y+math.max(title and 20 or 17,label:GetStringHeight())+7
    end
    first = math.max(1,math.min(first,#quests))
    local last = open and first or selected
    if #quests==0 then
        line(GetLocale()=="deDE" and "Keine verfolgten Quests" or "No tracked quests")
    elseif open or not InCombatLockdown() then
        for i=last,open and #quests or selected do
            local q = quests[i]
            last = i
            line(q.title,nil,true)
            for _,o in ipairs(q) do
                local text = o.text or ""
                local a,b = text:match("(%d+)%s*/%s*(%d+)")
                local value = a and (a.." / "..b)
                if value then text = text:gsub("%d+%s*/%s*%d+","",1):gsub("^%s*[:%-]?%s*",""):gsub("[:%s]+$","") end
                if o.finished then value = (value or "").." |TInterface\\RaidFrame\\ReadyCheck-Ready:14|t" end
                line(text,value,false,o.finished)
            end
            y = y+6
            if y > 410 then break end
        end
    end
    local range = open and (first.."-"..last) or selected
    local count = #quests>0 and (range.." / "..#quests) or "0"
    local action = panel.fromGuide and (GetLocale()=="deDE" and "Zurück zu Zygor" or "Back to Zygor") or (open and "-" or "+")
    panel.header:SetText((QUESTS or "Quests"):upper().."    |cffe0e4df"..count.."|r    "..action)
    panel.rule:SetSize(1,math.max(1,y-40))
    panel.rule:SetShown(used>0)
    panel.back:SetColorTexture(.03,.07,.09,open and .72 or .24)
    panel.back:SetShown(used>0)
    panel:SetSize(used>0 and 338 or 175,y)
end

function UI.ShowQuestSummary(wanted,fromGuide)
    if not wanted or (native and not fromGuide) or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
        if panel then panel:Hide(); panel.fromGuide=nil end
        return false
    end
    local ok,shown = pcall(function()
        quests,selected = read(fromGuide)
        if not quests then return false end
        if not panel then create() end
        if fromGuide~=panel.fromGuide then first=1 end
        panel.fromGuide=fromGuide
        draw()
        panel:Show()
        return true
    end)
    if (not ok or not shown) and panel then panel:Hide() end
    return ok and shown
end

function UI.QuestSummaryFrame()
    if panel and panel:IsShown() then return panel end
end

-- Return UIParent coordinates without anchoring a secure button to the list.
function UI.QuestItemPosition()
    if not panel or not panel:IsShown() then return 36, -86 end
    local scale = panel:GetScale()
    return (36 + panel:GetWidth()) * scale + 8, -81 * scale
end

function UI.UseQuestSummary()
    native = false
end

function UI.ToggleQuests()
    if not InCombatLockdown() and refresh then native = not native; refresh() end
end

function UI.StartQuests(update)
    refresh = update
    local events = CreateFrame("Frame")
    for _,event in ipairs({"QUEST_LOG_UPDATE","QUEST_WATCH_LIST_CHANGED","SUPER_TRACKING_CHANGED",
        "PLAYER_REGEN_DISABLED","SCENARIO_UPDATE"}) do pcall(events.RegisterEvent,events,event) end
    events:SetScript("OnEvent",function(_,event)
        if event == "PLAYER_REGEN_DISABLED" then
            if panel and panel:IsShown() then draw() end
        elseif not pending and not InCombatLockdown() then
            pending = true
            C_Timer.After(.15,function() pending=nil; refresh() end)
        end
    end)
end
end)
