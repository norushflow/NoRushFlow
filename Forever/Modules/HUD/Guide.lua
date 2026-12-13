local _, Project = ...
-- An optional, presentation-only adapter. No guide data is parsed from files or
-- stored. Zygor still chooses the current step, its route and all quest actions.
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

local function interactive(goal)
    return not primary[goal.action] or goal.useitem or goal.script or goal.macrosrc
        or goal.image or goal.button or goal.castspell or goal.castspellid or goal.extraaction
        or goal.petaction or goal.loadguide or goal.next or goal.buttonicon
end

-- A use step can stay compact if Zygor already provides the matching item
-- button outside the viewer. Never synthesize or modify a secure action.
local function hasItemButton(z, goal)
    if goal.action ~= "use" and goal.action ~= "useany" then return false end
    local item, bar = goal.itemid or goal.item, z.ActionBar
    if not item or not bar or not bar.Frame or not bar.Active or z.db.profile.enable_actionbar == false
        or goal.script or goal.macrosrc or goal.extraaction or goal.petaction or goal.castspell
        or goal.castspellid or goal.loadguide or goal.next or goal.image then return false end
    for _, key in ipairs(bar.Buttons or {}) do
        if not key:IsForbidden() and (key:IsShown() or InCombatLockdown()) then
            local id = key:GetAttribute("itemid")
            if UI.Public(id) and id == item then return true end
        end
    end
    return false
end

-- Consider only the rendered current step. Tooltips are context, stickies are
-- parallel objectives and subsequent steps must never outrank the active one.
local function current(z, frame)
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
                local item = hasItemButton(z, goal)
                if interactive(goal) and not item then diagnostic = "action"; return end
                local text = publicText(line.label)
                if not text then return end
                local action = goal.action
                if item then
                    if itemText and itemText ~= text then diagnostic = "action"; return end
                    itemText, actions = text, "item"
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

local function place(b, text, detail, distance, hint, actions)
    local width, x = 370, 36
    b.hint = hint
    if expanded then
        width = 204
    elseif distance then
        x, width = 76, 330
        if distance ~= "" then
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
        end
    end
    return true
end

local activeTitle, activeDetail, activeDistance, activeHint, activeActions, activeStep, activePause
local function closeQuests()
    if not UI.guideQuests then return end
    UI.guideQuests = false
    UI.ShowQuestSummary(false)
end

local function original(special)
    closeQuests()
    if button then button:Hide() end
    activeTitle, activeDetail, activeDistance, activeHint, activeActions, activeStep = nil, nil, nil, nil, nil, nil
    UI.GuideNavigation(_G.ZGV, false)
    restore(special)
end

local function draw(z, frame)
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
    local combat = InCombatLockdown()
    if not owner and combat then return original() end
    local text, detail, _, hint, actions = current(z, frame)
    if not text then return original() end
    diagnostic = "controls"
    button = button or makeButton()
    if not fold(frame) then return original() end
    -- Combat always clears the step, even for an unrelated enemy. Leave
    -- native routing docked so its title does not reappear over the tracker.
    if combat then closeQuests() end
    local visible = not combat
    local distance = UI.GuideNavigation(z, true, actions)
    diagnostic = "text"
    if not place(button, text, detail, distance, hint, actions) then return original() end
    activeTitle, activeDetail, activeDistance, activeHint, activeActions = text, detail, distance, hint, actions
    activeStep, activePause = z.CurrentStep, not not z.pause
    diagnostic = visible and "compact" or "combat"
    if UI.guideQuests then
        if UI.ShowQuestSummary(true,true) then
            diagnostic = "quests"
            visible = false
        else
            closeQuests()
        end
    end
    button:SetShown(visible)
end

-- Waypoint distance and Blizzard tracker visibility can change between step
-- events. Update just these surfaces and only redraw text if distance changed.
local elapsed = 0
local function tick(_, dt)
    if not activeTitle or busy then return end
    elapsed = elapsed + dt
    if elapsed < .15 then return end
    elapsed = 0
    local z = _G.ZGV
    if not z or z.Frame ~= owner or z.CurrentStep ~= activeStep or activePause ~= (not not z.pause) or settings.compactGuide == false then return refresh() end
    local distance = UI.GuideNavigation(z, true, activeActions)
    if button:IsShown() and activeDistance ~= distance then
        activeDistance = distance
        if not place(button, activeTitle, activeDetail, distance, activeHint, activeActions) then original() end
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
            if owner == frame and safe(f) then f:Hide() end
        end)
    end
    for _, method in ipairs({"ShowSpecialState", "ApplySkin", "AlignFrame", "UpdateLocking"}) do
        if type(frame[method]) == "function" then hooksecurefunc(frame, method, refresh) end
    end
end

refresh = function()
    if busy then return end
    busy = true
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
                if expanded or settings.compactGuide == false then return end
                -- Zygor can show the toolbar and scroll area again even
                -- when updating the same step. Reconcile after rendering.
                local c = owner and owner.Controls
                if owner ~= z.Frame or not c or activeStep ~= z.CurrentStep or activeActions == "item"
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
        draw(z, frame)
    end)
    if not ok then
        -- A changed viewer API must never leave the player with an empty guide.
        expanded = false
        diagnostic = diagnostic.." / API"
        pcall(original)
    end
    busy = false
end

function UI.ToggleGuideQuests()
    if InCombatLockdown() then return end
    if UI.guideQuests then
        closeQuests()
    elseif owner and UI.ShowQuestSummary then
        UI.guideQuests = true
    else
        return UI.ToggleGuide()
    end
    refresh()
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

function UI.OpenGuideDetails()
    if InCombatLockdown() or not openViewer() then return end
    settings.compactGuide = true
    expanded = true
    refresh()
end

function UI.ToggleGuide()
    if not owner and not expanded and _G.ZGV and not InCombatLockdown() then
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
    if InCombatLockdown() then return end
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
        "ADDON_LOADED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "QUEST_WATCH_UPDATE"}) do
        pcall(events.RegisterEvent, events, name)
    end
    events:SetScript("OnUpdate", tick)
    events:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" and name ~= viewerName and name ~= "ZygorForeverSkin" and name ~= "Blizzard_EditMode" then return end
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
