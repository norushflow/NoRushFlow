local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
local Style = UI.Style
local Aurora = NRF.AuroraMenu(Style)
local Color = Aurora.Color
local Palette = Aurora.Palette
local function soft(color, alpha) return {color[1], color[2], color[3], alpha} end
local FULL, CHARGING, SPEED = soft(Palette.frost, .8), soft(Palette.amber, .7), soft(Palette.rimBright, .6)
local WIDTH, SEGMENT_HEIGHT, SPEED_HEIGHT, PAD, GAP = 190, 6, 3, 4, 3
local MAX_SEGMENTS, SPEED_MAX, BASE_SPEED = 6, 1100, 7
-- Die Vigor-Aufladungen hängen an den Himmelsreiten-Fähigkeiten (Vorwärtsschub,
-- Himmelwärts, Wirbelschub). Die erste Fähigkeit mit Aufladungen zählt.
local CHARGE_SPELLS = {372608, 372610, 361584}
local function number(value) return UI.Public(value) and type(value) == "number" end

local function readCharges()
    if not (C_Spell and C_Spell.GetSpellCharges) then return end
    for _, id in ipairs(CHARGE_SPELLS) do
        local ok, info = pcall(C_Spell.GetSpellCharges, id)
        if ok and UI.Public(info) and type(info) == "table" then
            local current, maximum = info.currentCharges, info.maxCharges
            if number(current) and number(maximum) and maximum > 0 then
                local start, duration = info.cooldownStartTime, info.cooldownDuration
                if not (number(start) and number(duration)) then start, duration = 0, 0 end
                return current, math.min(MAX_SEGMENTS, math.floor(maximum)), start, duration
            end
        end
    end
end

local function readGliding()
    if not (C_PlayerInfo and C_PlayerInfo.GetGlidingInfo) then return false, 0 end
    local ok, _, canGlide, speed = pcall(C_PlayerInfo.GetGlidingInfo)
    if not ok or not UI.Public(canGlide) or canGlide ~= true then return false, 0 end
    if not number(speed) or speed < 0 then speed = 0 end
    return true, speed
end

