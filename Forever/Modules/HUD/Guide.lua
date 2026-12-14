local _, Project = ...
-- Zygor chooses the current step and route. No guide files or saved data are read.
Project.Register("Forever", "UI", function(_, UI, config)
local Style, settings = UI.Style, config.account.ui
local color = Style.Color
local viewerName = "ZygorGuidesViewerForever"
local primary = {kill=true, get=true, collect=true, goal=true, q=true, accept=true, turnin=true,
    click=true, clicknpc=true, ["goto"]=true, travel=true, arrive=true, talk=true, ["from"]=true, info=true}
local diagnostic = "start"
local controls = {"TitleBar", "MenuSettingsButton", "TabContainer", "Toolbar", "ProgressBar", "Scroll"}
local resizers = {"ResizerLeft", "ResizerRight", "ResizerBottom", "ResizerBottomLeft", "ResizerBottomRight"}
local observed = setmetatable({}, {__mode="k"})
local button, expanded, events, busy, pending, editor
local owner, hidden, dimmed, input
local refresh

local function safe(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    if not UI.Public(forbidden) or forbidden then return false end
    local protected = f.IsProtected and f:IsProtected()
    return UI.Public(protected) and not protected
end

local function publicText(label)
    if not label or not label.GetText then return end
    local s = label:GetText()
    if not UI.Public(s) or type(s) ~= "string" then return end
    -- Keep display text only. Textures, colors and hyperlink handlers stay in the viewer.
    s = s:gsub("|H.-|h(.-)|h","%1"):gsub("|T.-|t",""):gsub("|A.-|a","")
    s = s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|n"," "):gsub("%s+"," "):match("^%s*(.-)%s*$")
    if s:find("|") or s == "" or s == "?" then return end
    return (s:gsub("(%d+%s*/%s*%d+)", Style.Hex(color.gold).."%1|r"))
end

local function extraAction(goal)
    return goal.useitem or goal.script or goal.macrosrc
        or goal.image or goal.button or goal.castspell or goal.castspellid or goal.extraaction
        or goal.petaction or goal.loadguide or goal.next or goal.buttonicon
end

local function interactive(goal)
    return not primary[goal.action] or extraAction(goal)
end

-- The guide can pair a passive "use" with a separate arrival condition.
-- A hidden viewer stops rendering rows, so use only its current live goals.
local function hearthGoal(z)
    local step = z.CurrentGuide and z.CurrentStep
    if not step or step.score or (z.loading and z.loading ~= "") then return end
    local hearth, arrival
    for _, goal in ipairs(step.goals or {}) do
        if goal.action == "hearth" or (goal.action == "use" and goal.itemid == 6948) then
            if not extraAction(goal) and not goal.hidden and goal.status ~= "hidden" and goal.status ~= "complete" then
                hearth = goal
            end
        elseif goal.condition_complete and (goal.action == "complete" or goal.action == "text") then
            arrival = goal
        end
    end
    if not hearth or (arrival and arrival.status == "complete") then return end
    -- Zygor stops updating the step's cached status with its window closed.
    -- Ask only about the destination, never advance or reopen the viewer.
    local target = arrival or hearth
    if not z.Frame:IsVisible() and not InCombatLockdown() and target.GetStatus then
        local status = target:GetStatus()
        if status == "complete" or status == "hidden" then return end
    end
    return hearth
end

-- Other items still require the matching native button.
local function hasItemButton(z, goal)
    if goal.action ~= "use" and goal.action ~= "useany" then return false end
    local item, bar = goal.itemid or goal.item, z.ActionBar
    if not item or not bar or not bar.Frame or not bar.Active or z.db.profile.enable_actionbar == false
        or goal.script or goal.macrosrc or goal.extraaction or goal.petaction or goal.castspell
        or goal.castspellid or goal.loadguide or goal.next or goal.image then return false end
    for _, key in ipairs(bar.Buttons or {}) do
        if not key:IsForbidden() and key:IsShown() then
            local id = key:GetAttribute("itemid")
            if UI.Public(id) and id == item then return true end
        end
    end
    return false
end

-- Consider only the rendered current step. Tooltips are context, stickies are
-- parallel objectives and subsequent steps must never outrank the active one.
local function current(z, frame, hearth)
    local step = z.CurrentStep
    local profile = z.db and z.db.profile
    if not profile or (z.loading and z.loading ~= "") or z.framemoving or profile.enable_viewer == false then
        diagnostic = "pause"
        return
    end
    local target = UI.GuideDestination(z)
    local active, actions
    for _, row in ipairs(frame.stepframes or {}) do
        if row:IsShown() then
            if row.step == step then
                active = row
            elseif row.is_sticky then
                for _, line in ipairs(row.lines or {}) do
                    if line:IsShown() and line.goal and interactive(line.goal) then actions = true end
                end
            end
        end
    end
    diagnostic = "step"
    if not active or not active.lines then return end
    local task, destination, objective, speaker, hint, info, completed, itemText
    for _, line in ipairs(active.lines) do
        if line:IsShown() and not line.isheader and line.special ~= "stickyline" then
            local goal = line.goal
            if line.tipgoal then
                hint = hint or publicText(line.label)
            elseif goal and goal.status == "complete" then
                -- Manual backtracking pauses auto-advance. The selected
                -- step can consist entirely of already completed lines.
                if z.pause then completed = completed or publicText(line.label) end
            elseif goal and goal.status ~= "hidden" then
                local item = goal == hearth or (goal.itemid ~= 6948 and hasItemButton(z, goal))
                local arrival = hearth and (goal.action == "complete" or goal.action == "text")
                    and goal.condition_complete and not extraAction(goal)
                if interactive(goal) and not item and not arrival then diagnostic = "action"; return end
                local text = publicText(line.label)
                if not text then return end
                local action = goal.action
                if item then
                    if itemText and itemText ~= text then diagnostic = "action"; return end
                    itemText, actions = text, goal == hearth and "hearth" or "item"
                elseif action == "goto" or action == "travel" or action == "arrive" then
                    destination = destination or text
                elseif action == "talk" or action == "from" then
                    speaker = speaker or text
                elseif action == "info" then
                    info = info or text
                elseif text and (not task or goal == target) then
                    task, objective = text, goal
                end
            end
        end
    end
    if hearth and task and not itemText then actions = "hearth" end
    local title = task or itemText or speaker or destination or info
    if completed and not title then
        local done = GetLocale()=="deDE" and "Erledigt" or "Completed"
        return completed, done, nil, hint, actions
    end
    local detail
    if task then detail = itemText or speaker or destination
    elseif itemText then detail = speaker or destination
    elseif speaker then detail = destination end
    if detail == title then detail = nil end
    return title, detail, objective, hint or (info ~= title and info or nil), actions
end

local function restore(special)
    if not owner then return end
    -- Restore only surfaces this adapter took. On a special screen the add-on
    -- has already selected a different set of buttons, so respect that choice.
    for f, key in pairs(hidden) do
        if safe(f) and not f:IsShown() and (not special or key == "TitleBar" or key == "resize") then
            if key ~= "ProgressBar" or not (_G.ZGV and ZGV.db and ZGV.db.profile.progress == false) then f:Show() end
        end
    end
    for region, alpha in pairs(dimmed) do
        if safe(region) and region:GetAlpha() == 0 then region:SetAlpha(alpha) end
    end
    for f, previous in pairs(input) do
        if safe(f) then
            local profile = _G.ZGV and ZGV.db and ZGV.db.profile
            if previous.mouse and not (f == owner.Border and profile and profile.windowlocked) then
                f:EnableMouse(true)
            end
            if previous.wheel then f:EnableMouseWheel(true) end
        end
    end
    owner, hidden, dimmed, input = nil, nil, nil, nil
end

local function suppress(f, key)
    if f:IsShown() then
        hidden[f] = key
        f:Hide()
    end
end

-- The viewer and its parent must remain shown: Zygor uses visibility to
-- advance steps. Its border is also the parent of the guide controls.
local function fold(frame)
    local c, border = frame.Controls, frame.Border
    if not safe(frame) or not safe(border) or not safe(border.Back) then return false end
    for _, key in ipairs(controls) do if not safe(c[key]) then return false end end
    for _, key in ipairs(resizers) do if frame[key] and not safe(frame[key]) then return false end end
    if not owner then owner, hidden, dimmed, input = frame, {}, {}, {} end
    for _, f in ipairs({frame, border}) do
        local state = input[f] or {}
        input[f] = state
        if f:IsMouseEnabled() then state.mouse = true; f:EnableMouse(false) end
        if f.IsMouseWheelEnabled and f:IsMouseWheelEnabled() then state.wheel = true; f:EnableMouseWheel(false) end
    end
    -- Only texture regions get transparent. Clickable elements are really hidden.
    for _, region in ipairs({border:GetRegions()}) do
        if region:IsObjectType("Texture") and safe(region) and region:GetAlpha() > 0 then
            dimmed[region] = region:GetAlpha()
            region:SetAlpha(0)
        end
    end
    for _, key in ipairs(controls) do suppress(c[key], key) end
    for _, key in ipairs(resizers) do if frame[key] then suppress(frame[key], "resize") end end
    suppress(border.Back, "Back")
    if frame.ThinFlash and safe(frame.ThinFlash) and frame.ThinFlash:IsShown() then frame.ThinFlash:Hide() end
    return true
end

local function makeButton()
    local b = CreateFrame("Button", "NoRushFlowForeverGuide", UIParent)
    b:Hide()
    b:SetClampedToScreen(true)
    b:SetFrameStrata("MEDIUM")
    b:SetSize(370, 36)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    local shade = b:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, .24)
    b.title = Style.Text(b, 19, color.text)
    b.title:SetPoint("TOPLEFT", 10, -6)
    b.title:SetJustifyH("LEFT")
    b.title:SetWordWrap(true)
    b.detail = Style.Text(b, 15, color.muted)
    b.detail:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -4)
    b.detail:SetJustifyH("LEFT")
    b.detail:SetWordWrap(true)
    b:SetScript("OnEnter", function()
        b.title:SetTextColor(unpack(color.success))
        if GameTooltip and not expanded then
            GameTooltip:SetOwner(b, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:SetText(GetLocale()=="deDE" and "Klick für Quests · Umschalt-Klick oder Rechtsklick für Zygor" or "Click for quests · Shift-click or right-click for Zygor")
            if b.hint then GameTooltip:AddLine(b.hint, 1, 1, 1, true) end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        b.title:SetTextColor(unpack(color.text))
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function(_,mouse)
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
        if mouse=="LeftButton" and not expanded and not (IsShiftKeyDown and IsShiftKeyDown()) then UI.ToggleGuideQuests()
        else UI.ToggleGuide() end
    end)
    return b
end

local function guideRoute(z, actions)
    local distance, label = UI.GuideNavigation(z, true, actions)
    return distance, label and (publicText(label) or "")
end

local function place(b, text, detail, distance, hint, actions, travel)
    local width, x = 370, 36
    b.hint = hint
    if expanded then
        width = 204
    elseif distance then
        x, width = 76, 330
        if travel and travel ~= "" and travel ~= text and travel ~= detail then
            if not detail and actions ~= "hearth" then
                detail = travel
            else
                b.hint = hint and (hint.."\n"..travel) or travel
            end
        elseif distance ~= "" then
            detail = (detail and detail.."  ·  " or "")..Style.Hex(color.success)..distance.."|r"
        end
    end
    b.title:SetWidth(width-20)
    b.title:SetText(text)
    b.detail:SetWidth(width-20)
    b.detail:SetText(detail or "")
    b.detail:SetShown(detail ~= nil)
    if b.title.GetUnboundedStringWidth then
        local longest = math.max(b.title:GetUnboundedStringWidth(), detail and b.detail:GetUnboundedStringWidth() or 0)
        if longest > 0 then width = math.min(width, math.ceil(longest)+24) end
        b.title:SetWidth(width-20)
        b.detail:SetWidth(width-20)
    end
    local h = b.title:GetStringHeight()+12+(detail and (4+b.detail:GetStringHeight()) or 0)
    if h > 135 or h <= 12 then return false end
    b:SetSize(width, h)
    b:ClearAllPoints()
    if expanded then
        local viewer = _G.ZGV.Frame
        local top = viewer:GetTop()
        local room = top and UIParent:GetHeight()*UIParent:GetEffectiveScale()-top*viewer:GetEffectiveScale()
        local above = not room or room >= (h+6)*b:GetEffectiveScale()
        b:SetFrameStrata("HIGH")
        b:SetPoint(above and "BOTTOMLEFT" or "TOPLEFT", viewer,
            above and "TOPLEFT" or "BOTTOMLEFT", 0, above and 5 or -5)
    else
        b:SetFrameStrata("MEDIUM")
        b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -68)
        if actions == "item" and not UI.guideQuests then
            UI.PositionGuideItem(_G.ZGV, x+width+8, -68-h/2)
        elseif actions == "hearth" and not UI.guideQuests then
            -- The native travel button already covers this exact action.
            if travel then UI.PositionHearth() else UI.PositionHearth(x+width+8, -68-h/2) end
        end
    end
    return true
