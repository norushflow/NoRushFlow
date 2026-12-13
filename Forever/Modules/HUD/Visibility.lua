local _, Project = ...
Project.Register("Forever", "UI", function(_, UI, config)
local settings = config.account.ui
local WAIT, FADE, DIM = 3, .16, 0
local normal = "[petbattle] hide; [vehicleui] hide; show"
-- Only our own unit buttons can disappear completely. Blizzard can show them
-- securely on a surprise pull before the add-on receives its combat event.
local resting = "[petbattle] hide; [vehicleui] hide; [combat][@target,exists][group] show; hide"
local restingSelf = "[petbattle] hide; [vehicleui] hide; [combat][group] show; hide"
local rows = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
    "StanceBar", "StanceBarFrame",
    "PetActionBar", "PetActionBarFrame", "MultiCastActionBarFrame", "TotemFrame"}
local petNormal = "[petbattle] hide; [vehicleui] hide; [@pet,exists] show; hide"
local petRest = "[petbattle][vehicleui] hide; [@pet,exists,combat][@pet,exists,group] show; hide"
local replacements = {Bartender4 = true, Dominos = true, ElvUI = true}
local specialBars = {"HasVehicleActionBar", "HasOverrideActionBar", "HasTempShapeshiftActionBar", "HasPossessBar"}
local watcher, hover, restingDriver, polling
local selfHidden = false
local idle, poll = 0, 0
local changed = {}

-- A restricted answer always keeps the HUD visible. Never compare a secret
-- health or power number, even briefly during an encounter transition.
local function active(value)
    return not UI.Public(value) or value
end

local function full(value, maximum)
    return UI.Public(value) and UI.Public(maximum) and type(value) == "number"
        and type(maximum) == "number" and maximum > 0 and value >= maximum
end

local function shown(frame)
    return active(frame:IsShown())
end

local function debuffVisible()
    local check = C_Secrets and C_Secrets.ShouldAurasBeSecret
    local restricted = check and active(check())
    if restricted and not DebuffFrame then return true end
    if not restricted and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and (check or not issecretvalue) then
        return active(C_UnitAuras.GetAuraDataByIndex("player", 1, "HARMFUL"))
    end
    -- Some Forever builds lack the aura access predicate. On a client with
    -- secret values, observe the native debuff buttons instead of querying data.
    if DebuffButton1 then
        local ok, visible = UI.Foreign(DebuffButton1, shown)
        if not ok or visible then return true end
    end
    if DebuffFrame then
        local ok, visible = UI.Foreign(DebuffFrame, function(frame)
            if restricted and type(frame.auraFrames)~="table" then return true end
            for _, button in pairs(frame.auraFrames or {}) do
                local readable, present = UI.Foreign(button, shown)
                if not readable or present then return true end
            end
        end)
        return not ok or visible
    end
end

local function inGroup()
    if IsInGroup then return active(IsInGroup()) end
    local count = GetNumGroupMembers()
    return not UI.Public(count) or count ~= 0
end

local function vitals()
    if not full(UnitHealth("player"), UnitHealthMax("player")) then return false end
    if UI.pet and active(UnitExists("pet")) then
        if not full(UnitHealth("pet"),UnitHealthMax("pet")) then return false end
    end
    local power = UnitPowerType("player")
    if not UI.Public(power) or type(power) ~= "number" then return false end
    -- Mana, focus and energy recover towards full. Rage does not.
    if power == 0 or power == 2 or power == 3 then
        local current, maximum = UnitPower("player"), UnitPowerMax("player")
        if not UI.Public(current) or not UI.Public(maximum) then return false end
        -- Some units have a mana token but no resource pool at all.
        if not (current == 0 and maximum == 0) and not full(current, maximum) then return false end
    end
    return not debuffVisible()
end

