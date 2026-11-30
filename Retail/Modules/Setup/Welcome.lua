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
    {"deselectOnClick", "1"},
    {"autoDismountFlying", "1"},
    {"autoClearAFK", "1"},
    {"interactOnLeftClick", "1"},
    {"lootUnderMouse", "1"},
    {"autoLootDefault", "1"},
    {"combinedBags", "1"},
    {"SoftTargetInteract", "1"},
    {"softTargettingInteractKeySound", "1"},

    -- Gameplay > Controls > Mouse
    {"ClipCursor", "0"},
    {"mouseInvertPitch", "0"},
    {"cameraYawMoveSpeed", "230"},
    {"cameraPitchMoveSpeed", "115"},
    {"enableMouseSpeed", "0"},
    {"autoInteract", "0"},

    -- Gameplay > Controls > Camera
    {"cameraWaterCollision", "0"},
    {"cameraYawSmoothSpeed", "270"},
    {"cameraPitchSmoothSpeed", "67.5"},
    {"cameraSmoothStyle", "0"},

    -- Gameplay > Interface > Display
    {"showInGameNavigation", "1"},
    {"Outline", "2"},
    {"statusTextDisplay", "BOTH"},
    {"statusText", "1"},
    {"chatBubbles", "1"},
    {"chatBubblesParty", "1"},
    {"chatBubblesRaid", "0"},
    {"ReplaceOtherPlayerPortraits", "1"},
    {"ReplaceMyPlayerPortrait", "1"},

    -- Gameplay > Combat > General
    {"findYourselfModeIcon", "0"},
    {"findYourselfModeOutline", "1"},
    {"occludedSilhouettePlayer", "1"},
    {"showTargetOfTarget", "1"},
    {"doNotFlashLowHealthWarning", "1"},
    {"lossOfControl", "1"},
    {"enableFloatingCombatText", "0"},
    {"enableMouseoverCast", "0"},
    {"autoSelfCast", "1"},
    {"empowerTapControls", "1"},
    {"spellActivationOverlayOpacity", "0"},
    {"displaySpellActivationOverlays", "0"},
    {"ActionButtonUseKeyHeldSpell", "0"},
    {"SoftTargetEnemy", "3"},

    -- Gameplay > Social > General
    {"excludedCensorSources", "255"},
    {"profanityFilter", "0"},
    {"guildMemberNotify", "1"},
    {"blockTrades", "0"},
    {"restrictCalendarInvites", "1"},
    {"blockChannelInvites", "1"},
    {"showToastOnline", "0"},
    {"showToastOffline", "0"},
    {"showToastBroadcast", "0"},
    {"showToastFriendRequest", "1"},
    {"showToastWindow", "0"},
    {"autoAcceptQuickJoinRequests", "0"},

    -- Gameplay > Ping System > General
    {"enablePings", "1"},
    {"pingMode", "0"},
    {"Sound_EnablePingSounds", "1"},
    {"Sound_PingVolume", "0.8"},
    {"showPingsInChat", "1"},

    -- Gameplay > Gameplay Enhancements
    {"assistedCombatHighlight", "0"},
    {"combatWarningsEnabled", "1"},
    {"encounterWarningsEnabled", "0"},
    {"encounterTimelineEnabled", "0"},
    {"cooldownViewerEnabled", "0"},
    {"externalDefensivesEnabled", "1"},
    {"spellDiminishPVPEnemiesEnabled", "0"},

    -- Names
    {"UnitNameOwn", "0"},
    -- NPC names "hostile, interactive and quest": the dropdown writes these five together.
    {"UnitNameFriendlySpecialNPCName", "1"},
    {"UnitNameHostleNPC", "1"},
    {"UnitNameInteractiveNPC", "1"},
    {"UnitNameNPC", "0"},
    {"ShowQuestUnitCircles", "1"},
    {"UnitNameNonCombatCreatureName", "0"},
    {"UnitNameFriendlyPlayerName", "1"},
    {"UnitNameFriendlyMinionName", "1"},
    {"UnitNameEnemyPlayerName", "1"},
    {"UnitNameEnemyMinionName", "1"},

    -- Nameplates
    {"nameplateShowAll", "1"},
    {"nameplateShowEnemies", "1"},
    {"nameplateShowEnemyMinions", "0"},
    {"nameplateShowEnemyMinus", "1"},
    {"nameplateShowFriendlyPlayers", "1"},
    {"nameplateShowFriendlyPlayerMinions", "0"},
    {"nameplateShowOnlyNameForFriendlyPlayerUnits", "1"},
    {"nameplateUseClassColorForFriendlyPlayerUnitNames", "1"},
    {"nameplateShowFriendlyRealmName", "0"},
    {"nameplateShowFriendlyNpcs", "0"},
    {"nameplateShowOffscreen", "0"},
    {"nameplateSize", "3"},
    {"nameplateAuraScale", "1"},
    {"nameplateStyle", "0"}, -- Modern
    {"nameplateDebuffPadding", "0"},
    -- Bitfields: one digit per option, in the order of the matching Enum.NamePlate* values.
    {"nameplateStackingTypes", "10", bitfield = true}, -- enemy, friendly
    {"nameplateInfoDisplay", "001", bitfield = true}, -- health %, health value, rarity icon
    -- spell name, spell icon, spell target, important casts, cast on you
    {"nameplateCastBarDisplay", "11011", bitfield = true},
    {"nameplateThreatDisplay", "000", bitfield = true}, -- progressive, flash, health bar colour
    {"nameplateEnemyNpcAuraDisplay", "111", bitfield = true}, -- buffs, debuffs, crowd control
    {"nameplateEnemyPlayerAuraDisplay", "111", bitfield = true}, -- buffs, debuffs, loss of control
    {"nameplateFriendlyPlayerAuraDisplay", "110", bitfield = true}, -- buffs, debuffs, loss of control
    {"nameplateSimplifiedTypes", "0000", bitfield = true}, -- minions, minor, friendly players, friendly NPCs

    -- Accessibility > Interface
    {"userFontScale", "1"},
    {"questTextContrast", "0"},

    -- Accessibility > General
    {"enableMovePad", "0"},
    {"overrideScreenFlash", "1"},
    {"WorldTextMinSize", "12"},
    {"CameraKeepCharacterCentered", "0"},
    {"CameraReduceUnexpectedMovement", "1"},
    {"ShakeStrengthCamera", "0.25"},
    {"ShakeStrengthUI", "0.25"},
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
    {"DisableAdvancedFlyingFullScreenEffects", "1"},
    {"DisableAdvancedFlyingVelocityVFX", "1"},
    {"advFlyPitchControl", "3"},
    {"advFlyPitchControlGroundDebounce", "0"},
    {"advFlyPitchControlCameraChase", "20"},
    {"advFlyKeyboardMinPitchFactor", "2.5"},
    {"advFlyKeyboardMaxPitchFactor", "5"},
    {"advFlyKeyboardMinTurnFactor", "5"},
    {"advFlyKeyboardMaxTurnFactor", "8"},

    -- Accessibility > Subtitles
    {"movieSubtitle", "1"},
    {"movieSubtitleBackground", "1"},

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
    {"shadowBlendCascades", "1"},
    {"shadowNumCascades", "1"},
    {"graphicsShadowQuality", "0"},
    {"waterDetail", "1"},
    {"reflectionMode", "0"},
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
    {"volumeFogLevel", "0"},
    {"particulatesEnabled", "1"},
    {"clusteredShading", "1"},
    {"graphicsComputeEffects", "1"},
    {"OutlineEngineMode", "1"},
    {"graphicsOutlineMode", "1"},
    {"terrainMipLevel", "0"},
    {"componentTextureLevel", "1"},
    {"worldBaseMip", "0"},
    {"graphicsTextureResolution", "2"},
    {"spellVisualDensityFilterSetting", "1"},
    {"spellClutter", "1"},
    {"graphicsSpellDensity", "0"},
    {"projectedTextures", "1"},
    {"graphicsProjectedTextures", "1"},
    {"farclip", "7000"},
    {"horizonClip", "7000"},
    {"horizonStart", "1900"},
    {"wmoLodDist", "250"},
    {"terrainLodDist", "500"},
    {"TerrainLodDiv", "512"},
    {"entityLodDist", "10"},
    {"entityShadowFadeScale", "25"},
    {"graphicsViewDistance", "6"},
    {"lodObjectFadeScale", "80"},
    {"lodObjectCullSize", "27"},
    {"doodadLodScale", "75"},
    {"graphicsEnvironmentDetail", "2"},
    {"groundEffectDist", "70"},
    {"groundEffectDensity", "16"},
    {"graphicsGroundClutter", "2"},

    -- System > Graphics > Quality Raid and Battleground
    {"RAIDsettingsEnabled", "1"},
    {"RAIDgraphicsQuality", "9"},
    {"RAIDshadowMode", "0"},
    {"RAIDshadowTextureSize", "1024"},
    {"RAIDshadowBlendCascades", "0"},
    {"RAIDshadowNumCascades", "1"},
    {"raidGraphicsShadowQuality", "0"},
    {"RAIDWaterDetail", "0"},
    {"RAIDreflectionMode", "0"},
    {"RAIDrippleDetail", "0"},
    {"raidGraphicsLiquidDetail", "0"},
    {"RAIDparticleDensity", "10"},
    {"RAIDparticleMTDensity", "20"},
    {"raidGraphicsParticleDensity", "1"},
    {"RAIDSSAO", "0"},
    {"raidGraphicsSSAO", "0"},
    {"RAIDsunShafts", "0"},
    {"RAIDrefraction", "0"},
    {"RAIDDepthBasedOpacity", "0"},
    {"raidGraphicsDepthEffects", "0"},
    {"RAIDVolumeFog", "0"},
    {"RAIDVolumeFogLevel", "0"},
    {"RAIDParticulatesEnabled", "0"},
    {"RAIDclusteredShading", "0"},
    {"raidGraphicsComputeEffects", "0"},
    {"RAIDOutlineEngineMode", "2"},
    {"raidGraphicsOutlineMode", "2"},
    {"RAIDterrainMipLevel", "0"},
    {"RAIDcomponentTextureLevel", "0"},
    {"RAIDworldBaseMip", "0"},
    {"raidGraphicsTextureResolution", "2"},
    {"RAIDspellClutter", "1"},
    {"raidGraphicsSpellDensity", "0"},
    {"RAIDprojectedTextures", "1"},
    {"raidGraphicsProjectedTextures", "1"},
    {"RAIDfarclip", "1500"},
    {"RAIDhorizonClip", "1500"},
    {"RAIDhorizonStart", "400"},
    {"RAIDwmoLodDist", "250"},
    {"RAIDterrainLodDist", "200"},
    {"RAIDterrainLodDiv", "384"},
    {"RAIDentityLodDist", "5"},
    {"RAIDentityShadowFadeScale", "10"},
    {"raidGraphicsViewDistance", "0"},
    {"RAIDlodObjectFadeScale", "50"},
    {"RAIDlodObjectCullSize", "35"},
    {"RAIDlodObjectMinSize", "0"},
    {"RAIDdoodadLodScale", "50"},
    {"raidGraphicsEnvironmentDetail", "0"},
    {"RAIDgroundEffectDist", "40"},
    {"RAIDgroundEffectDensity", "16"},
    {"raidGraphicsGroundClutter", "0"},

    -- System > Graphics > Advanced
    {"RenderScale", "0.83"},
    {"GxMaxFrameLatency", "2"},
    {"textureFilteringMode", "5"},
    {"shadowRt", "0"},
    {"ResampleQuality", "3"},
    {"vrsValar", "0"},
    {"GxApi", "d3d12"},
    {"physicsLevel", "1"},
    {"GxAdapter", ""},
    {"useMaxFPS", "1"},
    {"maxFPS", "143"},
    {"useMaxFPSBk", "1"},
    {"maxFPSBk", "60"},
    {"useTargetFPS", "0"},
    {"targetFPS", "60"},
    {"ResampleSharpness", "0.2"},
    {"Contrast", "75"},
    {"Brightness", "50"},
    {"Gamma", "1.1"},

    -- System > Audio > General
    {"Sound_EnableAllSound", "1"},
    {"Sound_MasterVolume", "0.5"},
    {"Sound_MusicVolume", "0"},
    {"Sound_SFXVolume", "0.45"},
    {"Sound_AmbienceVolume", "0.5"},
    {"Sound_DialogVolume", "0.3"},
    {"Sound_EnableMusic", "0"},
    {"Sound_ZoneMusicNoDelay", "0"},
    {"Sound_EnablePetBattleMusic", "0"},
    {"Sound_EnableSFX", "1"},
    {"Sound_EnablePetSounds", "1"},
    {"Sound_EnableEmoteSounds", "1"},
    {"Sound_GameplaySFX", "0.8"},
    {"Sound_EnableDialog", "1"},
    {"Sound_EnableErrorSpeech", "0"},
    {"Sound_EnableAmbience", "1"},
    {"Sound_EnableSoundWhenGameIsInBG", "1"},
    {"Sound_EnableReverb", "0"},
    {"Sound_EnablePositionalLowPassFilter", "1"},
    {"Sound_NumChannels", "128"},
    {"Sound_MaxCacheSizeInBytes", "134217728"},

    -- System > Audio > Voice Chat
    {"VoiceOutputVolume", "50"},
    {"VoiceChatMasterVolumeScale", "1"},
    {"VoiceInputVolume", "50"},
    {"VoiceVADSensitivity", "45"},
    {"VoiceCommunicationMode", "0"},

    -- System > Network
    {"disableServerNagle", "1"},
    {"useIPv6", "0"},
    {"advancedCombatLogging", "1"},

    -- Hidden & Unlisted
    {"assaoSharpness", "1"},
    {"cameraIndirectOffset", "10"},
    {"checkAddonVersion", "1"},
    {"ffxDeath", "0"},
    {"ffxGlow", "0"},
    {"ffxNether", "0"},
    {"ffxVenari", "0"},
    {"ffxLingeringVenari", "0"},
    {"GxAllowCachelessShaderMode", "0"},
    {"maxFPSLoading", "30"},
    {"RAIDweatherDensity", "0"},
    {"rawMouseEnable", "0"},
    {"ResampleAlwaysSharpen", "1"},
    {"showPhotosensitivityWarning", "11"},
    {"SpellQueueWindow", "180"},
    {"threatPlaySounds", "0"},
    {"timeMgrUseLocalTime", "1"},

    -- General CVars
    {"AutoPushSpellToActionBar", "0"},
    {"cameraDistanceMaxZoomFactor", "2.6"},
    {"countdownForCooldowns", "1"},
    {"fstack_preferParentKeys", "0"},
    {"lockActionBars", "1"},
    {"minimapTrackingShowAll", "1"},
    {"screenshotQuality", "10"},
    {"showNPETutorials", "0"},
    {"showTutorials", "0"},
    {"threatWarning", "3"},
    {"UberTooltips", "1"},
    {"floatingCombatTextCombatDamage_v2", "0"},
    {"floatingCombatTextCombatHealing_v2", "0"},
}