end

local activeTitle, activeDetail, activeDistance, activeHint, activeActions, activeStep, activePause, activeTravel
local function closeQuests()
    if not UI.guideQuests then return end
    UI.guideQuests = false
    UI.ShowQuestSummary(false)
end

local function openViewer()
    local z = _G.ZGV
    if not z or z.name ~= viewerName or not z.IsForever or not safe(z.Frame) then return end
    local profile = z.db and z.db.profile
    if not z.Frame:IsShown() or (profile and profile.enable_viewer == false) then
        if not z.SetVisible or not pcall(z.SetVisible,z,nil,true) then return end
    end
    return z.Frame:IsShown()
end

-- Mirror Zygor's own navigation without moving its toolbar.
local nav
local function positionSteps()
    -- The whole top-left micro menu reacts to hover, even when faded.
    -- Reserve two lines so ordinary step changes don't move the buttons.
    local list = UI.QuestSummaryFrame()
    nav:ClearAllPoints()
    if list then
        nav:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -10)
    else
        local height = button and button:IsShown() and button:GetHeight() or 0
        nav:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 76, -68 - math.max(58, height) - 10)
    end
end

local function stepControl(z, key)
    if not z or not z.CurrentGuide or not z.CurrentStep or z.CurrentStep.score
        or (z.loading and z.loading ~= "") or not safe(z.Frame) then return end
    local frame = z.Frame
    local control = frame.Controls and frame.Controls[key]
    local handler = frame[key.."_OnClick"]
    if safe(control) and control:IsEnabled() and type(handler) == "function" then
        return control, handler
    end
