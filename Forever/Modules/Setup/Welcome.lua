local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local addonName, UI = ...
local L = UI.L
local Style = NRF.NativeMenu(UI.Style)
local headerHeight = 34
local minHeight, pickerBottom, logoWidth = 574, 242, 112
local reloadReady, shownThisSession, manualSetup

-- Bump when a development patch changes the layout without changing the TOC
-- version. Client hotfix build numbers and ordinary reloads do not count.
local layoutRevision = 1
local function setupKey()
    local patch = GetBuildInfo()
    return table.concat({UI.VERSION, patch or "", layoutRevision}, "/")
end
local function acknowledge()
    local character = UI.GetCharacterSettings()
    character.welcomeVersion, character.welcomeSetup = UI.VERSION, setupKey()
end
local function accountKey()
    return setupKey() .. "/" .. (NRF.Display.Kind(UI.GetDisplayInfo()) or "unknown")
end
function UI.ReuseSetupLayout()
    return not manualSetup and uiDB.appliedLayout == accountKey()
end

-- Commit only after the client confirms the layout. Store the last positions
-- separately from preferences, and never touch other characters' item bars.
function UI.CommitSetupPositions(reuse)
    if not reuse then
        local buddy = config.account.buddy or {}
        local bags, fire, map = config.account.bags, buddy.campfire, buddy.minimap
        local backup = {}
        if type(uiDB.positions) == "table" and next(uiDB.positions) then
            backup.positions = uiDB.positions
            uiDB.positions = {}
        end
        if type(bags) == "table" and (bags.rx or bags.ry) then
            backup.bags = {rx=bags.rx, ry=bags.ry}
            bags.rx, bags.ry = nil, nil
        end
        if type(fire) == "table" and (fire.x or fire.y) then
            backup.campfire = {x=fire.x, y=fire.y}
            fire.x, fire.y = nil, nil
        end
        if type(map) == "table" and map.angle and map.angle ~= 220 then
            backup.minimapAngle, map.angle = map.angle, 220
        end
        if next(backup) then uiDB.positionBackup = backup end
        uiDB.appliedLayout = accountKey()
    end
    local buddy = config.character.buddy
    local bars = buddy and buddy.consumables
    if type(bars) == "table" and (bars.food or bars.usable) then
        buddy.consumablePositionBackup = {food=bars.food, usable=bars.usable}
        bars.food, bars.usable = nil, nil
    end
    if NRF.ResetConsumableAnchors then NRF.ResetConsumableAnchors() end
    acknowledge()
end

-- Physical game-window dimensions and aspect ratio for layout selection (rules in Shared/Modules/Display.lua).
function UI.GetDisplayInfo() return NRF.Display.Read(GetPhysicalScreenSize) end
function UI.IsSupportedDisplay(display) return NRF.Display.IsSupported(display) end

local function updateDescription()
    local panel = UI.welcome
    local spacing = Style.Spacing
    local description = panel.description
    description:ClearAllPoints()
    if reloadReady then
        panel.warning:Hide()
        description:SetPoint("TOPLEFT", panel, "TOPLEFT", spacing.panel, -headerHeight - spacing.gap)
        description:SetText(L["Layout eingerichtet. Zum Abschließen die UI neu laden oder /reload eingeben."])
        return
    end
    panel.warning:Show()
    description:SetPoint("TOPLEFT", panel.warning, "BOTTOMLEFT", 0, -spacing.gap)
    -- The template follows the detected screen automatically; only an unsupported screen is mentioned.
    local note = UI.IsSupportedDisplay(UI.GetDisplayInfo()) and ""
        or L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]
    local function tr(de,en) return GetLocale()=="deDE" and de or NRF.Inline(de,en) end
    local reuse = UI.ReuseSetupLayout()
    local text
    if reuse then
        panel.warning:SetText(tr("Layout für diesen Charakter übernehmen", "Use layout for this character"))
        text = tr("Das Konto ist bereits eingerichtet. Essen und Verbrauchsgüter werden für diesen Charakter wieder unter dem Spielerrahmen angeordnet.",
            "The account layout is ready. Food and consumables will return below this character's player frame.")
    else
        panel.warning:SetText(L["Vorsicht: Layout wird überschrieben!"])
        text = tr("Das Setup ersetzt das NoRushFlow-Layout. Es sichert die gemeinsamen Positionen und beide Verbrauchsleisten dieses Charakters und setzt sie zurück. Andere Layouts bleiben erhalten.",
            "Setup replaces the NoRushFlow layout. It backs up and resets shared positions and both consumable bars for this character. Other layouts are preserved.")
    end
    description:SetText("Version " .. UI.VERSION .. "\n\n" .. text .. "\n\n" .. L["Bitte Bearbeitungsmodus schließen"] .. note)
    -- Longer translations need more room for the text above the options.
    local top = headerHeight + 2 * spacing.gap + math.max(22, panel.warning:GetStringHeight())
    local reserved = pickerBottom + 68 + logoWidth / 2 + 28
    panel:SetHeight(math.max(minHeight, math.ceil(top + description:GetStringHeight() + reserved)))