local function skipPreset()
    local character = UI.GetCharacterSettings()
    if character.norushflowPreset == nil then
        character.norushflowPreset = false
    end
end

local function getPresetValue(name, wanted, bitfield)
    if bitfield then
        local bits = {}
        for index = 1, #wanted do
            local enabled = C_CVar.GetCVarBitfield(name, index)
            if not UI.Public(enabled) or type(enabled) ~= "boolean" then return end
            bits[index] = enabled and "1" or "0"
        end
        return table.concat(bits)
    end
    if name == "VoiceVADSensitivity" and C_VoiceChat and C_VoiceChat.GetVADSensitivity then
        return C_VoiceChat.GetVADSensitivity()
    end
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    return get(name)
end

local function setPresetValue(name, wanted, bitfield)
    if bitfield then
        for index = 1, #wanted do
            C_CVar.SetCVarBitfield(name, index, wanted:sub(index, index) == "1")
        end
        return
    end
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
        local ok, current = pcall(getPresetValue, name, wanted, entry.bitfield)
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
            local current = getPresetValue(name, wanted, entry.bitfield)
            if readable(current) and not matches(current, wanted) then
                setPresetValue(name, wanted, entry.bitfield)
            end
        end)
    end

    -- Read back after all writes because graphics options can affect one another.
    local applied = UI.PrintPresetStatus()
    UI.GetCharacterSettings().norushflowPreset = applied > 0
    if applied == #preset then UI.welcome.presetButton:Hide() end