-- The native keys are independent of whether the unit readout can rest.
-- With a friendly NPC selected retain both unit frames and fade only the keys.
local unitRest, reason = false, "start"
local function canRest()
    if UI.partyPreview and UI.partyPreview:IsShown() then reason = "party preview"; return false end
    reason = "target"
    local exists = UnitExists("target")
    if not UI.Public(exists) then return false end
    local self = exists and UnitIsUnit and UnitIsUnit("target", "player")
    if not UI.Public(self) then return false end
    local npc = exists and not self
    if npc then
        if not UnitIsFriend or not UnitIsPlayer or not UnitCanAttack then return false end
        local friend = UnitIsFriend("player","target")
        if not UI.Public(friend) or not friend or active(UnitIsPlayer("target"))
            or active(UnitCanAttack("player","target")) then return false end
    end
    reason = "focus / group"
    if active(UnitExists("focus")) or inGroup() then return false end
    reason = "combat / cast"
    if (UnitAffectingCombat and active(UnitAffectingCombat("player")))
        or (UI.pet and UnitAffectingCombat and UnitExists("pet") and active(UnitAffectingCombat("pet")))
        or (UnitIsDeadOrGhost and active(UnitIsDeadOrGhost("player")))
        or active(UnitCastingInfo("player")) or active(UnitChannelInfo("player")) then return false end
    reason = "special"
    for _, name in ipairs(specialBars) do
        if _G[name] and active(_G[name]()) then return false end
    end
    local ok, healthy = pcall(vitals)
    return true, not not self, not npc and ok and healthy
end

-- WoW's macro conditionals don't distinguish selecting yourself from another
-- friendly player. Only touch our own unit drivers outside combat. While a
-- self-target is folded, combat itself must immediately re-enable real targets
-- even if the player switches targets during lockdown.
local function syncTarget(hide)
    if hide == selfHidden or InCombatLockdown() then return end
    local condition = hide and ",combat" or ""
    for _, unit in ipairs({"target", "targettarget"}) do
        if UI[unit] then
            RegisterStateDriver(UI[unit], "visibility",
                "[petbattle] hide; [@"..unit..",exists"..condition.."] show; hide")
        end
    end
    selfHidden = hide
    if restingDriver then
        RegisterStateDriver(UI.player, "visibility", selfHidden and restingSelf or resting)
    end
end

local function ourBars()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if loaded then
        for name in pairs(replacements) do if loaded(name) then return false end end
    end
    return true
end

local function over(frame)
    local visible = frame:IsVisible()
    if not UI.Public(visible) then return true end
    return visible and active(frame:IsMouseOver(20, -20, -20, 20))
end

local function interacting()
    for _, frame in ipairs(UI.cooldownFrames or {}) do if over(frame) then return true end end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if not UI.Public(focus) then return true end
    local typing = focus and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() == focus
    if (GetCursorInfo and active(GetCursorInfo())) or (focus and not typing) or over(hover) then return true end
    if EditModeManagerFrame then
        local ok, open = UI.Foreign(EditModeManagerFrame, shown)
        if not ok or open then return true end
    end
    if MultiCastFlyoutFrame then
        local ok, open = UI.Foreign(MultiCastFlyoutFrame, shown)
        if ok and open then return true end
    end
    -- Edit Mode can move the native action bars far away from combatAnchor.
    -- Wake on the actual rows, never on a vacant rectangle in the world.
    for _, name in ipairs(rows) do
        local frame = _G[name]
        if frame then
            local ok, inside = UI.Foreign(frame, over)
            if not ok or inside then return true end
        end
    end
    if Project.foreverConsumableBars then
        for _, bar in ipairs(Project.foreverConsumableBars) do
            if bar.handle:IsShown() or over(bar) then return true end
        end
    end
end

-- Leave mouse handling, native visibility drivers, bindings and layout alone.
-- Capture the exact incoming opacity, including a user's custom bar opacity.
-- An intervening write by a different owner ends our fade for this cycle.
local function dim(frame, minimum)
    local current = frame:GetAlpha()
    if not UI.Public(current) or type(current) ~= "number" then return end
    local state = changed[frame]
    if not state then
        if current <= minimum then return end
        state = {original = current, expected = current}
        changed[frame] = state
    elseif not state.expected or math.abs(current - state.expected) > .005 then
        state.expected = nil
        return
    end
    local fraction = math.min((idle - WAIT) / FADE, 1)
    local alpha = state.original + (minimum - state.original) * fraction
    frame:SetAlpha(alpha)
    state.expected = alpha
