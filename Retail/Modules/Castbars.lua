local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local addonName, UI, config = ...
local Style = UI.Style
local castFade = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\UnitFade.tga"
-- Aurora look like the HUD and XP bar: sunken well, rim, mint cast, light-blue channel, amber empowered.
-- The palette tables follow the chosen variant; the old grey look stays when the skin is off.
local skinOn = not (config and config.account and config.account.ui and config.account.ui.blizzardSkin == false)
local P = NRF.AuroraMenu and NRF.AuroraMenu(Style).Palette
local function tone(key, fallback)
    local color = skinOn and P and P[key]
    return color or fallback
end
local function colors()
    return tone("mint", Style.Color.bronze), tone("info", Style.Color.bronze), tone("amber", Style.Color.bronze)
end
local K = UI.Kompakt
local EVENTS = {"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP", "UNIT_SPELLCAST_EMPOWER_UPDATE"}
local KOMPAKT_HEIGHT, KOMPAKT_TRACK = 28, 5

-- Aurora Kompakt: a slim cast bar. Icon on the left, spell name and "elapsed / total" in a text row,
-- a thin violet bar underneath. The remaining time comes from the native duration object and goes
-- straight into a text widget, so it also works while the values are secret; if the call is not
-- available the time simply stays empty.
local function createKompakt(parent, unit, width)
    local pal = K.pal
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, KOMPAKT_HEIGHT)
    frame.unit = unit
    frame.kompakt = true
    local iconHost = CreateFrame("Frame", nil, frame)
    iconHost:SetSize(KOMPAKT_HEIGHT, KOMPAKT_HEIGHT)
    iconHost:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    frame.icon = iconHost:CreateTexture(nil, "ARTWORK")
    frame.icon:SetAllPoints(iconHost)
    frame.icon:SetTexCoord(.08, .92, .08, .92)
    K.Rim(iconHost)
    local track = frame:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("BOTTOMLEFT", iconHost, "BOTTOMRIGHT", 6, 0)
    track:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    track:SetHeight(KOMPAKT_TRACK)
    track:SetColorTexture(unpack(pal.track))
    frame.fill = CreateFrame("StatusBar", nil, frame)
    frame.fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
    frame.fill:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", -1, 1)
    frame.fill:SetStatusBarTexture(Style.WHITE)
    frame.fill:SetStatusBarColor(pal.violet[1], pal.violet[2], pal.violet[3], 1)
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.fill:GetFrameLevel() + 1)
    local spark = overlay:CreateTexture(nil, "OVERLAY")
    spark:SetColorTexture(unpack(pal.spark))
    spark:SetSize(2, 8)
    spark:SetPoint("CENTER", frame.fill:GetStatusBarTexture(), "RIGHT", 0, 0)
    frame.spark = spark
    frame.label = K.Text(overlay, "cast", "BOTTOMLEFT", track, 0, KOMPAKT_TRACK + 3)
    frame.label:SetWidth(width - KOMPAKT_HEIGHT - 60)
    frame.label:SetWordWrap(false)
    frame.label:SetJustifyH("LEFT")
    frame.timeText = K.Text(overlay, "cast", "BOTTOMRIGHT", track, 0, KOMPAKT_TRACK + 3)
    frame.timeText:SetJustifyH("RIGHT")
    -- Called by the layout after the width changed.
    function frame:NRFResize(newWidth)
        self:SetWidth(newWidth)
        self.label:SetWidth(newWidth - KOMPAKT_HEIGHT - 60)
    end
    local function tick(self, elapsed)
        self.elapsedSince = (self.elapsedSince or 0) + elapsed
        if self.elapsedSince < .05 then return end
        self.elapsedSince = 0
        local duration = self.duration
        if not duration then return end
        local ok = pcall(function()
            if duration.GetTotalDuration then
                -- "elapsed / total", both go straight into the text widget (they may be secret values).
                self.timeText:SetFormattedText("%.1f / %.1f", duration:GetElapsedDuration(), duration:GetTotalDuration())
            else
                self.timeText:SetFormattedText("%.1f", duration:GetRemainingDuration())
            end
        end)
        if not ok then
            self.timeText:SetText("")
            self.duration = nil
        end
    end
    local function refresh()
        local name, _, texture, _, _, _, _, _, _, castBarID = UnitCastingInfo(unit)
        local channel, empowered = false, false
        if not UI.Public(castBarID) then frame:Hide(); return end
        if not castBarID then
            local channelName, _, channelTexture, _, _, _, _, _, isEmpowered, _, channelID = UnitChannelInfo(unit)
            if not UI.Public(channelID) or not channelID then frame:Hide(); return end
            name, texture, channel, empowered = channelName, channelTexture, true, UI.Public(isEmpowered) and isEmpowered
        end
        local duration
        if channel then duration = UnitChannelDuration(unit)
        else duration = UnitCastingDuration(unit) end
        if UI.Public(duration) and duration == nil then frame:Hide(); return end
        frame.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate,
            channel and not empowered and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime)
        local color = channel and (empowered and pal.empower or pal.channel) or pal.violet
        frame.fill:SetStatusBarColor(color[1], color[2], color[3], 1)
        frame.icon:SetTexture(texture)
        frame.label:SetText(name)
        frame.duration = duration
        frame.elapsedSince = 1
        frame:Show()
    end
    for _, event in ipairs(EVENTS) do frame:RegisterUnitEvent(event, unit) end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    if unit == "target" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then frame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    frame:SetScript("OnEvent", refresh)
    frame:SetScript("OnUpdate", tick)
    frame.Refresh = refresh
    refresh()
    return frame
