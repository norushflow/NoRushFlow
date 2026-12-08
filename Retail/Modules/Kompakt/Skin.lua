local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
local K = UI.Kompakt
-- Aurora Kompakt, part two: the look of Blizzard's own frames (action buttons, player auras, chat,
-- quest tracker) and of the NoRushFlow strip and minimap. Everything here only changes how things are
-- drawn: no frame is moved, resized, hidden or re-parented, no setting or binding is written. All work
-- on foreign frames runs through UI.Foreign (pcall), so a changed template in a new patch skips that
-- piece instead of raising an error. Our own bookkeeping lives in weak tables, never on Blizzard frames.
if not K.active then return end
local Style = UI.Style
local pal = K.pal
local weak = function() return setmetatable({}, {__mode = "k"}) end

local function fade(region)
    if not region or type(region) == "function" then return end
    if region.SetAlpha then region:SetAlpha(0) end
    if region.SetVertexColor then region:SetVertexColor(0, 0, 0, 0) end
end

-- Plain SetFont (colour, shadow and flags stay) for Blizzard texts; only where Fira has the glyphs.
local function plainFont(region, size, flags)
    local file = K.FontFile()
    if not file or not region or type(region) == "function" or not region.SetFont then return end
    local _, current, currentFlags = region:GetFont()
    if not UI.Public(current) or type(current) ~= "number" then return end
    region:SetFont(file, size or current, flags or currentFlags or "")
end

---------------------------------------------------------------------------------------------------
-- Action buttons: dark square slot, thin rim, real icon cropped to the edge, readable key,
-- count and cooldown numbers. Size and position stay whatever the layout (Edit Mode) says.
---------------------------------------------------------------------------------------------------
local buttons = {
    {"ActionButton", 12}, {"MultiBarBottomLeftButton", 12}, {"MultiBarBottomRightButton", 12},
    {"MultiBarRightButton", 12}, {"MultiBarLeftButton", 12}, {"MultiBar5Button", 12},
    {"MultiBar6Button", 12}, {"MultiBar7Button", 12},
    {"StanceButton", NUM_STANCE_SLOTS or 10}, {"PetActionButton", NUM_PET_ACTION_SLOTS or 10},
}
local slotStyled = weak()

local function styleSlot(button)
    UI.Foreign(button, function(slot)
        if not slotStyled[slot] then
            slotStyled[slot] = true
            local back = slot:CreateTexture(nil, "BACKGROUND", nil, -7)
            back:SetAllPoints(slot)
            back:SetColorTexture(unpack(pal.track))
            K.Rim(slot, pal.rim, "OVERLAY", 6)
            -- Square icon: take the rounded mask off once.
            local icon = slot.icon or slot.Icon
            if icon and slot.IconMask and icon.RemoveMaskTexture then pcall(icon.RemoveMaskTexture, icon, slot.IconMask) end
        end
        fade(slot.SlotArt)
        fade(slot.SlotBackground)
        fade(slot.NormalTexture)
        if slot.GetNormalTexture then fade(slot:GetNormalTexture()) end
        local icon = slot.icon or slot.Icon
        if icon and icon.SetTexCoord then icon:SetTexCoord(.07, .93, .07, .93) end
        if slot.HotKey then K.Font(slot.HotKey, K.Size("key"), "OUTLINE") end
        if slot.Count then K.Font(slot.Count, K.Size("count"), "OUTLINE") end
        if slot.Name then K.Font(slot.Name, K.Size("small"), "OUTLINE") end
        local cooldown = slot.cooldown or slot.Cooldown
        if cooldown then
            local name = K.FontName(K.Size("cooldown"), "OUTLINE")
            if name and cooldown.SetCountdownFont then cooldown:SetCountdownFont(name) end
            if cooldown.SetSwipeColor then cooldown:SetSwipeColor(0, 0, 0, .72) end
        end
    end)
end

local function styleActionButtons()
    for _, entry in ipairs(buttons) do
        for index = 1, entry[2] do styleSlot(_G[entry[1] .. index]) end
    end
end

