local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local L = UI.L
local Style = NRF.AuroraMenu(UI.Style)

-- Keep the export order so quality presets are set before their individual options.
-- UI scaling is intentionally excluded.
local preset = {
    -- Gameplay > Controls > General
    {"deselectOnClick", "0"},
    {"autoDismountFlying", "0"},
    {"autoClearAFK", "1"},
    {"interactOnLeftClick", "1"},
    {"lootUnderMouse", "1"},
    {"autoLootDefault", "1"},
    {"combinedBags", "0"},
    {"SoftTargetInteract", "1"},
    {"softTargettingInteractKeySound", "0"},

    -- Gameplay > Controls > Mouse
    {"ClipCursor", "0"},
    {"mouseInvertPitch", "0"},
    {"cameraYawMoveSpeed", "180"},
    {"cameraPitchMoveSpeed", "90"},
    {"enableMouseSpeed", "0"},
    {"autoInteract", "0"},

    -- Gameplay > Controls > Camera
    {"cameraWaterCollision", "0"},
    {"cameraYawSmoothSpeed", "180"},
    {"cameraPitchSmoothSpeed", "45"},
    {"cameraSmoothStyle", "0"},

    -- Gameplay > Interface > Display
    {"showInGameNavigation", "1"},
    {"Outline", "2"},
    {"statusTextDisplay", "NONE"},
    {"statusText", "0"},
    {"chatBubbles", "1"},
    {"chatBubblesParty", "1"},
    {"chatBubblesRaid", "0"},
    {"ReplaceOtherPlayerPortraits", "0"},
    {"ReplaceMyPlayerPortrait", "0"},

    -- Gameplay > Combat > General
    {"findYourselfModeIcon", "0"},
    {"findYourselfModeOutline", "0"},
    {"occludedSilhouettePlayer", "0"},
    {"showTargetOfTarget", "0"},
    {"doNotFlashLowHealthWarning", "0"},
    {"lossOfControl", "1"},
    {"enableFloatingCombatText", "0"},
    {"enableMouseoverCast", "0"},
    {"autoSelfCast", "1"},
    {"empowerTapControls", "1"},
    {"spellActivationOverlayOpacity", "0.65"},
    {"displaySpellActivationOverlays", "0"},
    {"ActionButtonUseKeyHeldSpell", "0"},
    {"SoftTargetEnemy", "3"},

    -- Gameplay > Social > General
    {"excludedCensorSources", "1"},
    {"profanityFilter", "1"},
    {"guildMemberNotify", "1"},
    {"blockTrades", "0"},
    {"restrictCalendarInvites", "1"},
    {"blockChannelInvites", "1"},
    {"showToastOnline", "1"},
    {"showToastOffline", "1"},
    {"showToastBroadcast", "0"},
    {"showToastFriendRequest", "1"},
    {"showToastWindow", "1"},
    {"autoAcceptQuickJoinRequests", "0"},

    -- Gameplay > Ping System > General
    {"enablePings", "1"},
    {"pingMode", "0"},
    {"Sound_EnablePingSounds", "1"},
    {"Sound_PingVolume", "1"},
    {"showPingsInChat", "1"},

    -- Gameplay > Gameplay Enhancements
    {"assistedCombatHighlight", "0"},
    {"combatWarningsEnabled", "1"},
    {"encounterWarningsEnabled", "1"},
    {"encounterTimelineEnabled", "1"},
    {"cooldownViewerEnabled", "0"},
    {"externalDefensivesEnabled", "1"},
    {"spellDiminishPVPEnemiesEnabled", "0"},

    -- Nameplates
    {"nameplateShowAll", "1"},
    {"nameplateShowFriendlyPlayers", "1"},
    {"nameplateShowOnlyNameForFriendlyPlayerUnits", "1"},
    {"nameplateSize", "3"},
    {"nameplateUseClassColorForFriendlyPlayerUnitNames", "1"},

    -- Accessibility > Interface
    {"userFontScale", "1"},
    {"questTextContrast", "0"},

    -- Accessibility > General
    {"enableMovePad", "0"},
    {"overrideScreenFlash", "0"},
    {"WorldTextMinSize", "0"},
    {"CameraKeepCharacterCentered", "1"},
    {"CameraReduceUnexpectedMovement", "0"},
    {"ShakeStrengthCamera", "1"},
    {"ShakeStrengthUI", "1"},
    {"cursorSizePreferred", "2"},
    {"SoftTargetTooltipEnemy", "0"},
    {"SoftTargetTooltipInteract", "0"},
    {"SoftTargetIconEnemy", "0"},
    {"SoftTargetIconGameObject", "0"},
    {"SoftTargetLowPriorityIcons", "0"},

    -- Accessibility > Colors
    {"colorblindMode", "0"},
    {"colorblindSimulator", "0"},

    -- Accessibility > Audio Assist > Chat Text to Speech
    {"remoteTextToSpeech", "0"},

    -- Accessibility > Audio Assist > Combat Audio Alerts
    {"CAAEnabled", "0"},

    -- Accessibility > Mounts
    {"motionSicknessLandscapeDarkening", "0"},
    {"DisableAdvancedFlyingFullScreenEffects", "0"},
    {"DisableAdvancedFlyingVelocityVFX", "0"},
    {"advFlyPitchControl", "3"},
    {"advFlyPitchControlGroundDebounce", "0"},
    {"advFlyPitchControlCameraChase", "20"},
    {"advFlyKeyboardMinPitchFactor", "2.5"},
    {"advFlyKeyboardMaxPitchFactor", "5"},
    {"advFlyKeyboardMinTurnFactor", "5"},
    {"advFlyKeyboardMaxTurnFactor", "8"},

    -- Accessibility > Subtitles
    {"movieSubtitle", "1"},
    {"movieSubtitleBackground", "2"},

    -- System > Graphics > General
    {"GxMonitor", "0"},
    {"GxMaximize", "1"},
    {"GxNewResolution", "0x0"},
    {"vsync", "0"},
    {"ffxAntiAliasingMode", "0"},
    {"cameraFov", "90"},

    -- System > Graphics > Quality Base
    {"graphicsQuality", "2"},
    {"shadowMode", "0"},
    {"shadowTextureSize", "1024"},
    {"shadowSoft", "0"},
    {"shadowBlendCascades", "0"},
    {"shadowNumCascades", "1"},
    {"graphicsShadowQuality", "0"},
    {"waterDetail", "1"},
    {"reflectionMode", "2"},
    {"rippleDetail", "0"},
    {"graphicsLiquidDetail", "1"},
    {"particleDensity", "10"},
    {"particleMTDensity", "20"},
    {"weatherDensity", "0"},
    {"graphicsParticleDensity", "1"},
    {"SSAO", "0"},
    {"graphicsSSAO", "0"},
    {"sunShafts", "0"},
    {"refraction", "0"},
    {"DepthBasedOpacity", "0"},
    {"graphicsDepthEffects", "0"},
    {"volumeFog", "1"},
    {"volumeFogLevel", "1"},
    {"particulatesEnabled", "1"},
    {"clusteredShading", "1"},
    {"graphicsComputeEffects", "1"},
    {"OutlineEngineMode", "1"},
    {"graphicsOutlineMode", "1"},
    {"terrainMipLevel", "0"},
    {"componentTextureLevel", "0"},
    {"worldBaseMip", "0"},
    {"graphicsTextureResolution", "2"},
    {"spellVisualDensityFilterSetting", "1"},
    {"spellClutter", "1"},
    {"graphicsSpellDensity", "0"},
    {"projectedTextures", "1"},
    {"graphicsProjectedTextures", "1"},
    {"farclip", "6000"},
    {"horizonClip", "6000"},
    {"horizonStart", "1700"},
    {"wmoLodDist", "350"},
    {"terrainLodDist", "500"},
    {"TerrainLodDiv", "512"},
    {"entityLodDist", "8"},
    {"entityShadowFadeScale", "20"},
    {"graphicsViewDistance", "5"},
    {"lodObjectFadeScale", "90"},
    {"lodObjectCullSize", "19"},
    {"doodadLodScale", "100"},
    {"graphicsEnvironmentDetail", "5"},
    {"groundEffectDist", "185"},
    {"groundEffectDensity", "80"},
    {"graphicsGroundClutter", "5"},

    -- System > Graphics > Quality Raid and Battleground
    {"RAIDsettingsEnabled", "0"},
    {"RAIDgraphicsQuality", "6"},
    {"RAIDshadowMode", "3"},
    {"RAIDshadowTextureSize", "2048"},
    {"RAIDshadowBlendCascades", "1"},
    {"RAIDshadowNumCascades", "3"},
    {"raidGraphicsShadowQuality", "3"},
    {"RAIDWaterDetail", "2"},
    {"RAIDreflectionMode", "0"},
    {"RAIDrippleDetail", "1"},
    {"raidGraphicsLiquidDetail", "2"},
    {"RAIDparticleDensity", "80"},
    {"RAIDparticleMTDensity", "100"},
    {"raidGraphicsParticleDensity", "4"},
    {"RAIDSSAO", "3"},
    {"raidGraphicsSSAO", "3"},
    {"RAIDsunShafts", "2"},
    {"RAIDrefraction", "2"},
    {"RAIDDepthBasedOpacity", "1"},
    {"raidGraphicsDepthEffects", "3"},
    {"RAIDVolumeFog", "1"},
    {"RAIDVolumeFogLevel", "3"},
    {"RAIDParticulatesEnabled", "1"},
    {"RAIDclusteredShading", "1"},
    {"raidGraphicsComputeEffects", "3"},
    {"RAIDOutlineEngineMode", "2"},
    {"raidGraphicsOutlineMode", "2"},
    {"RAIDterrainMipLevel", "0"},
    {"RAIDcomponentTextureLevel", "0"},
    {"RAIDworldBaseMip", "0"},
    {"raidGraphicsTextureResolution", "2"},
    {"RAIDspellClutter", "2"},
    {"raidGraphicsSpellDensity", "1"},
    {"RAIDprojectedTextures", "1"},
    {"raidGraphicsProjectedTextures", "1"},
    {"RAIDfarclip", "7000"},
    {"RAIDhorizonClip", "7000"},
    {"RAIDhorizonStart", "1900"},
    {"RAIDwmoLodDist", "400"},
    {"RAIDterrainLodDist", "500"},
    {"RAIDterrainLodDiv", "512"},
    {"RAIDentityLodDist", "10"},
    {"RAIDentityShadowFadeScale", "25"},
    {"raidGraphicsViewDistance", "6"},
    {"RAIDlodObjectFadeScale", "100"},
    {"RAIDlodObjectCullSize", "18"},
    {"RAIDlodObjectMinSize", "0"},
    {"RAIDdoodadLodScale", "100"},
    {"raidGraphicsEnvironmentDetail", "6"},
    {"RAIDgroundEffectDist", "200"},
    {"RAIDgroundEffectDensity", "80"},
    {"raidGraphicsGroundClutter", "6"},

    -- System > Graphics > Advanced
    {"RenderScale", "0.83333331346512"},
    {"GxMaxFrameLatency", "3"},
    {"textureFilteringMode", "5"},
    {"shadowRt", "0"},
    {"ResampleQuality", "3"},
    {"vrsValar", "0"},
    {"GxApi", "D3D12"},
    {"physicsLevel", "1"},
    {"GxAdapter", ""},
    {"useMaxFPS", "1"},
    {"maxFPS", "144"},
    {"useMaxFPSBk", "1"},
    {"maxFPSBk", "30"},
    {"useTargetFPS", "0"},
    {"targetFPS", "60"},
    {"ResampleSharpness", "0.19999992847443"},
    {"Contrast", "75"},
    {"Brightness", "50"},
    {"Gamma", "1.1000000238419"},

    -- System > Audio > General
    {"Sound_EnableAllSound", "1"},
    {"Sound_MasterVolume", "0.65000003576279"},
    {"Sound_MusicVolume", "0.4"},
    {"Sound_SFXVolume", "0.5"},
    {"Sound_AmbienceVolume", "0.34999999403954"},
    {"Sound_DialogVolume", "0.75"},
    {"Sound_EnableMusic", "0"},
    {"Sound_ZoneMusicNoDelay", "0"},
    {"Sound_EnablePetBattleMusic", "1"},
    {"Sound_EnableSFX", "1"},
    {"Sound_EnablePetSounds", "1"},
    {"Sound_EnableEmoteSounds", "1"},
    {"Sound_GameplaySFX", "1"},
    {"Sound_EnableDialog", "1"},
    {"Sound_EnableErrorSpeech", "1"},
    {"Sound_EnableAmbience", "1"},
    {"Sound_EnableSoundWhenGameIsInBG", "0"},
    {"Sound_EnableReverb", "1"},
    {"Sound_EnablePositionalLowPassFilter", "1"},
    {"Sound_NumChannels", "64"},
    {"Sound_MaxCacheSizeInBytes", "134217728"},

    -- System > Audio > Voice Chat
    {"VoiceOutputVolume", "50"},
    {"VoiceChatMasterVolumeScale", "1"},
    {"VoiceInputVolume", "50"},
    {"VoiceVADSensitivity", "43"},
    {"VoiceCommunicationMode", "0"},

    -- System > Network
    {"disableServerNagle", "1"},
    {"useIPv6", "0"},
    {"advancedCombatLogging", "0"},

    -- Hidden & Unlisted
    {"assaoSharpness", "0.98"},
    {"cameraIndirectOffset", "6"},
    {"checkAddonVersion", "0"},
    {"ffxDeath", "1"},
    {"ffxGlow", "1"},
    {"ffxNether", "1"},
    {"ffxVenari", "1"},
    {"ffxLingeringVenari", "1"},
    {"GxAllowCachelessShaderMode", "0"},
    {"maxFPSLoading", "10"},
    {"RAIDweatherDensity", "3"},
    {"rawMouseEnable", "1"},
    {"ResampleAlwaysSharpen", "1"},
    {"showPhotosensitivityWarning", "11"},
    {"SpellQueueWindow", "400"},
    {"threatPlaySounds", "1"},
    {"timeMgrUseLocalTime", "0"},

    -- General CVars
    {"AutoPushSpellToActionBar", "0"},
    {"cameraDistanceMaxZoomFactor", "1.9"},
    {"countdownForCooldowns", "1"},
    {"fstack_preferParentKeys", "0"},
    {"lockActionBars", "1"},
    {"minimapTrackingShowAll", "0"},
    {"screenshotQuality", "3"},
    {"showNPETutorials", "1"},
    {"showTutorials", "1"},
    {"threatWarning", "3"},
    {"UberTooltips", "1"},
    {"floatingCombatTextCombatDamage_v2", "0"},
    {"floatingCombatTextCombatHealing_v2", "0"},

    -- Further options from the current main settings
    {"accessibilityScreenNarrationEnabled", "0"},
    {"showScreenNarrationDialog", "0"},
    {"scriptErrors", "0"},
    {"mouseSpeed", "1"},
    {"expandBagBar", "0"},
    {"enableMultiActionBars", "7"},
    {"missingTransmogSourceInItemTooltips", "1"},
    {"damageMeterResetOnNewInstance", "1"},
    {"raidFramesDisplayClassColor", "1"},
    {"raidFramesDisplayPowerBars", "1"},
    {"lodObjectMinSize", "0"},
    {"nameplateMaxDistance", "100"},
    {"nameplateTargetBehindMaxDistance", "30"},
    {"nameplateMinScale", "1"},
    {"nameplateSelectedScale", "1"},
    {"nameplateMinAlphaDistance", "-100000"},
    {"nameplateOccludedAlphaMult", "1"},
}