end

local function stepButton(parent, key, x, glyph, tooltip)
    local b = CreateFrame("Button", "NoRushFlowForever"..key, parent)
    b:SetSize(34, 28)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.label = Style.Text(b, 23, color.gold)
    b.label:SetPoint("CENTER", 0, 1)
    b.label:SetText(glyph)
    local highlight = b:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, .83, .46, .18)
    b:SetScript("OnEnter", function()
        local labels = _G.ZGV and _G.ZGV.L
        if not GameTooltip or not labels or not labels[tooltip] then return end
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(labels[tooltip])
        GameTooltip:Show()
    end)
    local function leave()
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    b:SetScript("OnLeave", leave)
    b:SetScript("OnHide", leave)
    b:SetScript("OnClick", function(_, mouse)
        local z = _G.ZGV
        if UI.GuideLocked() or not parent:IsVisible() or settings.compactGuide == false
            or not stepControl(z, key) then return end
        leave()
        local step = z.CurrentStep
        if not openViewer() then return end
        closeQuests()
        local control, handler = stepControl(z, key)
        if control and z.CurrentStep == step then handler(control, mouse) end
        refresh()
    end)
    return b
end

local function syncSteps(z)
    -- Zygor may apply step boundaries and group sync after drawing a row.
    for _, key in ipairs({"PrevButton", "NextButton"}) do
        local b = nav[key]
        local enabled = stepControl(z, key) ~= nil
        if b:IsEnabled() ~= enabled then
            b:SetEnabled(enabled)
            b.label:SetAlpha(enabled and 1 or .35)
        end
    end