end

local function confirmPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end
    StaticPopupDialogs["AZEROTHBUDDYUI_NORUSHFLOW_PRESET"] = {
        text = L["Die persönlichen NoRushFlow-Spielsettings überschreiben WoW-Optionen für Gameplay, Grafik, Audio und Netzwerk. Manche Änderungen können auch andere Charaktere betreffen. Möchtest du sie übernehmen?"],
        button1 = L["Übernehmen"],
        button2 = L["Ohne Preset"],
        OnAccept = applyPreset,
        OnCancel = function()
            skipPreset()
            UI.welcome.presetButton:Hide()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("AZEROTHBUDDYUI_NORUSHFLOW_PRESET")
end

function UI.ShowWelcome(force)
    local db = uiDB
    if not db then return end
    local character = UI.GetCharacterSettings()
    if not force and (character.welcomeVersion == UI.VERSION or db.enabled == false) then return end
    if InCombatLockdown() then return end
    if not UI.welcome then
        local panel = CreateFrame("Frame", nil, UIParent)
        panel:SetSize(480, 592)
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
        questSpace:SetPoint("BOTTOM", panel, "BOTTOM", -130, 268)
        questSpace.Text:SetText(L["Leertaste bestätigt Quest- und Gesprächsfenster"])
        questSpace:SetChecked(not UI.QuestSpace or UI.QuestSpace.IsEnabled())
        questSpace:SetScript("OnClick", function(self)
            if UI.QuestSpace then UI.QuestSpace.SetEnabled(self:GetChecked()) else uiDB.questSpace = self:GetChecked() and true or false end
        end)
        local minimapBar = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        Style.Check(minimapBar)
        minimapBar:SetSize(26, 26)
        minimapBar:SetPoint("BOTTOM", panel, "BOTTOM", -130, 298)
        local bar = UI.MinimapBar
        local conflict = bar and bar.Conflict()
        minimapBar.Text:SetText(conflict and (L["Minimap-Knopfleiste"] .. " (" .. conflict .. ")") or L["Minimap-Knopfleiste (Addon-Icons einsammeln)"])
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
        local function refreshVariants()
            local current = uiDB.auroraVariant == "dark" and "dark" or uiDB.auroraVariant == "gold" and "gold" or "aurora"
            for key, button in pairs(variantButtons) do Style.Select(button, key == current) end
        end
        for index, entry in ipairs({{"aurora", "Aurora"}, {"dark", L["Aurora Dark"]}, {"gold", L["Aurora Gold"]}}) do
            local key = entry[1]
            local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
            button:SetSize(136, 28)
            button:SetPoint("BOTTOM", panel, "BOTTOM", (index - 2) * 146, 142)
            button:SetText(entry[2])
            Style.Button(button)
            button:SetScript("OnClick", function()
                if (uiDB.auroraVariant or "aurora") == key then return end
                uiDB.auroraVariant = key
                refreshVariants()
                UI.Message(L["Design gespeichert. Mit /reload anwenden."])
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
    UI.welcome.description:SetText("Version " .. UI.VERSION .. L["\n\nDas Layout AzerothBuddyUI wird durch die passende Vorlage ersetzt. Eigene Änderungen an diesem Layout gehen verloren. Andere Layouts bleiben erhalten.\n\nBitte vorher den Bearbeitungsmodus schließen."] .. (UI.GetEditLayoutTemplate()
        and "" or L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]))
    local setup = UI.welcome.setupButton
    setup:SetText(L["One Button Setup"])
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
    else
        UI.ShowWelcome()
    end
end)
end)