local function skipPreset()
    local character = UI.GetCharacterSettings()
    if character.norushflowPreset == nil then
        character.norushflowPreset = false
    end
end

local function getPresetValue(name)
    if name == "VoiceVADSensitivity" and C_VoiceChat and C_VoiceChat.GetVADSensitivity then
        return C_VoiceChat.GetVADSensitivity()
    end
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    return get(name)
end

local function setPresetValue(name, wanted)
    if name == "VoiceVADSensitivity" and C_VoiceChat and C_VoiceChat.SetVADSensitivity then
        return C_VoiceChat.SetVADSensitivity(tonumber(wanted))
    end
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    return set(name, wanted)
end

local function readable(value)
    return UI.Public(value) and (type(value) == "string" or type(value) == "number")
end

local function matches(current, wanted)
    if current == wanted then return true end
    local actual, expected = tonumber(current), tonumber(wanted)
    if not actual or not expected then return false end
    return actual == expected or (expected % 1 ~= 0 and math.abs(actual - expected) < 0.000001)
end

function UI.PrintPresetStatus()
    local applied = 0
    local unreadable, different = {}, {}
    for _, entry in ipairs(preset) do
        local name, wanted = unpack(entry)
        local ok, current = pcall(getPresetValue, name)
        if not ok or not readable(current) then
            unreadable[#unreadable + 1] = name
        elseif matches(current, wanted) then
            applied = applied + 1
        else
            different[#different + 1] = ("%s (%s → %s)"):format(name, tostring(current), wanted)
        end
    end

    UI.Message(L["Norushflow-Preset: %d von %d Optionen bestätigt."]:format(applied, #preset))
    local function reportOptions(label, names)
        if #names == 0 then return end
        local summary = table.concat(names, ", ", 1, math.min(12, #names))
        if #names > 12 then summary = summary .. L[" (+%d weitere)"]:format(#names - 12) end
        UI.Message(label .. summary)
    end
    reportOptions(L["Nicht lesbar: "], unreadable)
    reportOptions(L["Abweichender Wert: "], different)
    return applied
end

local function applyPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end

    for _, entry in ipairs(preset) do
        local name, wanted = unpack(entry)
        pcall(function()
            local current = getPresetValue(name)
            if readable(current) and not matches(current, wanted) then
                setPresetValue(name, wanted)
            end
        end)
    end

    -- Options written by addon code (action bars among them) stay tainted until a reload, and
    -- Blizzard then blocks their action bar updates in combat. The setup runs first and ends with
    -- its reload button; the preset status is read back after login, when graphics options that
    -- affect one another have settled. One reload covers the preset and the layout.
    local character = UI.GetCharacterSettings()
    character.norushflowPreset = true
    character.presetCheck = true
end

local function confirmPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end
    StaticPopupDialogs["NRF_NORUSHFLOW_PRESET"] = {
        text = L["Die persönlichen NoRushFlow-Spielsettings überschreiben WoW-Optionen für Gameplay, Grafik, Audio und Netzwerk. Manche Änderungen können auch andere Charaktere betreffen. Außerdem wird das Layout NoRushFlow ersetzt, eigene Änderungen daran gehen verloren. Danach die UI neu laden. Möchtest du sie übernehmen?"],
        button1 = L["Übernehmen"],
        button2 = L["Ohne Preset"],
        OnAccept = function() UI.RunSetup(applyPreset) end,
        OnCancel = function()
            skipPreset()
            UI.welcome.presetButton:Hide()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("NRF_NORUSHFLOW_PRESET")
end

-- Long translations must not run past the window edge: buttons grow with their text up to a limit,
-- checkbox labels wrap inside the available width.
local function fitButton(button, minWidth, maxWidth)
    local label = button.GetFontString and button:GetFontString()
    if label and button.nrfBaseSize and label.GetFont then
        local face, _, flags = label:GetFont()
        if face then label:SetFont(face, button.nrfBaseSize, flags) end
    end
    local width = label and label:GetStringWidth() or 0
    button:SetWidth(math.max(minWidth, math.min(maxWidth, math.ceil(width) + 28)))
    if button.NRFFitLabel then button:NRFFitLabel() end
end

local function wrapCheck(check, width)
    local label = check.Text
    if not (label and label.SetWidth) then return end
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
end

function UI.ShowWelcome(force)
    local db = uiDB
    if not db then return end
    local character = UI.GetCharacterSettings()
    if not force and (character.welcomeVersion == UI.VERSION or db.enabled == false) then return end
    if InCombatLockdown() then return end
    if not UI.welcome then
        local panel = CreateFrame("Frame", nil, UIParent)
        panel:SetSize(480, 630)
        Style.Window(panel, 56)
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
        panel:SetFrameStrata("DIALOG")
        panel:EnableMouse(true)
        panel:SetClampedToScreen(true)
        local title = Style.Text(panel, "title")
        title:SetPoint("TOP", panel, "TOP", 0, -19)
        NRF.SetMenuLogo(panel, 64, -29)
        title:SetText(L["NoRushFlow einrichten"])
        local warning = UI.Text(panel, "heading", "TOP", panel, 0, -72, Style.Color.danger)
        warning:SetText(L["Vorsicht: Layout wird überschrieben!"])
        local description = UI.Text(panel, "body", "TOP", panel, 0, -104)
        description:SetWidth(480 - 2 * Style.Spacing.panel)
        description:SetWordWrap(true)
        local footer = Style.Divider(panel)
        footer:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", Style.Spacing.panel, 132)
        footer:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -Style.Spacing.panel, 132)
        local variantLabel = Style.Text(panel, "small", Style.Color.muted)
        variantLabel:SetPoint("BOTTOM", panel, "BOTTOM", 0, 242)
        variantLabel:SetText(L["Design"])
        local questSpace = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        Style.Check(questSpace)
        questSpace:SetSize(26, 26)
        questSpace:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", Style.Spacing.panel, 266)
        questSpace.Text:SetText(L["Leertaste bestätigt Quest- und Gesprächsfenster"])
        wrapCheck(questSpace, 480 - 2 * Style.Spacing.panel - 34)
        questSpace:SetChecked(not UI.QuestSpace or UI.QuestSpace.IsEnabled())
        questSpace:SetScript("OnClick", function(self)
            if UI.QuestSpace then UI.QuestSpace.SetEnabled(self:GetChecked()) else uiDB.questSpace = self:GetChecked() and true or false end
        end)
        local minimapBar = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        Style.Check(minimapBar)
        minimapBar:SetSize(26, 26)
        minimapBar:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", Style.Spacing.panel, 304)
        local bar = UI.MinimapBar
        local conflict = bar and bar.Conflict()
        minimapBar.Text:SetText(conflict and (L["Minimap-Knopfleiste"] .. " (" .. conflict .. ")") or L["Minimap-Knopfleiste (Addon-Icons einsammeln)"])
        wrapCheck(minimapBar, 480 - 2 * Style.Spacing.panel - 34)
        minimapBar:SetChecked(bar and bar.IsEnabled() or false)
        if conflict or not bar then minimapBar:Disable() end
        minimapBar:SetScript("OnClick", function(self)
            if bar then bar.SetEnabled(self:GetChecked()) end
            UI.Message(L["Design gespeichert. Mit /reload anwenden."])
        end)
        local variantButtons = {}
        -- Miniature window in the colours of one variant, so the choice is visible before the reload.
        local function preview(key, x)
            local c = NRF.AuroraColors(key)
            local card = CreateFrame("Frame", nil, panel)
            card:SetSize(136, 62)
            card:SetPoint("BOTTOM", panel, "BOTTOM", x, 176)
            local back = card:CreateTexture(nil, "BACKGROUND", nil, -3)
            back:SetAllPoints(card)
            Style.Gradient(back, "VERTICAL", c.night, c.petrol)
            local head = card:CreateTexture(nil, "BACKGROUND", nil, -2)
            head:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
            head:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
            head:SetHeight(16)
            Style.Gradient(head, "VERTICAL", {c.surface[1], c.surface[2], c.surface[3], .55}, c.surface)
            local lineLeft = card:CreateTexture(nil, "ARTWORK", nil, 3)
            lineLeft:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
            lineLeft:SetPoint("TOPRIGHT", card, "TOP", 0, -1)
            lineLeft:SetHeight(2)
            Style.Gradient(lineLeft, "HORIZONTAL", c.mint, c.amber)
            local lineRight = card:CreateTexture(nil, "ARTWORK", nil, 3)
            lineRight:SetPoint("TOPLEFT", card, "TOP", 0, -1)
            lineRight:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
            lineRight:SetHeight(2)
            Style.Gradient(lineRight, "HORIZONTAL", c.amber, {c.ember[1], c.ember[2], c.ember[3], .55})
            Style.Border(card, c.rim)
            local title = Style.Text(card, "small", c.amber)
            title:SetPoint("TOPLEFT", card, "TOPLEFT", 6, -4)
            title:SetText("NoRushFlow")
            local sample = Style.Text(card, "small", c.ink)
            sample:SetPoint("TOPLEFT", card, "TOPLEFT", 6, -24)
            sample:SetText(L["Beispieltext"])
            local plate = CreateFrame("Frame", nil, card)
            plate:SetSize(52, 16)
            plate:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -6, 6)
            local plateFill = plate:CreateTexture(nil, "BACKGROUND")
            plateFill:SetAllPoints(plate)
            Style.Gradient(plateFill, "VERTICAL", c.surface, c.raised)
            Style.Border(plate, c.rim)
            local tick = Style.Text(plate, "small", c.mint)
            tick:SetPoint("CENTER")
            tick:SetText("OK")
            local muted = Style.Text(card, "small", c.muted)
            muted:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 6, 9)
            muted:SetText("Aa")
            return card
        end
        preview("aurora", -146)
        preview("dark", 0)
        preview("gold", 146)
        -- Three looks, one truth: Model.Look(uiDB) (preset switch + colour variant). A stored variant
        -- that is no longer offered ("dark") keeps rendering as saved and is shown as the nearest look.
        local Model = NRF.KompaktModel
        local de = GetLocale() == "deDE"
        local labels = {
            aurora = "Aurora",
            kompakt = de and "Aurora Kompakt" or NRF.Inline("Aurora Kompakt", "Aurora Compact"),
            gold = de and "Gold" or NRF.Inline("Gold", "Gold"),
        }
        local function refreshVariants()
            local current = Model.Look(uiDB)
            for key, button in pairs(variantButtons) do Style.Select(button, key == current) end
        end
        UI.RefreshLooks = refreshVariants
        panel:HookScript("OnShow", refreshVariants)
        for index, key in ipairs(Model.LOOKS) do
            local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
            button:SetSize(136, 28)
            button:SetPoint("BOTTOM", panel, "BOTTOM", (index - 2) * 146, 142)
            button:SetText(labels[key])
            Style.Button(button)
            button:SetScript("OnClick", function()
                local choose = (UI.Kompakt and UI.Kompakt.ChooseLook) or NRF.KompaktChooseLook
                if not choose then return end
                if choose(key, refreshVariants) then
                    UI.Message(L["Design gespeichert. Mit /reload anwenden."])
                end
                refreshVariants()
            end)
            variantButtons[key] = button
        end
        refreshVariants()
        local setup = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        setup:SetSize(220, 32)
        setup:SetPoint("BOTTOM", panel, "BOTTOM", 0, 42)
        Style.Button(setup)
        local presetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        presetButton:SetSize(252, 30)
        presetButton:SetPoint("BOTTOM", panel, "BOTTOM", 0, 90)
        presetButton:SetText(L["Norushflow-Preset übernehmen"])
        fitButton(presetButton, 252, 440)
        Style.Button(presetButton)
        presetButton:SetScript("OnClick", confirmPreset)
        panel.presetButton = presetButton
        local close = Style.Close(CreateFrame("Button", nil, panel, "UIPanelCloseButton"))
        close:SetScript("OnClick", function()
            skipPreset()
            panel:Hide()
        end)
        local hint = UI.Text(panel, "small", "BOTTOM", panel, 0, 18, Style.Color.muted)
        hint:SetText(L["Erneut öffnen: /nrf setup"])
        panel.description = description
        panel.setupButton = setup
        panel.closeButton = close
        UI.welcome = panel
    end
    -- The template follows the detected screen automatically; only an unsupported screen is mentioned.
    UI.welcome.description:SetText("Version " .. UI.VERSION .. L["\n\nDas Layout NoRushFlow wird durch die passende Vorlage ersetzt. Eigene Änderungen an diesem Layout gehen verloren. Andere Layouts bleiben erhalten.\n\nBitte vorher den Bearbeitungsmodus schließen."] .. (UI.GetEditLayoutTemplate()
        and "" or L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]))
    local setup = UI.welcome.setupButton
    setup:SetText(L["One Button Setup"])
    fitButton(setup, 220, 440)
    setup:SetScript("OnClick", function()
        skipPreset()
        UI.RunSetup()
    end)
    setup:Show()
    if force or character.norushflowPreset == nil then
        UI.welcome.presetButton:Show()
    else
        UI.welcome.presetButton:Hide()
    end
    UI.welcome:Show()
    character.welcomeVersion = UI.VERSION
end

function UI.ShowSetupComplete()
    UI.Message(L["Layout eingerichtet. Zum Abschließen die UI neu laden oder /reload eingeben."])
    if UI.welcome then
        UI.welcome.presetButton:Hide()
        UI.welcome.description:SetText(L["Layout eingerichtet. Zum Abschließen die UI neu laden oder /reload eingeben."])
        local button = UI.welcome.setupButton
        button:SetText(L["UI neu laden"])
        fitButton(button, 220, 440)
        button:SetScript("OnClick", function()
            if InCombatLockdown() then
                UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
                return
            end
            ReloadUI()
        end)
        button:Show()
        UI.welcome:Show()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        C_Timer.After(0, function() UI.ShowWelcome() end)
        local character = UI.GetCharacterSettings()
        if character.presetCheck then
            character.presetCheck = nil
            C_Timer.After(1, function()
                if UI.PrintPresetStatus() == 0 then character.norushflowPreset = false end
            end)
        end
    else
        UI.ShowWelcome()
    end
end)
end)