---------------------------------------------------------------------------------------------------
-- Player buffs and debuffs (Blizzard's own frames, kept where they are).
---------------------------------------------------------------------------------------------------
local function styleAura(button, harmful)
    UI.Foreign(button, function(aura)
        local icon = aura.Icon
        if icon and icon.SetTexCoord then icon:SetTexCoord(.07, .93, .07, .93) end
        if aura.Duration then K.Font(aura.Duration, K.Size("aura"), "OUTLINE") end
        if aura.Count then K.Font(aura.Count, K.Size("aura"), "OUTLINE") end
        -- Buffs: just the icon with the time under it, no frame. Debuffs keep Blizzard's own border,
        -- it carries the dispel colour.
        if not harmful then
            if aura.Border and type(aura.Border) ~= "function" then fade(aura.Border) end
            if aura.Duration and aura.Duration.SetShadowOffset then
                aura.Duration:SetShadowColor(0, 0, 0, .9)
                aura.Duration:SetShadowOffset(1, -1)
            end
        end
    end)
end

local function styleAuras()
    for _, entry in ipairs({{"BuffFrame", false}, {"DebuffFrame", true}}) do
        UI.Foreign(_G[entry[1]], function(frame)
            local list = frame.auraFrames
            if type(list) ~= "table" then return end
            for _, button in ipairs(list) do styleAura(button, entry[2]) end
        end)
    end
end

---------------------------------------------------------------------------------------------------
-- Chat: Fira text, flat input line. The chat settings of the game (size, colours, tabs) stay.
---------------------------------------------------------------------------------------------------
-- The small chat buttons (menu, channels, voice, social, scroll): a flat dark plate with a thin rim, the
-- icon tinted in the accent colour. Textures only; clicks, positions and secure behaviour stay.
local chatButtons = weak()
local function styleChatButton(name)
    UI.Foreign(_G[name], function(button)
        if not chatButtons[button] then
            chatButtons[button] = true
            local plate = button:CreateTexture(nil, "BACKGROUND", nil, -7)
            plate:SetAllPoints(button)
            plate:SetColorTexture(unpack(pal.plate))
            K.Rim(button, pal.rim, "BORDER", 2)
        end
        for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture"}) do
            local texture = button[getter] and button[getter](button)
            if texture and texture.SetVertexColor then
                texture:SetVertexColor(pal.accent[1], pal.accent[2], pal.accent[3])
            end
        end
        for _, key in ipairs({"FriendCount", "Count", "Text"}) do
            if type(button[key]) == "table" then plainFont(button[key]) end
        end
    end)
end
local chatButtonNames = {"ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "FriendsMicroButton", "ChatFrame1ButtonFrameUpButton",
    "ChatFrame1ButtonFrameDownButton", "ChatFrame1ButtonFrameBottomButton"}
local chatBack = weak()
local chatPlate, chatLine, chatUnderline, chatBlizzard = weak(), weak(), weak(), weak()
local MAX_CHAT = NUM_CHAT_WINDOWS or 10

-- Blizzard's green surface behind the text stays invisible: whatever the game sets (colour, opacity of
-- the chat window), the picture is held at alpha 0 again right after. The setting itself is not touched.
local function hideChatSurface(region)
    if not region or type(region) == "function" or not region.SetAlpha or chatBlizzard[region] then return end
    chatBlizzard[region] = true
    local busy
    region:SetAlpha(0)
    if hooksecurefunc then
        pcall(hooksecurefunc, region, "SetAlpha", function(self, alpha)
            if busy or alpha == 0 then return end
            busy = true
            self:SetAlpha(0)
            busy = false
        end)
    end
end

-- Own surface: dark, flat, fading out towards the right edge (no box, nothing opaque).
local function paintChatPlate(frame)
    if chatPlate[frame] then return end
    local plate = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    plate:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 4)
    plate:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -4)
    local ok = CreateColor and pcall(plate.SetGradient, plate, "HORIZONTAL",
        CreateColor(.028, .032, .040, .66), CreateColor(.028, .032, .040, 0))
    if not ok then plate:SetColorTexture(.028, .032, .040, .34) end
    chatPlate[frame] = plate
end