end

local function updateSteps(z)
    local visible = diagnostic == "compact" or diagnostic == "quests"
        or (diagnostic == "viewer" and z and safe(z.Frame) and not z.Frame:IsVisible())
    if not visible or InCombatLockdown() or (editor and editor:IsShown())
        or not z.CurrentGuide or not z.CurrentStep or z.CurrentStep.score or (z.loading and z.loading ~= "")
        or not z.Frame.Controls or not z.Frame.Controls.PrevButton or not z.Frame.Controls.NextButton then
        if nav then nav:Hide() end
        return
    end
    if not nav then
        nav = CreateFrame("Frame", nil, UIParent)
        nav:SetFrameStrata("MEDIUM")
        nav:SetSize(110, 28)
        local background = nav:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(.03, .05, .06, .65)
        nav.number = Style.Text(nav, 14, color.text)
        nav.number:SetPoint("CENTER")
        nav.PrevButton = stepButton(nav, "PrevButton", 0, "‹", "frame_stepnav_prev")
        nav.NextButton = stepButton(nav, "NextButton", 76, "›", "frame_stepnav_next")
    end
    positionSteps()
    nav.number:SetText(tostring(z.CurrentStep.num or z.CurrentStepNum or ""))
    syncSteps(z)
    nav:Show()