end

local function restore(frame)
    local state = changed[frame]
    if state.expected then
        local current = frame:GetAlpha()
        if not UI.Public(current) or type(current) ~= "number" then return end
        if math.abs(current - state.expected) <= .005 then frame:SetAlpha(state.original) end
    end
    changed[frame] = nil
end

-- Keep the three linked rows readable but subdued even on a pull. Quiet
-- mode fades from this level and restores it when the bars wake up.
local dockOpacity = {}
local function applyDockAlpha(frame)
    local alpha = frame:GetAlpha()
    if not UI.Public(alpha) or type(alpha)~="number" or changed[frame] then return end
    local previous = dockOpacity[frame]
    if not previous or math.abs(alpha-previous.dim)>.005 then
        previous = {original=alpha,dim=math.min(.25,alpha)}
        dockOpacity[frame] = previous
    end
    if alpha~=previous.dim then frame:SetAlpha(previous.dim) end
end
local function restoreDockAlpha(frame)
    local alpha = frame:GetAlpha()
    local previous = dockOpacity[frame]
    if UI.Public(alpha) and type(alpha)=="number" and math.abs(alpha-previous.dim)<=.005 then
        frame:SetAlpha(previous.original)
    end
end
function UI.SetCooldownBarOpacity(enabled)
    if enabled then
        UI.Foreign(MainActionBar,applyDockAlpha)
        UI.Foreign(MultiBarBottomLeft,applyDockAlpha)
        UI.Foreign(MultiBarBottomRight,applyDockAlpha)
    else
        for frame in pairs(dockOpacity) do
            UI.Foreign(frame,restoreDockAlpha)
            dockOpacity[frame] = nil
        end
    end
end

local function wake()
    idle, poll = 0, 0
    for frame in pairs(changed) do
        UI.Foreign(frame, restore)
    end
    if UI.cooldownFrames then UI.SetCooldownBarOpacity(true) end
    if restingDriver and not InCombatLockdown() then
        RegisterStateDriver(UI.player, "visibility", normal)
        if UI.pet then RegisterStateDriver(UI.pet,"visibility",petNormal) end
        restingDriver = nil
    end
end

UI.WakeCooldowns = wake
UI.NativeActionBars = ourBars

local function fade(frame)
    dim(frame, DIM)
end
local function soften(frame) dim(frame, .30) end

local function update(_, elapsed)
    if InCombatLockdown() then return end
    poll = poll + elapsed
    -- In the dim state react in the same frame the cursor enters the margin.
    if idle < WAIT and poll < .05 then return end
    local ok, busy = pcall(interacting)
    if not ok or busy then reason = ok and "mouse / input" or "mouse API"; wake(); return end
    reason = "idle"
    local before = idle
    idle, poll = idle + poll, 0
    if idle < WAIT or before >= WAIT + FADE then return end
    if unitRest then UI.Foreign(UI.player, soften) end
    for _, frame in ipairs(UI.cooldownFrames or {}) do UI.Foreign(frame, fade) end
    if ourBars() then
        for _, name in ipairs(rows) do UI.Foreign(_G[name], fade) end
    end
    if Project.foreverConsumableBars then
        for _, bar in ipairs(Project.foreverConsumableBars) do
            UI.Foreign(bar, fade)
        end
    end
    if unitRest and idle >= WAIT + FADE then
        RegisterStateDriver(UI.player, "visibility", selfHidden and restingSelf or resting)
        if UI.pet then RegisterStateDriver(UI.pet,"visibility",petRest) end
        restingDriver = true
    end
end