-- Active tab: a thin accent line under its text. The tab's own alpha (the game dims inactive tabs and
-- flashes whisper tabs) and text colours stay as they are.
local function updateChatTabs()
    for index = 1, MAX_CHAT do
        local line = chatUnderline[_G["ChatFrame" .. index .. "Tab"]]
        local frame = _G["ChatFrame" .. index]
        if line and frame then
            local selected = _G.SELECTED_CHAT_FRAME
            if selected == nil then selected = frame:IsShown() and frame or nil end
            line:SetShown(selected == frame)
        end
    end
end

local function styleChatTab(name, index)
    UI.Foreign(_G[name .. "Tab"], function(tab)
        plainFont(tab.Text or _G[name .. "TabText"])
        -- No Blizzard artwork on the tabs, only the text.
        for _, part in ipairs({"Left", "Middle", "Right", "SelectedLeft", "SelectedMiddle", "SelectedRight",
            "HighlightLeft", "HighlightMiddle", "HighlightRight", "ActiveLeft", "ActiveMiddle", "ActiveRight"}) do
            fade(_G[name .. "Tab" .. part])
        end
        if not chatUnderline[tab] then
            local line = tab:CreateTexture(nil, "OVERLAY")
            line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 8, 3)
            line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -8, 3)
            line:SetHeight(2)
            line:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], .95)
            line:Hide()
            chatUnderline[tab] = line
            if tab.HookScript then pcall(tab.HookScript, tab, "OnClick", updateChatTabs) end
        end
    end)
end

local chatHooked
local function hookChat()
    if chatHooked or not hooksecurefunc then return end
    chatHooked = true
    for _, fn in ipairs({"FCF_SelectDockFrame", "FCFDock_SelectWindow", "FCF_Tab_OnClick", "FCF_DockFrame",
        "FCF_UnDockFrame", "FCF_OpenNewWindow"}) do
        if type(_G[fn]) == "function" then pcall(hooksecurefunc, _G, fn, updateChatTabs) end
    end
    for _, fn in ipairs({"FCF_SetWindowColor", "FCF_SetWindowAlpha"}) do
        if type(_G[fn]) == "function" then
            pcall(hooksecurefunc, _G, fn, function()
                for index = 1, MAX_CHAT do hideChatSurface(_G["ChatFrame" .. index .. "Background"]) end
            end)
        end
    end
end

local function styleChat()
    hookChat()
    for _, name in ipairs(chatButtonNames) do styleChatButton(name) end
    local file = K.FontFile()
    for index = 1, MAX_CHAT do
        local name = "ChatFrame" .. index
        UI.Foreign(_G[name], function(frame)
            hideChatSurface(_G[name .. "Background"])
            paintChatPlate(frame)
            -- The main window gets a thin accent line on its left edge.
            if index == 1 and not chatBack[frame] then
                chatBack[frame] = true
                local edge = frame:CreateTexture(nil, "OVERLAY")
                edge:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 0)
                edge:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -6, 0)
                edge:SetWidth(2)
                edge:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], .7)
            end
            if file then
                plainFont(frame)
                if frame.SetShadowOffset then
                    -- Shadow on the text lines instead of a box behind them, a little air between lines.
                    frame:SetShadowColor(0, 0, 0, .95)
                    frame:SetShadowOffset(1, -1)
                end
                if frame.SetSpacing then frame:SetSpacing(3) end
            end
            -- Button column of the window: no Blizzard picture behind the buttons.
            UI.Foreign(_G[name .. "ButtonFrame"], function(strip)
                for _, region in ipairs({strip:GetRegions()}) do
                    if region.IsObjectType and region:IsObjectType("Texture") then fade(region) end
                end
                fade(strip.Background)
            end)
            styleChatTab(name, index)
            UI.Foreign(_G[name .. "EditBox"], function(box)
                for _, part in ipairs({"Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight"}) do
                    fade(_G[name .. "EditBox" .. part])
                end
                plainFont(box)
                plainFont(_G[name .. "EditBoxHeader"])
                if not chatLine[box] then
                    chatLine[box] = true
                    local back = box:CreateTexture(nil, "BACKGROUND", nil, -6)
                    back:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -2)
                    back:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 2)
                    back:SetColorTexture(unpack(pal.plate))
                    local line = box:CreateTexture(nil, "BORDER")
                    line:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT")
                    line:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT")
                    line:SetHeight(1)
                    line:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], .5)
                end
            end)
        end)
    end
    updateChatTabs()