end

-- During combat only hide our own controls. Keep the saved viewer state,
-- anchors and input settings intact until the first unlocked update.
local resumePending
local function suspend()
    diagnostic = "combat"
    closeQuests()
    if nav and nav:IsShown() then nav:Hide() end
    if button and button:IsShown() then button:Hide() end
end

local function original(special)
    closeQuests()
    if nav and diagnostic ~= "viewer" then nav:Hide() end
    if button then button:Hide() end
    activeTitle, activeDetail, activeDistance, activeHint, activeActions, activeStep, activeTravel = nil, nil, nil, nil, nil, nil, nil
    UI.GuideNavigation(_G.ZGV, false)
    restore(special)
end

local function draw(z, frame, hearth)
    if owner and owner ~= frame then original() end
    diagnostic = "viewer"
    if not frame or not safe(frame) or not frame:IsVisible() or not frame.Controls then
        expanded = false
        return original()
    end
    if editor and editor:IsShown() then
        diagnostic = "edit"
        return original()
    end
    local special = (frame.specialstate and frame.specialstate ~= "normal") or not z.CurrentGuide or not z.CurrentStep
        or z.CurrentStep.score or frame.Controls.DefaultStateButton:IsShown()
    if expanded then
        diagnostic = "details"
        original(frame.specialstate == "select" or frame.specialstate == "loading")
        local back = GetLocale() == "deDE" and "Zurück zu Flow" or "Back to Flow"
        button = button or makeButton()
        button:SetShown(place(button, back))
        return
    end
    if special then return original(frame.specialstate == "select" or frame.specialstate == "loading") end
    local text, detail, _, hint, actions = current(z, frame, hearth)
    if not text then return original() end
    diagnostic = "controls"
    button = button or makeButton()
    if not fold(frame) then return original() end
    if UI.guideQuests and actions == "hearth" and activeStep ~= z.CurrentStep then closeQuests() end
    local distance, travel = guideRoute(z, actions)
    diagnostic = "text"
    if not place(button, text, detail, distance, hint, actions, travel) then return original() end
    activeTitle, activeDetail, activeDistance, activeHint, activeActions = text, detail, distance, hint, actions
    activeStep, activePause, activeTravel = z.CurrentStep, not not z.pause, travel
    diagnostic = "compact"
    if UI.guideQuests then
        if UI.ShowQuestSummary(true,true) then
            diagnostic = "quests"
        else
            closeQuests()
        end
    end
    button:SetShown(not UI.guideQuests)
end