end

-- Interface CVars from the reference character, in menu order: quality presets come before
-- their individual options. Generated with tools/nrfexport.py --client forever.
local preset = {
    -- Gameplay > Controls > General (aus Retail)
    {"autoDismountFlying", "0"},
    {"SoftTargetInteract", "3"},

    -- Gameplay > Controls > Mouse (aus Retail)
    {"cameraYawMoveSpeed", "180"},
    {"cameraPitchMoveSpeed", "90"},

    -- Gameplay > Controls > Camera (aus Retail)
    {"cameraYawSmoothSpeed", "180"},
    {"cameraPitchSmoothSpeed", "45"},

    -- Gameplay > Interface > Display (aus Retail)
    {"Outline", "3"},
    {"statusTextDisplay", "NONE"},
    {"statusText", "0"},

    -- Gameplay > Combat > General (aus Retail)
    {"findYourselfModeIcon", "0"},
    {"findYourselfModeOutline", "0"},
    {"autoSelfCast", "1"},
    {"displaySpellActivationOverlays", "1"},
    {"softTargetEnemy", "3"},

    -- Gameplay > Social > General (aus Retail)
    {"excludedCensorSources", "1"},
    {"showToastBroadcast", "0"},

    -- Gameplay > Gameplay Enhancements (aus Retail)
    {"assistedCombatHighlight", "0"},
    {"combatWarningsEnabled", "1"},
    {"encounterWarningsEnabled", "1"},
    {"externalDefensivesEnabled", "0"},
    {"spellDiminishPVPEnemiesEnabled", "1"},

    -- Accessibility > Interface (aus Retail)
    {"userFontScale", "1"},
    {"questTextContrast", "0"},

    -- Accessibility > General (aus Retail)
    {"WorldTextMinSize", "0"},
    {"CameraKeepCharacterCentered", "1"},
    {"CameraReduceUnexpectedMovement", "0"},
    {"ShakeStrengthCamera", "1"},
    {"ShakeStrengthUI", "1"},
    {"SoftTargetTooltipEnemy", "0"},
    {"SoftTargetTooltipInteract", "0"},
    {"SoftTargetIconEnemy", "0"},
    {"SoftTargetIconGameObject", "1"},
    {"SoftTargetLowPriorityIcons", "1"},

    -- Accessibility > Mounts (aus Retail)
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

    -- Accessibility > Subtitles (aus Retail)
    {"movieSubtitleBackground", "2"},

    -- System > Graphics > General (aus Retail)
    {"vsync", "1"},
    {"ffxAntiAliasingMode", "4"},
    {"cameraFov", "90"},

    -- System > Graphics > Quality Base (aus Retail)
    {"graphicsQuality", "6"},
    {"shadowMode", "3"},
    {"shadowTextureSize", "2048"},
    {"shadowSoft", "1"},
    {"shadowBlendCascades", "1"},
    {"shadowNumCascades", "3"},
    {"graphicsShadowQuality", "4"},
    {"waterDetail", "2"},
    {"reflectionMode", "2"},
    {"rippleDetail", "1"},
    {"graphicsLiquidDetail", "2"},
    {"particleDensity", "80"},
    {"particleMTDensity", "100"},
    {"weatherDensity", "3"},
    {"graphicsParticleDensity", "3"},
    {"SSAO", "3"},
    {"graphicsSSAO", "3"},
    {"sunShafts", "2"},
    {"refraction", "2"},
    {"DepthBasedOpacity", "1"},
    {"graphicsDepthEffects", "3"},
    {"volumeFog", "1"},
    {"volumeFogLevel", "3"},
    {"particulatesEnabled", "1"},
    {"clusteredShading", "1"},
    {"graphicsComputeEffects", "3"},
    {"OutlineEngineMode", "0"},
    {"graphicsOutlineMode", "0"},
    {"terrainMipLevel", "0"},
    {"componentTextureLevel", "0"},
    {"worldBaseMip", "0"},
    {"graphicsTextureResolution", "2"},
    {"spellVisualDensityFilterSetting", "2"},
    {"spellClutter", "2"},
    {"graphicsSpellDensity", "1"},
    {"projectedTextures", "1"},
    {"graphicsProjectedTextures", "1"},
    {"farclip", "7000"},
    {"horizonClip", "7000"},
    {"horizonStart", "1900"},
    {"wmoLodDist", "400"},
    {"terrainLodDist", "500"},
    {"TerrainLodDiv", "512"},
    {"entityLodDist", "10"},
    {"entityShadowFadeScale", "25"},
    {"graphicsViewDistance", "6"},
    {"lodObjectFadeScale", "150"},
    {"lodObjectCullSize", "14"},
    {"doodadLodScale", "150"},
    {"graphicsEnvironmentDetail", "9"},
    {"groundEffectDist", "320"},
    {"groundEffectDensity", "48"},
    {"graphicsGroundClutter", "9"},

    -- System > Graphics > Quality Raid and Battleground (aus Retail)
    {"RAIDsettingsEnabled", "0"},
    {"RAIDgraphicsQuality", "6"},
    {"RAIDshadowMode", "3"},
    {"RAIDshadowTextureSize", "2048"},
    {"RAIDshadowBlendCascades", "1"},
    {"RAIDshadowNumCascades", "3"},
    {"raidGraphicsShadowQuality", "4"},
    {"RAIDWaterDetail", "2"},
    {"RAIDreflectionMode", "2"},
    {"RAIDrippleDetail", "1"},
    {"raidGraphicsLiquidDetail", "2"},
    {"RAIDparticleDensity", "80"},
    {"RAIDparticleMTDensity", "100"},
    {"raidGraphicsParticleDensity", "3"},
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
    {"RAIDTerrainLodDiv", "512"},
    {"RAIDentityLodDist", "10"},
    {"RAIDentityShadowFadeScale", "25"},
    {"raidGraphicsViewDistance", "6"},
    {"RAIDlodObjectFadeScale", "100"},
    {"RAIDlodObjectCullSize", "18"},
    {"RAIDlodObjectMinSize", "0"},
    {"RAIDdoodadLodScale", "100"},
    {"raidGraphicsEnvironmentDetail", "6"},
    {"RAIDgroundEffectDist", "200"},
    {"RAIDgroundEffectDensity", "48"},
    {"raidGraphicsGroundClutter", "6"},

    -- System > Graphics > Advanced (aus Retail)
    {"shadowRt", "0"},
    {"physicsLevel", "1"},
    {"useMaxFPS", "1"},
    {"maxFPS", "120"},
    {"useMaxFPSBk", "1"},
    {"maxFPSBk", "30"},
    {"useTargetFPS", "1"},
    {"targetFPS", "60"},
    {"RenderScale", "0.83333331346512"},
    {"ResampleSharpness", "0.10000002384186"},

    -- System > Audio > General (aus Retail)
    {"Sound_EnablePetBattleMusic", "1"},

    -- Hidden & Unlisted (aus Retail)
    {"assaoSharpness", "0.98"},
    {"cameraIndirectOffset", "6"},
    {"checkAddonVersion", "1"},
    {"ffxDeath", "1"},
    {"ffxGlow", "1"},
    {"ffxNether", "1"},
    {"ffxVenari", "1"},
    {"ffxLingeringVenari", "1"},
    {"maxFPSLoading", "10"},
    {"RAIDweatherDensity", "3"},
    {"rawMouseEnable", "0"},
    {"ResampleAlwaysSharpen", "0"},
    {"showPhotosensitivityWarning", "0"},
    {"SpellQueueWindow", "400"},
    {"threatPlaySounds", "1"},
    {"timeMgrUseLocalTime", "0"},

    -- General CVars (aus Retail)
    {"AutoPushSpellToActionBar", "1"},
    {"fstack_preferParentKeys", "0"},
    {"minimapTrackingShowAll", "0"},
    {"screenshotQuality", "3"},
    {"showNPETutorials", "1"},
    {"threatWarning", "3"},
    {"UberTooltips", "1"},
    {"floatingCombatTextCombatDamage_v2", "1"},
    {"floatingCombatTextCombatHealing_v2", "1"},

    -- Further options from the current main settings (aus Retail)
    {"showScreenNarrationDialog", "0"},
    {"scriptErrors", "0"},
    {"expandBagBar", "1"},
    {"enableMultiActionBars", "7"},
    {"missingTransmogSourceInItemTooltips", "0"},
    {"lodObjectMinSize", "20"},
    {"nameplateMaxDistance", "45"},
    {"nameplateTargetBehindMaxDistance", "0.1"},
    {"nameplateMinScale", "0.8"},
    {"nameplateSelectedScale", "1.2"},
    {"nameplateMinAlphaDistance", "10"},
    {"nameplateOccludedAlphaMult", "0.4"},

    -- Steuerung
    {"deselectOnClick", "0"},
    {"autoClearAFK", "1"},
    {"interactOnLeftClick", "1"},
    {"lootUnderMouse", "1"},
    {"autoLootDefault", "1"},
    {"softTargettingInteractKeySound", "0"},
    {"ClipCursor", "0"},
    {"mouseInvertPitch", "0"},
    {"enableMouseSpeed", "0"},
    {"mouseSpeed", "1"},
    {"autoInteract", "0"},
    {"cameraSmoothTrackingStyle", "4"},
    {"cameraWaterCollision", "0"},
    {"cameraSmoothStyle", "0"},
    {"cameraDistanceMaxZoomFactor", "2.6"},
    {"cameraTerrainTilt", "0"},
    {"cameraBobbing", "0"},
    {"cameraPivot", "1"},

    -- Interface
    {"showTutorials", "0"},
    {"chatBubbles", "1"},
    {"chatBubblesParty", "1"},
    {"chatBubblesRaid", "0"},
    {"ReplaceOtherPlayerPortraits", "0"},
    {"ReplaceMyPlayerPortrait", "0"},
    {"showLoadingScreenTips", "1"},
    {"instantQuestText", "1"},
    {"displayFreeBagSlots", "1"},
    {"raidFramesDisplayIncomingHeals", "1"},
    {"raidFramesDisplayPowerBars", "0"},
    {"raidFramesDisplayOnlyHealerPowerBars", "0"},
    {"raidFramesDisplayAggroHighlight", "1"},
    {"raidFramesDisplayClassColor", "0"},
    {"raidFramesHealthBarColorBG", "FF141414"},
    {"raidOptionDisplayPets", "0"},
    {"raidOptionDisplayMainTankAndAssist", "1"},
    {"raidFramesDisplayDebuffs", "1"},
    {"raidFramesDisplayLargerRoleSpecificDebuffs", "1"},
    {"raidFramesDisplayOnlyDispellableDebuffs", "0"},
    {"raidFramesCenterBigDefensive", "1"},
    {"raidFramesDispelIndicatorType", "2"},
    {"raidFramesDispelIndicatorOverlay", "1"},
    {"raidFramesDispelIndicatorOverlayAnimation", "0"},
    {"raidFramesDispelIndicatorAnimatedBorder", "0"},
    {"raidFramesHealthText", "none"},
    {"worldMapShowPlayerCoords", "1"},
    {"worldMapShowCursorCoords", "1"},
    {"minimapShowPlayerCoords", "1"},
    {"coordsByTenths", "1"},

    -- Aktionsleisten
    {"lockActionBars", "1"},
    {"countdownForCooldowns", "1"},

    -- Kampf
    {"nameplateShowSelf", "0"},
    {"occludedSilhouettePlayer", "0"},
    {"showTargetOfTarget", "0"},
    {"doNotFlashLowHealthWarning", "0"},
    {"lossOfControl", "1"},
    {"enableFloatingCombatText", "0"},
    {"floatingCombatTextFloatMode_v2", "1"},
    {"enableMouseoverCast", "0"},
    {"empowerTapControls", "0"},
    {"spellActivationOverlayOpacity", "0.65"},
    {"ActionButtonUseKeyHeldSpell", "0"},
    {"autoRangedCombat", "1"},

    -- Kontakte
    {"profanityFilter", "1"},
    {"guildMemberNotify", "1"},
    {"blockTrades", "0"},
    {"restrictCalendarInvites", "1"},
    {"blockChannelInvites", "0"},
    {"showToastOnline", "1"},
    {"showToastOffline", "1"},
    {"showToastFriendRequest", "1"},
    {"autoAcceptQuickJoinRequests", "0"},
    {"chatStyle", "im"},
    {"whisperMode", "inline"},
    {"showTimestamps", "%I:%M "},
    {"discordDisplayName", "0"},

    -- Controller (Beta)
    {"GamepadShowPersistentInputLegend", "1"},
    {"gamepadInvertYaw", "0"},
    {"gamepadInvertPitch", "0"},
    {"GamePadFaceMovementMount", "1"},
    {"GamePadFaceMovementSwimming", "1"},
    {"GamePadFaceMovementFreeFlying", "1"},
    {"GamepadHudModifierUsesToggle", "0"},
    {"GamepadFocusStateColor", "1"},
    {"GamepadFocusStateOpacity", "0.5"},
    {"GamepadPossessBarOverride", "1"},
    {"GamepadStanceBarOverride", "3"},
    {"GamepadUsePartyTargeting", "1"},
    {"GamepadSwapTargetModifiers", "0"},
    {"GamepadSwapFriendlyTargetActions", "0"},
    {"GamepadSwapHostileTargetActions", "0"},
    {"GamepadRaidTargetingHoverMode", "0"},

    -- Ping-System
    {"enablePings", "1"},
    {"pingMode", "0"},
    {"Sound_EnablePingSounds", "1"},
    {"Sound_PingVolume", "1"},
    {"pingTarget", "0"},
    {"showPingsInChat", "1"},
    {"showPingsOnRaidFrames", "1"},

    -- Erweiterte Optionen
    {"showSwingTimer", "1"},
    {"damageMeterEnabled", "0"},
    {"damageMeterResetOnNewInstance", "0"},

    -- Namensplaketten
    {"UnitNameOwn", "0"},
    {"UnitSurnameOwn", "1"},
    {"UnitNameNonCombatCreatureName", "0"},
    {"UnitNameFriendlyPlayerName", "1"},
    {"unitNameFriendlyMinionName", "1"},
    {"UnitNameEnemyPlayerName", "1"},
    {"UnitNameEnemyMinionName", "1"},
    {"nameplateShowAll", "1"},
    {"nameplateShowEnemies", "1"},
    {"nameplateShowEnemyMinions", "0"},
    {"nameplateShowEnemyMinus", "1"},
    {"nameplateShowFriendlyPlayers", "1"},
    {"nameplateShowFriendlyPlayerMinions", "0"},
    {"nameplateShowOnlyNameForFriendlyPlayerUnits", "1"},
    {"nameplateUseClassColorForFriendlyPlayerUnitNames", "1"},
    {"nameplateShowFriendlyNpcs", "0"},
    {"nameplateShowOffscreen", "0"},
    {"nameplateSize", "3"},
    {"nameplateAuraScale", "1"},
    {"nameplateStyle", "0"},
    {"nameplateDebuffPadding", "0"},

    -- Audiounterstützung
    {"speechToText", "0"},
    {"textToSpeech", "0"},
    {"remoteTextToSpeech", "0"},
    {"remoteTextToSpeechVoice", "1"},
    {"accessibilityScreenNarrationEnabled", "0"},
    {"accessibilityScreenNarrationVoice", "1"},
    {"accessibilityScreenNarrationSpeechRate", "0"},
    {"accessibilityScreenNarrationSpeechVolume", "100"},
    {"CAAEnabled", "0"},
    {"CAAVoice", "0"},
    {"CAASayCombatStart", "1"},
    {"CAASayCombatEnd", "1"},
    {"CAAPulsePlayerHealthPercent", "0"},
    {"CAAPlayerHealthPercent", "0"},
    {"CAAPlayerHealthVoice", "0"},
    {"CAASayTargetName", "1"},
    {"CAATargetHealthPercent", "2"},
    {"CAATargetDeathBehavior", "0"},
    {"CAATargetHealthVoice", "0"},
    {"CAAPartyHealthPercent", "0"},
    {"CAAPartyHealthVoice", "0"},
    {"CAAPartyHealthFrequency", "0"},
    {"CAAPlayerCastMode", "0"},
    {"CAAPlayerCastVoice", "0"},
    {"CAAPlayerCastMinTime", "1.5"},
    {"CAATargetCastMode", "0"},
    {"CAATargetCastVoice", "0"},
    {"CAATargetCastMinTime", "1.5"},
    {"CAAInterruptCast", "0"},
    {"CAAInterruptCastSuccess", "0"},
    {"CAASayYourDebuffs", "1"},
    {"CAASayYourDebuffsFormat", "0"},
    {"CAASayYourDebuffsVoice", "0"},
    {"CAASayYourDebuffsMinDuration", "1.5"},
    {"CAADebuffSelfAlert", "0"},

    -- Untertitel
    {"movieSubtitle", "0"},

    -- Allgemein
    {"enableMovePad", "0"},
    {"overrideScreenFlash", "0"},
    {"cursorSizePreferred", "2"},

    -- Farben
    {"colorblindMode", "0"},
    {"colorblindSimulator", "0"},
    {"colorblindWeaknessFactor", "0.5"},

    -- Grafik
    {"LowLatencyMode", "0"},
    {"textureFilteringMode", "5"},
    {"vrsValar", "0"},
    {"Contrast", "50"},
    {"Brightness", "50"},
    {"Gamma", "1"},
    {"bloomUserMult", "1"},

    -- Voreinstellung
    {"combinedBags", "1"},
    {"questPOI", "1"},
    -- The Forever chat option owns showToastWindow across preset imports.

    -- Audio
    {"Sound_EnableAllSound", "1"},
    {"Sound_MasterVolume", "0.65000003576279"},
    {"Sound_MusicVolume", "0.15000000596046"},
    {"Sound_SFXVolume", "0.40000000596046"},
    {"Sound_AmbienceVolume", "0.60000002384186"},
    {"Sound_DialogVolume", "1"},
    {"Sound_EnableMusic", "0"},
    {"Sound_ZoneMusicNoDelay", "1"},
    {"Sound_EnableSFX", "1"},
    {"Sound_EnablePetSounds", "1"},
    {"Sound_EnableEmoteSounds", "1"},
    {"Sound_EnableGameplaySFX", "1"},
    {"Sound_GameplaySFX", "1"},
    {"Sound_EnableDialog", "1"},
    {"Sound_EnableErrorSpeech", "0"},
    {"Sound_EnableAmbience", "1"},
    {"Sound_EnableSoundWhenGameIsInBG", "1"},
    {"Sound_EnableReverb", "1"},
    {"Sound_EnablePositionalLowPassFilter", "1"},
    {"Sound_NumChannels", "64"},
    {"Sound_MaxCacheSizeInBytes", "134217728"},
    {"Sound_EnableEncounterWarningsSounds", "1"},
    {"Sound_EncounterWarningsVolume", "1"},
    {"voiceProvider", "0"},
    {"voiceUseDiscordSettings", "0"},

    -- Netzwerk
    {"advancedCombatLogging", "0"},
    {"disableServerNagle", "1"},
    {"useIPv6", "0"},

    -- Weitere Optionen
    {"showQuestLevel", "1"},
}