end

---------------------------------------------------------------------------------------------------
-- Quest tracker: no header banners, Fira text, accent coloured headers.
---------------------------------------------------------------------------------------------------
local headerLine = weak()
local function styleTracker()
    local file = K.FontFile()
    if file then
        for _, name in ipairs({"ObjectiveTrackerLineFont", "ObjectiveTrackerHeaderFont", "ObjectiveFont"}) do
            local object = _G[name]
            if object and object.GetFont and object.SetFont then
                local _, size, flags = object:GetFont()
                if UI.Public(size) and type(size) == "number" then object:SetFont(file, size, flags or "") end
            end
        end
    end
    local function header(module)
        UI.Foreign(module and module.Header, function(head)
            fade(head.Background)
            if head.Text and head.Text.SetTextColor then
                head.Text:SetTextColor(pal.accent[1], pal.accent[2], pal.accent[3])
            end
            -- A thin line under the title instead of the banner.
            if not headerLine[head] then
                headerLine[head] = true
                local line = head:CreateTexture(nil, "OVERLAY")
                line:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 1)
                line:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 1)
                line:SetHeight(1)
                line:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], .45)
            end
        end)
    end
    -- The scenario/dungeon block carries its own boxed banner: flat, text only.
    UI.Foreign(ScenarioObjectiveTracker, function(scenario)
        UI.Foreign(scenario.StageBlock, function(block)
            for _, key in ipairs({"NormalBG", "FinalBG", "GlowTexture"}) do fade(block[key]) end
        end)
    end)
    UI.Foreign(ObjectiveTrackerFrame, function(tracker)
        header(tracker)
        for _, module in pairs(tracker.modules or {}) do
            if type(module) == "table" then header(module) end
        end
    end)
end

---------------------------------------------------------------------------------------------------
-- NoRushFlow's own strip and minimap frame.
---------------------------------------------------------------------------------------------------
function K.StyleLayout()
    if UI.footer then
        UI.footer:SetBackdropColor(0, 0, 0, 0)
        UI.footer:SetBackdropBorderColor(0, 0, 0, 0)
    end
    if UI.clock then K.Font(UI.clock, K.Size("name"), "OUTLINE", pal.ink) end
    -- The clock moves from the bottom strip (where the action bars are now) onto the minimap.
    if UI.clockButton then
        pcall(function()
            if not Minimap or Minimap:IsForbidden() then return end
            UI.clockButton:SetFrameStrata("HIGH")
            UI.clockButton:SetSize(64, 22)
            UI.clockButton:ClearAllPoints()
            UI.clockButton:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 2)
        end)
    end
    if UI.info then K.Font(UI.info, K.Size("key"), "", pal.muted) end
    if UI.mapBorder and UI.mapBorder.borders then
        for _, edge in ipairs(UI.mapBorder.borders) do edge:SetColorTexture(unpack(pal.rim)) end
    end
end

---------------------------------------------------------------------------------------------------
-- Blizzard frames that the preset replaces: only kept invisible (alpha locked to 0 by a post-hook that
-- re-applies it whenever the game fades them in), never hidden, reparented or changed otherwise.
-- The player/target/focus cast bars are replaced by the NoRushFlow cast bars, the expansion landing page
-- button (the blue orb) by the Omnium button in the minimap button bar.
---------------------------------------------------------------------------------------------------
local locked = weak()
local function lockHidden(name, mouse)
    UI.Foreign(_G[name], function(frame)
        if not locked[frame] then
            locked[frame] = true
            if hooksecurefunc and frame.SetAlpha then
                local busy
                hooksecurefunc(frame, "SetAlpha", function(self, alpha)
                    if busy or alpha == 0 then return end
                    busy = true
                    pcall(self.SetAlpha, self, 0)
                    busy = false
                end)
            end
        end
        frame:SetAlpha(0)
        if mouse and frame.EnableMouse then frame:EnableMouse(false) end
        -- Parts that ignore their parent's alpha (flash, spark, border) would stay visible: make them follow it.
        local function follow(part)
            if part.SetIgnoreParentAlpha then pcall(part.SetIgnoreParentAlpha, part, false) end
        end
        if frame.GetRegions then for _, region in ipairs({frame:GetRegions()}) do follow(region) end end
        if frame.GetChildren then
            for _, child in ipairs({frame:GetChildren()}) do
                follow(child)
                if child.GetRegions then for _, region in ipairs({child:GetRegions()}) do follow(region) end end
            end
        end
    end)