-- Waypoint distance and Blizzard tracker visibility can change between step
-- events. Update just these surfaces and only redraw text if distance changed.
local elapsed, lastStep = 0, nil
local function tick(_, dt)
    if resumePending and not InCombatLockdown() then
        resumePending, UI.guideSuspended = nil, nil
        return refresh()
    end
    if UI.GuideLocked() then return end
    if busy or (not activeTitle and diagnostic ~= "viewer") then return end
    elapsed = elapsed + dt
    if elapsed < .15 then return end
    elapsed = 0
    local z = _G.ZGV
    if nav and nav:IsShown() and not pcall(syncSteps, z) then nav:Hide() end
    if not activeTitle then
        if not z or z.CurrentStep ~= lastStep then refresh() end
        return
    end
    if not z or z.Frame ~= owner or z.CurrentStep ~= activeStep or activePause ~= (not not z.pause) or settings.compactGuide == false then return refresh() end
    local distance, travel = guideRoute(z, activeActions)
    if button:IsShown() and (activeDistance ~= distance or activeTravel ~= travel) then
        activeDistance, activeTravel = distance, travel
        if not place(button, activeTitle, activeDetail, distance, activeHint, activeActions, travel) then
            UI.PositionHearth()
            original()
        elseif nav and nav:IsShown() then
            positionSteps()
        end
    end
end

function UI.GuideStatus()
    local de = GetLocale()=="deDE"
    local status = de and ({start="Start", off="Guide aus", init="Viewer fehlt", viewer="Viewer inaktiv",
        pause="Guide pausiert", step="Kein lesbarer Schritt", action="Originalaktion", controls="Rahmen geschützt",
        text="Text zu lang", details="Details", quests="Quests", combat="Kampf", compact="Kurzansicht"})[diagnostic] or diagnostic
    local mode = settings.quietMode == false and (de and "Ruhe aus" or "Quiet off")
        or (de and "Ruhe an" or "Quiet on")
    return "Flow 19  ·  "..status.."  ·  "..mode..(UI.GuideNavState or "")..(UI.PlateStatus and UI.PlateStatus() or "")
end

local function watch(frame)
    if not frame or observed[frame] or not safe(frame) or not frame.Controls then return end
    if type(frame.ShowSpecialState) ~= "function" or type(frame.HookScript) ~= "function" then return end
    observed[frame] = true
    frame:HookScript("OnShow", refresh)
    frame:HookScript("OnHide", refresh)
    if frame.ThinFlash and safe(frame.ThinFlash) then
        frame.ThinFlash:HookScript("OnShow", function(f)
            if not UI.GuideLocked() and owner == frame and safe(f) then f:Hide() end
        end)
    end
    for _, method in ipairs({"ShowSpecialState", "ApplySkin", "AlignFrame", "UpdateLocking"}) do
        if type(frame[method]) == "function" then hooksecurefunc(frame, method, refresh) end
    end
end