function UI.CreateSkyriding()
    if UI.skyriding then return UI.skyriding end
    local bar = UI.Panel(UIParent, WIDTH, PAD * 2 + SEGMENT_HEIGHT + GAP + SPEED_HEIGHT)
    bar:SetFrameStrata("MEDIUM")
    bar:SetBackdropColor(Color.background[1], Color.background[2], Color.background[3], .55)
    bar:SetBackdropBorderColor(Color.border[1], Color.border[2], Color.border[3], .5)
    bar:EnableMouse(false)
    bar:Hide()

    bar.segments = {}
    for i = 1, MAX_SEGMENTS do
        local segment = CreateFrame("StatusBar", nil, bar)
        segment:SetStatusBarTexture(Style.WHITE)
        segment:SetMinMaxValues(0, 1)
        local track = segment:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(segment)
        track:SetColorTexture(unpack(Color.inset))
        bar.segments[i] = segment
    end
    local function layout(count)
        if bar.count == count then return end
        local width = (WIDTH - PAD * 2 - (count - 1) * GAP) / count
        for i, segment in ipairs(bar.segments) do
            if i <= count then
                segment:ClearAllPoints()
                segment:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD + (i - 1) * (width + GAP), -PAD)
                segment:SetSize(width, SEGMENT_HEIGHT)
                segment:Show()
            else segment:Hide() end
        end
        bar.count = count
    end

    bar.speed = CreateFrame("StatusBar", nil, bar)
    bar.speed:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", PAD, PAD)
    bar.speed:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -PAD, PAD)
    bar.speed:SetHeight(SPEED_HEIGHT)
    bar.speed:SetStatusBarTexture(Style.WHITE)
    bar.speed:SetStatusBarColor(unpack(SPEED))
    bar.speed:SetMinMaxValues(0, SPEED_MAX)
    local speedTrack = bar.speed:CreateTexture(nil, "BACKGROUND")
    speedTrack:SetAllPoints(bar.speed)
    speedTrack:SetColorTexture(unpack(Color.inset))
    bar.speedText = UI.Text(bar, "small", "LEFT", nil, 0, 0, Color.muted)
    bar.speedText:ClearAllPoints()
    bar.speedText:SetPoint("LEFT", bar, "RIGHT", 6, 0)

    local function update()
        local gliding, speed = readGliding()
        if bar.preview then gliding, speed = true, bar.previewSpeed or 0 end
        if not gliding then return end
        local percent = speed / BASE_SPEED * 100
        bar.speed:SetValue(percent)
        bar.speedText:SetFormattedText("%d%%", percent + .5)
        local current, maximum, start, duration = readCharges()
        if bar.preview and not current then current, maximum, start, duration = 4, 6, GetTime() - 2, 6 end
        if not current then
            layout(bar.count or MAX_SEGMENTS)
            for _, segment in ipairs(bar.segments) do segment:SetValue(0) end
            return
        end
        layout(maximum)
        local fraction = 0
        if duration > 0 then fraction = math.max(0, math.min(1, (GetTime() - start) / duration)) end
        for i = 1, maximum do
            local segment = bar.segments[i]
            if i <= current then
                segment:SetStatusBarColor(unpack(FULL))
                segment:SetValue(1)
            elseif i == current + 1 then
                segment:SetStatusBarColor(unpack(CHARGING))
                segment:SetValue(fraction)
            else segment:SetValue(0) end
        end
    end

    -- Blizzards Vigor-Anzeige bleibt vollständig erhalten, wird nur während der
    -- eigenen Leiste unsichtbar geschaltet (keine Umhängung: andere Balken im
    -- selben Container bleiben außerhalb des Himmelsreitens unberührt).
    local function nativeAlpha(alpha)
        UI.Foreign(UIWidgetPowerBarContainerFrame, function(native) native:SetAlpha(alpha) end)
    end
    local elapsed = 0
    bar:SetScript("OnShow", function(self)
        elapsed = 0
        nativeAlpha(0)
        update()
        self:SetScript("OnUpdate", function(_, delta)
            elapsed = elapsed + delta
            if elapsed < .05 then return end
            elapsed = 0
            nativeAlpha(0)
            update()
        end)
    end)
    bar:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        nativeAlpha(1)
    end)

    local function refresh()
        local gliding = readGliding()
        if bar.preview or gliding then
            if not bar:IsShown() then bar:Show() end
        elseif bar:IsShown() then bar:Hide() end
    end
    bar.Refresh = refresh
    -- Ereignisse nur über einen eigenen Beobachter; unbekannte Namen werden übersprungen.
    local watcher = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_CAN_GLIDE_CHANGED", "PLAYER_IS_GLIDING_CHANGED",
        "PLAYER_MOUNT_DISPLAY_CHANGED"}) do
        pcall(watcher.RegisterEvent, watcher, event)
    end
    watcher:SetScript("OnEvent", refresh)
    UI.skyriding = bar
    refresh()
    return bar
end

-- Mittig direkt über dem Aktionsleisten-Block, zwischen Spieler- und Zielrahmen
-- (die Rahmen sitzen 20 Punkte links und rechts davon).
function UI.PositionSkyriding()
    if not UI.skyriding then return end
    UI.Anchor(UI.skyriding, "skyriding", "BOTTOM", 0, 56, UI.combatAnchor, "TOP")
end

-- /nrf ui skyriding: Vorschau ohne Himmelsreit-Reittier ein- und ausschalten.
function UI.ToggleSkyridingPreview()
    local bar = UI.CreateSkyriding()
    bar.preview = not bar.preview
    bar.previewSpeed = 650 / 100 * BASE_SPEED
    bar.Refresh()
end
end)