end
local function replaceNative()
    for _, name in ipairs({"PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "TargetFrameSpellBar",
        "FocusFrameSpellBar"}) do
        lockHidden(name, false)
    end
    -- Only while the button bar (and with it the Omnium button) exists.
    local strip = UI.MinimapBar
    if strip and strip.IsEnabled and strip.IsEnabled() then lockHidden("ExpansionLandingPageMinimapButton", true) end
end

---------------------------------------------------------------------------------------------------
-- Damage and healing meters: bottom-aligned with the minimap, slightly indented to its left. Healing
-- (window 2) is the right one, next to the minimap; damage (window 1) stands left of it. The chain only
-- runs one way (damage -> healing -> minimap), so no anchor can depend on the frame it hangs from.
-- Plain frames, set at load (never in combat).
---------------------------------------------------------------------------------------------------
function K.PlaceMeters()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    if not damage or not healing or not Minimap or InCombatLockdown() then return end
    healing:ClearAllPoints()
    healing:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMLEFT", -14, 0)
    damage:ClearAllPoints()
    damage:SetPoint("BOTTOMRIGHT", healing, "BOTTOMLEFT", -8, 0)
end
-- The Meters module calls this when it creates its windows.
NRF.PlaceMeters = K.PlaceMeters

-- The bag window's BOTTOMRIGHT: with a meter window open it hangs 8 px above the right meter window (the
-- one next to the minimap, right edges flush; that also clears the left one, the bag grows leftwards).
-- With no meter window open it stands directly left of the minimap, bottom edges flush, 14 px apart.
-- Returns the frame, its point and the offsets, or nil without a minimap.
function K.BagAnchor()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    local open = (damage and damage:IsShown()) or (healing and healing:IsShown())
    if open and healing then return healing, "TOPRIGHT", 0, 8 end
    if open and damage then return damage, "TOPRIGHT", 0, 8 end
    if not Minimap then return nil end
    return Minimap, "BOTTOMLEFT", -14, 0
end
NRF.KompaktBagAnchor = K.BagAnchor

---------------------------------------------------------------------------------------------------
-- Dungeon Transmog badge: sits under the minimap (below the lowest XP bar), where the minimap button bar
-- used to hang, right-aligned with the map.
---------------------------------------------------------------------------------------------------
function K.PlaceTransmog()
    local transmog = NRF.Transmog
    local badge = transmog and transmog.badge
    if not badge or not Minimap then return end
    UI.Foreign(Minimap, function(map)
        local anchor = map
        local manager = StatusTrackingBarManager
        if manager and manager.barContainers then
            for _, container in ipairs(manager.barContainers) do
                local shown = container:IsShown()
                if UI.Public(shown) and shown then anchor = container end
            end
        end
        badge:ClearAllPoints()
        badge:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, anchor == map and -5 or -4)
    end)
end
-- The shared Transmog module calls this when it creates the badge (addon table, not a component).
NRF.PlaceTransmogBadge = K.PlaceTransmog

---------------------------------------------------------------------------------------------------
-- Bar 4 and the micro menu only show while the mouse is over them (or while something is dragged,
-- or Edit Mode is open). Only the alpha of the frames changes; they stay clickable and keep their layout.
---------------------------------------------------------------------------------------------------
local hoverTargets = {"MultiBarRight", "MicroMenuContainer"}
local hoverAlpha = weak()
local hoverFrame = CreateFrame("Frame")
local hoverClock = 0
hoverFrame:SetScript("OnUpdate", function(_, elapsed)
    hoverClock = hoverClock + elapsed
    if hoverClock < .05 then return end
    hoverClock = 0
    local holding = GetCursorInfo and GetCursorInfo() ~= nil
    local editing = EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown()
    for _, name in ipairs(hoverTargets) do
        UI.Foreign(_G[name], function(frame)
            local over = frame:IsMouseOver(8, -8, -8, 8)
            local show = (UI.Public(over) and over) or holding or editing
            local current = hoverAlpha[frame] or frame:GetAlpha()
            if not UI.Public(current) or type(current) ~= "number" then current = 1 end
            local target = show and 1 or 0
            if current ~= target then
                current = show and math.min(1, current + .25) or math.max(0, current - .12)
                frame:SetAlpha(current)
            end
            hoverAlpha[frame] = current
        end)
    end
end)