refresh = function()
    if busy then return end
    if UI.GuideLocked() then return suspend() end
    busy = true
    local showHearth = false
    local ok = pcall(function()
        diagnostic = "off"
        local z = _G.ZGV
        if z and z.name == viewerName and z.IsForever and UI.GuideTheme then
            pcall(UI.GuideTheme, z, settings.compactGuide ~= false)
        end
        if not (z and z.name == viewerName and z.IsForever and settings.compactGuide ~= false) then
            expanded = false
            return original()
        end
        if not observed[z] and not InCombatLockdown() and type(z.DoUpdateFrame) == "function" then
            -- A skin can create or replace the viewer well after login.
            observed[z] = true
            hooksecurefunc(z, "DoUpdateFrame", function()
                -- Step rows can be rendered after the first OnShow.
                if UI.GuideLocked() or expanded or settings.compactGuide == false then return end
                -- Zygor can show the toolbar and scroll area again even
                -- when updating the same step. Reconcile after rendering.
                local c = owner and owner.Controls
                if owner ~= z.Frame or not c or activeStep ~= z.CurrentStep or activeActions == "item" or activeActions == "hearth"
                    or activePause ~= (not not z.pause) or c.Scroll:IsShown() or c.Toolbar:IsShown() then refresh() end
            end)
        end
        diagnostic = "init"
        -- The action bar can finish building after the step text.
        local bar = z.ActionBar
        if bar and not observed[bar] and not InCombatLockdown() and type(bar.ReanchorButtons) == "function" then
            observed[bar] = true
            hooksecurefunc(bar, "ReanchorButtons", function()
                if not expanded and settings.compactGuide ~= false and (diagnostic == "action" or activeActions) then refresh() end
            end)
        end
        if not editor and not InCombatLockdown() and safe(_G.EditModeManagerFrame) then
            editor = _G.EditModeManagerFrame
            editor:HookScript("OnShow", refresh)
            editor:HookScript("OnHide", refresh)
        end
        local frame = z.Frame
        if not observed[frame] and not InCombatLockdown() then watch(frame) end
        if not observed[frame] then return original() end
        lastStep = z.CurrentStep
        local hearth = hearthGoal(z)
        draw(z, frame, hearth)
        if hearth and diagnostic == "viewer" and safe(frame) and not frame:IsVisible()
            and not (editor and editor:IsShown()) and not InCombatLockdown() then
            UI.PositionHearth(UI.QuestItemPosition())
            showHearth = true
        elseif diagnostic == "compact" and activeActions == "hearth" then
            showHearth = true
        end
    end)
    if not ok or not showHearth then UI.PositionHearth() end
    if not ok then
        -- A changed viewer API must never leave the player with an empty guide.
        expanded = false
        diagnostic = diagnostic.." / API"
        pcall(original)
    end
    if ok and not pcall(updateSteps, _G.ZGV) and nav then nav:Hide() end
    busy = false
end

function UI.ToggleGuideQuests()
    if UI.GuideLocked() then return end
    if UI.guideQuests then
        closeQuests()
    elseif owner and UI.ShowQuestSummary then
        UI.guideQuests = true
    else
        return UI.ToggleGuide()
    end
    refresh()
end

function UI.OpenGuideDetails()
    if UI.GuideLocked() or not openViewer() then return end
    settings.compactGuide = true
    expanded = true
    refresh()
end

function UI.ToggleGuide()
    if UI.GuideLocked() then return end
    if not owner and not expanded and _G.ZGV then
        UI.SetGuideMode(true)
        if owner then return end
    end
    if not owner and not expanded then
        if UI.Message then UI.Message(UI.GuideStatus()) end
        return
    end
    expanded = not expanded
    refresh()
end

function UI.SetGuideMode(enabled)
    if UI.GuideLocked() then return end
    settings.compactGuide = enabled == true
    if enabled then openViewer() end
    if not enabled and UI.UseQuestSummary then UI.UseQuestSummary() end
    expanded = false
    refresh()
end

function UI.StartGuide()
    if events then return end
    events = CreateFrame("Frame")
    for _, name in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "ADDON_LOADED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "QUEST_WATCH_UPDATE",
        "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA"}) do
        pcall(events.RegisterEvent, events, name)
    end
    events:SetScript("OnUpdate", tick)
    events:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" and name ~= viewerName and name ~= "ZygorForeverSkin" and name ~= "Blizzard_EditMode" then return end
        if event == "PLAYER_REGEN_DISABLED" then
            UI.guideSuspended, resumePending = true, nil
            return suspend()
        end
        if event == "PLAYER_REGEN_ENABLED" or (event == "PLAYER_ENTERING_WORLD" and UI.guideSuspended and not InCombatLockdown()) then
            -- Let all combat-end handlers finish. Re-read the current step
            -- once, never replay clicks or stale intermediate guide updates.
            UI.guideSuspended, resumePending = true, true
            return
        end
        refresh()
        if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
            -- The skin and its viewer may be built after ADDON_LOADED.
            if not pending and C_Timer and _G.ZGV then
                pending = true
                C_Timer.After(1, function() pending = nil; refresh() end)
            end
        end
    end)
    if UI.StartQuests then
        UI.StartQuests(function() if UI.guideQuests or settings.compactGuide == false or not owner then refresh() end end)
    end
    UI.OnTargetQuestProgressChanged = refresh
    refresh()
end
end)