end

-- Preview for Aurora Kompakt (`/nrf ui kompakt test`): the player cast bar with placeholder values, so the
-- look can be checked without casting. Any real cast or loss of the unit hides it again.
function UI.KompaktCastDemo(show)
    local frame = UI.playerCast
    if not (frame and frame.kompakt) then return false end
    if not show then
        frame:Hide()
        if frame.Refresh then frame.Refresh() end
        return true
    end
    local name, texture = "Arcane Missiles", "Interface\\Icons\\Spell_Nature_StarFall"
    if C_Spell and C_Spell.GetSpellName then
        local ok, found = pcall(C_Spell.GetSpellName, 5143)
        if ok and UI.Public(found) and type(found) == "string" then name = found end
        local iconOK, icon = pcall(C_Spell.GetSpellTexture, 5143)
        if iconOK and UI.Public(icon) and icon then texture = icon end
    end
    frame.duration = nil
    frame.icon:SetTexture(texture)
    frame.label:SetText(name)
    frame.fill:SetMinMaxValues(0, 2.5)
    frame.fill:SetValue(1.6)
    frame.fill:SetStatusBarColor(K.pal.violet[1], K.pal.violet[2], K.pal.violet[3], 1)
    frame.timeText:SetText("1.6 / 2.5")
    frame:Show()
    return true
end

-- Do not instantiate Blizzard's CastingBarMixin in addon execution: it branches
-- on restricted interruptibility/timestamps. Native duration widgets handle time.
function UI.CreateCastBar(parent, unit, width)
    if K and K.active then return createKompakt(parent, unit, width) end
    local frame
    if unit == "player" then
        frame = CreateFrame("Frame", nil, parent)
        frame:SetSize(width, 18)
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints(frame)
        background:SetTexture(castFade)
        local well = tone("sunken", nil)
        if well then background:SetVertexColor(well[1], well[2], well[3], 1) end
    else
        frame = UI.Panel(parent, width, 18)
        local well, rim = tone("sunken", nil), tone("rim", nil)
        if well then frame:SetBackdropColor(well[1], well[2], well[3], .94) end
        if rim then frame:SetBackdropBorderColor(rim[1], rim[2], rim[3], rim[4] or 1) end
    end
    frame.unit = unit
    frame.fill = CreateFrame("StatusBar", nil, frame)
    frame.fill:SetPoint("TOPLEFT", 1, -1)
    frame.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.fill:SetStatusBarTexture(Style.WHITE)
    local castColor, channelColor, empowerColor = colors()
    frame.fill:SetStatusBarColor(castColor[1], castColor[2], castColor[3], .95)
    if unit == "player" then
        local mask = frame.fill:CreateMaskTexture()
        mask:SetAllPoints(frame.fill)
        mask:SetTexture(castFade, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        frame.fill:GetStatusBarTexture():AddMaskTexture(mask)
    end
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.fill:GetFrameLevel()+1)
    if skinOn and P then
        -- A thin light edge on top and a spark at the end of the fill.
        local sheen = overlay:CreateTexture(nil, "OVERLAY")
        sheen:SetPoint("TOPLEFT", frame.fill, "TOPLEFT")
        sheen:SetPoint("TOPRIGHT", frame.fill, "TOPRIGHT")
        sheen:SetHeight(1)
        sheen:SetColorTexture(1, 1, 1, .12)
        if unit ~= "player" then -- the player bar fades out at its edges
            local spark = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
            spark:SetColorTexture(1, .98, .88, .85)
            spark:SetSize(2, 18)
            spark:SetPoint("CENTER", frame.fill:GetStatusBarTexture(), "RIGHT", 0, 0)
            frame.spark = spark
        end
    end
    frame.label = UI.Text(overlay, "small", "CENTER", nil, 0, 0, Style.Color.text, "OUTLINE")
    frame.label:SetWidth(width-10)
    frame.label:SetWordWrap(false)
    local function refresh()
        local name, _, _, _, _, _, _, _, _, castBarID = UnitCastingInfo(unit)
        local channel, empowered = false, false
        if not UI.Public(castBarID) then frame:Hide(); return end
        if not castBarID then
            local channelName, _, _, _, _, _, _, _, isEmpowered, _, channelID = UnitChannelInfo(unit)
            if not UI.Public(channelID) or not channelID then frame:Hide(); return end
            name, channel, empowered = channelName, true, UI.Public(isEmpowered) and isEmpowered
        end
        local duration
        if channel then duration = UnitChannelDuration(unit)
        else duration = UnitCastingDuration(unit) end
        -- A stopped cast can disappear between the info and duration calls.
        if UI.Public(duration) and duration == nil then frame:Hide(); return end
        -- A duration may itself be secret. Forward it without a boolean test.
        frame.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate,
            channel and not empowered and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime)
        local color = channel and (empowered and empowerColor or channelColor) or castColor
        frame.fill:SetStatusBarColor(color[1], color[2], color[3], .95)
        frame.label:SetText(name)
        frame:Show()
    end
    for _, event in ipairs(EVENTS) do
        frame:RegisterUnitEvent(event, unit)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    if unit == "target" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then frame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    frame:SetScript("OnEvent", refresh)
    frame.Refresh = refresh
    refresh()
    return frame
end
end)