local function skipPreset()
    local character = UI.GetCharacterSettings()
    if character.norushflowPreset == nil then
        character.norushflowPreset = false
    end
end

-- WoW reports numbers in its own format (0.650000); compare those numerically.
local function matches(current, wanted)
    if current == wanted then return true end
    local actual, expected = tonumber(current), tonumber(wanted)
    if not actual or not expected then return false end
    return actual == expected or (expected % 1 ~= 0 and math.abs(actual - expected) < 0.000001)
end

local function applyPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end

    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    local applied, total = 0, 0
    for _, entry in ipairs(preset) do
        local name, wanted = entry[1], entry[2]
        total = total + 1
        local ok, confirmed = pcall(function()
            local current = get(name)
            if not UI.Public(current) or type(current) ~= "string" then return false end
            if matches(current, wanted) then return true end
            set(name, wanted)
            current = get(name)
            return UI.Public(current) and matches(current, wanted)
        end)
        if ok and confirmed then applied = applied + 1 end
    end

    UI.GetCharacterSettings().norushflowPreset = applied > 0
    if applied == total then
        UI.welcome.presetButton:Hide()
        UI.Message(L["Norushflow-Preset übernommen."])
    else
        UI.Message(L["Norushflow-Preset: %d von %d Optionen übernommen. Erneut über das Setup versuchen."]:format(applied, total))
    end