local retryAfter = {
    PLAYER_REGEN_ENABLED = true, PLAYER_ENTERING_WORLD = true,
    UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_SPELLCAST_EMPOWER_STOP = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_INTERRUPTED = true,
}
local retryPending
local function refresh(_, event, name)
    if event == "ADDON_LOADED" and not replacements[name] then return end
    local ok, calm, self, healthy
    reason = "combat / off"
    if settings.quietMode ~= false and event ~= "PLAYER_REGEN_DISABLED" and not InCombatLockdown() then
        ok, calm, self, healthy = pcall(canRest)
    end
    if unitRest ~= (healthy == true) then wake() end
    unitRest = healthy == true
    syncTarget(self == true and unitRest)
    if not ok or not calm or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD"
        or event == "ADDON_LOADED" then wake() end
    -- No polling for health/auras. Mouse checks run only while resting is possible.
    local nextPoll = ok and calm and update or nil
    if nextPoll ~= polling then
        watcher:SetScript("OnUpdate", nextPoll)
        polling = nextPoll
    end
    -- Some builds still report the last cast or restricted auras in the stop
    -- event. Recheck once after it settles instead of polling while busy.
    if (not nextPoll or not unitRest) and retryAfter[event] and not retryPending and settings.quietMode ~= false
        and C_Timer and C_Timer.After then
        retryPending = true
        C_Timer.After(.25, function() retryPending = nil; refresh() end)
    end
end

function UI.RestStatus()
    if GetLocale and GetLocale()=="deDE" then
        local state = ({["mouse / input"]="Maus oder Eingabe",["mouse API"]="Mausprüfung",idle="Wartezeit",
            ["focus / group"]="Fokus oder Gruppe",["combat / cast"]="Kampf oder Zauber",target="Ziel",
            ["combat / off"]="Kampf oder aus",special="Sonderleiste"})[reason]
        return "Leisten · "..(idle >= WAIT+FADE and "Ruhe" or state or reason)
    end
    return "Bars "..(idle >= WAIT+FADE and (unitRest and "hidden" or "hidden / units") or reason)
end

function UI.SetQuietMode(enabled)
    if InCombatLockdown() then return end
    settings.quietMode = enabled == true
    if watcher then refresh() end
    if UI.RefreshChat then UI.RefreshChat() end
end

function UI.StartVisibility()
    if watcher or InCombatLockdown() then return end
    local ok, compact
    if UI.StartPack then ok, compact = pcall(UI.StartPack) end
    if not ok or not compact then rows[#rows+1] = "BagsBar" end
    watcher = CreateFrame("Frame")
    -- A mouse-transparent sibling keeps measuring the player's chosen position
    -- even when the secure player button itself is hidden.
    hover = CreateFrame("Frame", nil, UIParent)
    if not hover.SetAllPoints then return end
    hover:SetAllPoints(UI.player)
    for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "PLAYER_TARGET_CHANGED", "UPDATE_FACTION", "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE", "ADDON_LOADED",
        "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "UPDATE_BONUS_ACTIONBAR",
        "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_POSSESS_BAR", "UPDATE_SHAPESHIFT_FORM"}) do
        -- Vehicle and empowered-cast events can be absent on classic builds.
        pcall(watcher.RegisterEvent, watcher, event)
    end
    for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
        "UNIT_DISPLAYPOWER", "UNIT_AURA", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_EMPOWER_START",
        "UNIT_SPELLCAST_EMPOWER_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED"}) do
        pcall(watcher.RegisterUnitEvent, watcher, event, "player")
    end
    if UI.pet then
        for _,event in ipairs({"UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_FLAGS"}) do
            pcall(watcher.RegisterUnitEvent,watcher,event,"player","pet")
        end
        pcall(watcher.RegisterUnitEvent,watcher,"UNIT_PET","player")
        pcall(watcher.RegisterEvent,watcher,"PET_BAR_UPDATE")
    end
    UI.PartyPreviewChanged = refresh
    watcher:SetScript("OnEvent", refresh)
    refresh()
end
end)