---------------------------------------------------------------------------------------------------
-- Tooltip health bar: Blizzard hangs the unit health bar below the tooltip as a thick green strip. In the
-- preset it is a thin line inside the lower edge of the frame, and it is only visible while a unit
-- tooltip is shown (item, bag and spell tooltips and a hidden tooltip never leave it behind). Only the
-- drawing of the bar changes (anchor, height, alpha); health values and colours stay Blizzard's.
---------------------------------------------------------------------------------------------------
K.TOOLTIP_BAR_HEIGHT = 3
local tooltipHooked = weak()
local function tooltipBar(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    return tooltip.StatusBar or (type(name) == "string" and _G[name .. "StatusBar"]) or nil
end
local function showsUnit(tooltip)
    local shown = tooltip:IsShown()
    if not UI.Public(shown) or not shown then return false end
    local _, unit = tooltip:GetUnit()
    return UI.Public(unit) and type(unit) == "string" and unit ~= ""
end
local function styleTooltipBar(tooltip)
    UI.Foreign(tooltip, function(native)
        local bar = tooltipBar(native)
        if not bar or type(bar) == "function" then return end
        UI.Foreign(bar, function(strip)
            local visible = showsUnit(native)
            strip:SetAlpha(visible and 1 or 0)
            if not visible then return end
            strip:ClearAllPoints()
            strip:SetPoint("BOTTOMLEFT", native, "BOTTOMLEFT", 5, 4)
            strip:SetPoint("BOTTOMRIGHT", native, "BOTTOMRIGHT", -5, 4)
            strip:SetHeight(K.TOOLTIP_BAR_HEIGHT)
            strip:SetFrameLevel(native:GetFrameLevel() + 2)
            for _, key in ipairs({"Background", "BG", "bg", "TextString", "LeftText", "RightText", "Border"}) do fade(strip[key]) end
        end)
    end)
end
local function hookTooltipBars()
    for _, name in ipairs({"GameTooltip", "ItemRefTooltip", UI.TooltipName or "NoRushFlowUIDesignTooltip"}) do
        UI.Foreign(_G[name], function(tooltip)
            if tooltipHooked[tooltip] then return end
            tooltipHooked[tooltip] = true
            for _, script in ipairs({"OnShow", "OnHide", "OnTooltipCleared"}) do
                pcall(tooltip.HookScript, tooltip, script, styleTooltipBar)
            end
        end)
    end
    local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if not K.tooltipDataHooked and unitType and TooltipDataProcessor
        and type(TooltipDataProcessor.AddTooltipPostCall) == "function" then
        K.tooltipDataHooked = true
        TooltipDataProcessor.AddTooltipPostCall(unitType, styleTooltipBar)
    end
end

local function run(fn)
    local ok = pcall(fn)
    return ok
end

function K.ApplySkin()
    run(styleActionButtons)
    run(styleAuras)
    run(styleChat)
    run(styleTracker)
    run(replaceNative)
    run(hookTooltipBars)
end

-- Bars change with stances, vehicles and specialisations; auras change all the time (one pass per
-- quarter second at most). Both only repaint.
local pending = {}
local function later(key, fn, delay)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(delay, function()
        pending[key] = nil
        if UI.started then run(fn) end
    end)
end
local events = CreateFrame("Frame")
for _, event in ipairs({"UPDATE_SHAPESHIFT_FORMS", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_VEHICLE_ACTIONBAR", "PLAYER_SPECIALIZATION_CHANGED", "QUEST_LOG_UPDATE"}) do
    pcall(events.RegisterEvent, events, event)
end
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
events:SetScript("OnEvent", function(_, event)
    if event == "UNIT_AURA" then later("auras", styleAuras, .25)
    elseif event == "QUEST_LOG_UPDATE" then later("tracker", styleTracker, .5)
    else later("bars", styleActionButtons, .3) end
end)
end)