end

local function confirmPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end
    StaticPopupDialogs["NRF_NORUSHFLOW_PRESET"] = {
        text = L["Dieses Setup aktiviert die zusätzlichen Aktionsleisten, ersetzt das Layout NoRushFlow und übernimmt das Norushflow-Preset. Dabei werden ausgewählte WoW-Optionen überschrieben. Manche Änderungen können auch andere Charaktere betreffen. Möchtest du fortfahren?"],
        button1 = L["Übernehmen"],
        button2 = L["Abbrechen"],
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

local function wrapCheck(check, panel, width)
    local label = check.Text
    if not (label and label.SetWidth) then return end
    local textWidth = math.min(width, math.ceil(label:GetStringWidth()) + 4)
    check:SetPoint("BOTTOM", panel, "BOTTOM", -(textWidth+4)/2, 118)
    label:SetWidth(textWidth)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(true)
end

function UI.ShowWelcome(force)
    local db = uiDB
    if not db then return end
    local character = UI.GetCharacterSettings()
    if not force and (shownThisSession or character.welcomeSetup == setupKey() or db.enabled == false) then return end
    if InCombatLockdown() then return end
    manualSetup = force == true
    if not UI.welcome then
        local spacing = Style.Spacing
        local width = 510
        local panel = CreateFrame("Frame", nil, UIParent)
        panel:SetSize(width, minHeight)
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        panel:SetFrameStrata("DIALOG")
        panel:EnableMouse(true)
        panel:SetClampedToScreen(true)
        Style.Window(panel, headerHeight)
        local title = Style.Text(panel, "heading", Style.Color.gold, "OUTLINE")
        title:SetPoint("TOP", panel, "TOP", 0, -spacing.gap)
        title:SetJustifyH("CENTER")
        panel.framePicker = NRF.BuildForeverFramePicker(panel,Style,width-2*spacing.panel,true)
        panel.framePicker:SetPoint("BOTTOM",panel,"BOTTOM",0,pickerBottom)
        panel.cooldownPicker = NRF.BuildForeverCooldownPicker(panel,Style,width-2*spacing.panel,true)
        panel.cooldownPicker:SetPoint("BOTTOM",panel,"BOTTOM",0,pickerBottom-84)
        local logo = NRF.SetMenuLogo(panel, logoWidth)
        logo:ClearAllPoints()
        logo:SetPoint("BOTTOM", panel.framePicker, "TOP", 0, 14)
        title:SetText(L["NoRushFlow einrichten"])
        local warning = Style.Text(panel, "heading", Style.Color.gold)
        warning:SetPoint("TOPLEFT", panel, "TOPLEFT", spacing.panel, -headerHeight - spacing.gap)
        warning:SetWidth(width - 2 * spacing.panel)
        warning:SetJustifyH("CENTER")
        warning:SetText(L["Vorsicht: Layout wird überschrieben!"])
        local description = Style.Text(panel, "body")
        description:SetWidth(width - 2 * spacing.panel)
        description:SetJustifyH("CENTER")
        description:SetWordWrap(true)
        local setup = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        setup:SetSize(172, 30)
        setup:SetPoint("BOTTOM", panel, "BOTTOM", 0, 36)
        Style.Button(setup)
        local presetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        presetButton:SetSize(252, 30)
        presetButton:SetPoint("BOTTOM", panel, "BOTTOM", 0, 76)
        presetButton:SetText(L["Setup mit Norushflow-Preset"])
        fitButton(presetButton, 252, width - 2 * spacing.panel)
        Style.Button(presetButton)
        presetButton:SetScript("OnClick", confirmPreset)
        panel.presetButton = presetButton
        local questSpace = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        Style.Check(questSpace)
        questSpace:SetSize(26, 26)
        questSpace.Text:SetText(L["Leertaste bestätigt Quest- und Gesprächsfenster"])
        wrapCheck(questSpace, panel, width - 2 * spacing.panel - 34)
        questSpace:SetChecked(not UI.QuestSpace or UI.QuestSpace.IsEnabled())
        questSpace:SetScript("OnClick", function(self)
            if UI.QuestSpace then UI.QuestSpace.SetEnabled(self:GetChecked()) else uiDB.questSpace = self:GetChecked() and true or false end
        end)
        local close = Style.Close(CreateFrame("Button", nil, panel, "UIPanelCloseButton"))
        close:SetSize(24, 24)
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -spacing.small, -spacing.small)
        close:SetScript("OnClick", function()
            acknowledge()
            panel:Hide()
        end)
        local hint = Style.Text(panel, "small", Style.Color.muted)
        hint:SetPoint("BOTTOM", panel, "BOTTOM", 0, 10)
        hint:SetText(L["Erneut öffnen: /nrf setup"])
        panel.warning = warning
        panel.description = description
        panel.setupButton = setup
        panel.closeButton = close
        UI.welcome = panel
    end
    reloadReady = nil
    updateDescription()
    local setup = UI.welcome.setupButton
    setup:SetText(L["One Button Setup"])
    fitButton(setup, 172, 220)
    setup:SetScript("OnClick", function() UI.RunSetup(skipPreset) end)
    setup:Show()
    if force or character.norushflowPreset == nil then
        UI.welcome.presetButton:Show()
    else
        UI.welcome.presetButton:Hide()
    end
    UI.welcome:Show()
    shownThisSession = true
end

function UI.ShowSetupComplete()
    reloadReady = true
    UI.welcome.presetButton:Hide()
    updateDescription()
    local button = UI.welcome.setupButton
    button:SetText(L["UI neu laden"])
    fitButton(button, 172, 220)
    button:SetScript("OnClick", function()
        if InCombatLockdown() then
            UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
            return
        end
        ReloadUI()
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        C_Timer.After(0, function() UI.ShowWelcome() end)
    elseif event == "DISPLAY_SIZE_CHANGED" then
        if UI.welcome and UI.welcome:IsShown() then updateDescription() end
    else
        UI.ShowWelcome()
    end
end)
end)
