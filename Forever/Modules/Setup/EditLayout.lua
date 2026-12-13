local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local L = UI.L
local layoutName = "NoRushFlow"
-- Layouts saved before the rename keep working; the setup renames them when it replaces them.
local legacyName = "ForeverBuddyUI"
local function ours(name)
    return name == layoutName or name == legacyName
end
local layoutString = [=[5 0 59 0 0 0 4 4 UIParent 0.0 -236.6 -1 ##$$%*&''%)$+#,$ 0 1 0 6 0 MainActionBar 0.0 4.0 -1 ##$$%*&''%(#,$ 0 2 0 0 6 MainActionBar 0.0 -4.0 -1 ##$$%*&''%(#,$ 0 3 0 8 6 BagsBar -3.5 0.5 -1 ##$$%/&%'%(#,$ 0 4 1 5 5 UIParent -5.0 -77.0 -1 #$$$%/&('%(#,$ 0 5 1 1 4 UIParent 0.0 0.0 -1 ##$$%/&('%(#,$ 0 6 1 1 4 UIParent 0.0 -50.0 -1 ##$$%/&('%(#,$ 0 7 1 1 4 UIParent 0.0 -100.0 -1 ##$$%/&('%(#,$ 0 10 0 4 4 UIParent 0.0 -149.0 -1 ##$$&('% 0 11 0 8 6 MultiBarRight -4.0 0.0 -1 ##$$&('%,# 0 12 0 0 6 MinimapCluster 0.0 -4.0 -1 ##$$&('% 1 -1 0 4 4 UIParent 0.0 -323.0 -1 #&$#%# 2 -1 1 2 2 UIParent 0.0 0.0 -1 ##$#%(&( 3 0 0 2 0 MainActionBar 16.0 16.0 -1 $#3# 3 1 0 0 2 MainActionBar -16.0 16.0 -1 %#3# 3 2 0 4 4 UIParent 900.0 143.3 -1 %#&#3# 3 3 0 0 0 UIParent 1111.3 -956.0 -1 '$(#)$-[.G/#1$3#5#6(7-7$8(9( 3 4 1 0 2 CompactRaidFrameManager 0.0 -5.0 -1 ,#-=.+/#0#1#2(3#5#6(7-7$8(9( 3 5 0 2 2 UIParent -391.7 -502.0 -1 &#*$3# 3 6 1 5 5 UIParent 0.0 0.0 -1 -=.+/#4$5#6(7-7$8(9( 3 7 1 4 4 UIParent 0.0 0.0 -1 3# 4 -1 1 7 7 UIParent 0.0 -4.0 -1 # 5 -1 1 7 7 UIParent 0.0 -4.0 -1 # 6 0 0 1 1 UIParent 963.3 -2.0 -1 ##$#%#&.(()( 6 1 0 4 4 UIParent -300.0 -120.0 -1 ##$#%#'+(()(-$ 6 2 1 1 1 UIParent 0.0 -25.0 -1 ##$#%$&.(()(+#,-,$ 7 -1 1 7 7 UIParent 0.0 -4.0 -1 # 8 -1 0 1 1 UIParent -1209.5 -962.0 -1 #'$A%$&i 9 -1 0 8 6 MinimapCluster -4.0 0.0 -1 # 10 -1 1 0 0 UIParent 16.0 -116.0 -1 # 11 -1 1 8 8 UIParent -9.0 85.0 -1 # 12 -1 0 0 0 UIParent 54.0 -52.0 -1 #K$#%# 13 -1 0 0 0 UIParent 11.0 -4.0 -1 ##$#%) 14 -1 0 7 7 UIParent 1313.7 1.5 -1 ##$#%# 15 0 0 1 1 UIParent 0.0 -2.0 -1 && 15 1 0 0 6 MainStatusTrackingBarContainer 0.0 -4.0 -1 && 16 -1 1 5 5 UIParent 0.0 0.0 -1 #( 17 -1 1 1 1 UIParent 0.0 -100.0 -1 ## 18 -1 1 5 5 UIParent 0.0 0.0 -1 #- 19 -1 1 7 7 UIParent 0.0 0.0 -1 ## 20 0 1 7 7 UIParent 0.0 310.0 -1 ##$/%$&('%(-($)#+$,$-$ 20 1 1 7 7 UIParent 0.0 240.0 -1 ##$*%$&('%(-($)#+$,$-$ 20 2 1 7 7 UIParent 0.0 370.0 -1 ##$$%$&('((-($)#+$,$-$ 20 3 1 7 7 UIParent 420.0 430.0 -1 #$$$%#&('((-($)#*#+$,$-$.-.$ 21 -1 1 7 7 UIParent -410.0 380.0 -1 ##%#&#'((()#*-*$+#,&-#.#/(0#1# 22 0 1 8 7 UIParent -457.0 336.0 -1 #$$$%#&('((#)U*$+%,$-#.#/U0% 22 1 1 1 1 UIParent 0.0 -40.0 -1 &('()U*#+% 22 2 1 1 1 UIParent 0.0 -90.0 -1 &('()U*#+% 22 3 1 1 1 UIParent 0.0 -130.0 -1 &('()U*#+% 23 -1 1 0 0 UIParent 0.0 0.0 -1 ##$#%$&7&%'7(%)U+$,$-$.(/U 24 -1 1 1 1 UIParent 0.0 -182.0 -1 # 25 -1 0 4 4 UIParent 0.0 -152.0 -1 # 26 0 0 1 1 UIParent 545.3 -141.0 -1 #$ 26 1 0 2 2 UIParent -656.5 -143.0 -1 #$ 27 -1 0 1 1 UIParent -1075.5 -2.0 -1 #- 28 -1 1 4 4 UIParent 0.0 0.0 -1 #( 29 0 1 7 7 UIParent 0.0 450.0 -1 #($U%#&D&%'2($)$ 29 1 1 7 7 UIParent 0.0 425.0 -1 #($U%#&D&%'2($)$ 29 2 1 7 7 UIParent 0.0 400.0 -1 #($U%#&D&%'2($)$]=]

-- A second character can select the already updated account layout without
-- replacing any adjustments made since the first character's setup.
function UI.EnableEditLayout(reuse)
    if InCombatLockdown() or UI.editLayoutFinalizing then return false end
    local action = L["bereits vorhanden"]
    local expectedFailure
    local function requireSetup(value, message)
        if value then return end
        expectedFailure = true
        error(message or L["Layoutdaten nicht verfügbar"], 0)
    end
    local ok, failure = xpcall(function()
        local api = C_EditMode
        requireSetup(api and type(api.GetLayouts) == "function" and type(api.SetActiveLayout) == "function")
        if C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_EditMode") end
        local manager = EditModeManagerFrame
        requireSetup(manager and not manager:IsForbidden(), L["Bearbeitungsmodus nicht verfügbar"])
        requireSetup(not manager:IsShown(), L["Bitte Bearbeitungsmodus schließen"])
        local function findLayout()
            -- Use the same indexed list as Blizzard's dropdown (including presets).
            local info = manager.layoutInfo
            requireSetup(type(info) == "table" and type(info.layouts) == "table", L["Bitte Bearbeitungsmodus einmal öffnen und schließen."])
            for index, layout in pairs(info.layouts) do
                if ours(layout.layoutName) then return index, info.activeLayout end
            end
        end
        local index, active = findLayout()
        local template = layoutString
        local display = UI.GetDisplayInfo and UI.GetDisplayInfo()
        -- Unknown screens never silently receive the ultrawide template.
        requireSetup(UI.IsSupportedDisplay and UI.IsSupportedDisplay(display), L["Bildschirmauflösung nicht unterstützt"])
        if NRF.Display.Kind(display) == "16x9" then
            -- The 16:9 export differs only in the buff anchor.
            template = template:gsub("6 0 0 1 1 UIParent 963%.3 %-2%.0", "6 0 0 2 0 MinimapCluster 11.0 0.0", 1)
        end
        local replacement = api.ConvertStringToLayoutInfo(template)
        requireSetup(type(replacement) == "table" and type(replacement.systems) == "table" and #replacement.systems > 0, L["Vorlage ungültig"])
        if index and not reuse then
            requireSetup(type(api.SaveLayouts) == "function", L["Layouts können nicht gespeichert werden"])
            -- Work on the API snapshot, never mutate the manager's cached layout table.
            local saved = api.GetLayouts()
            local function copy(value)
                if type(value) ~= "table" then return value end
                local result = {}
                for k, v in pairs(value) do result[k] = copy(v) end
                return result
            end
            saved = copy(saved)
            local previous
            for slot, existing in pairs(saved.layouts or {}) do
                if ours(existing.layoutName) then
                    requireSetup(existing.layoutType ~= Enum.EditModeLayoutType.Preset, L["Blizzard-Vorlagen bleiben unverändert"])
                    replacement.layoutName = layoutName
                    replacement.layoutType = existing.layoutType or Enum.EditModeLayoutType.Account
                    previous = existing
                    saved.layouts[slot] = replacement
                    break
                end
            end
            requireSetup(previous, L["Layoutdaten nicht verfügbar"])
            api.SaveLayouts(saved)
            uiDB.editLayoutBackup = previous
            action = L["überschrieben"]
        elseif not index then
            requireSetup(type(manager.ImportLayout) == "function", L["Layoutimport nicht verfügbar"])
            requireSetup(manager.highestLayoutIndexByType, L["Bitte Bearbeitungsmodus einmal öffnen und schließen."])
            manager:ImportLayout(replacement, Enum.EditModeLayoutType.Account, layoutName)
            action = L["neu importiert"]
            index, active = findLayout()
            requireSetup(index, L["Layout import failed"])
        end
        -- The manager may already show the imported layout before it is active.
        active = api.GetLayouts().activeLayout
        if index ~= active then
            api.SetActiveLayout(index)
            action = action .. L[", ausgewählt"]
        else
            action = action .. L[", bereits aktiv"]
        end
        UI.editLayoutPending = {index=index, action=action}
    end, function(err)
        if not expectedFailure and type(geterrorhandler) == "function" then
            local handler = geterrorhandler()
            if type(handler) == "function" then pcall(handler, err) end
        end
        return err
    end)
    if not ok then
        UI.Message(L["Layout konnte nicht aktiviert werden: "] .. tostring(failure))
    end
    return ok
end

-- Let import notifications settle before committing the explicit setup/reload.
function UI.CompleteEditLayoutSetup(onReady)
    local pending = UI.editLayoutPending
    if not pending or UI.editLayoutFinalizing then return end
    UI.editLayoutFinalizing = true
    local attempts = 0
    local function finish()
        if UI.editLayoutPending ~= pending then UI.editLayoutFinalizing = nil; return end
        local ok, selected = pcall(function()
            assert(not InCombatLockdown(), L["Bitte nach dem Kampf erneut versuchen"])
            local manager = EditModeManagerFrame
            assert(manager and not manager:IsForbidden() and not manager:IsShown(), L["Bitte Bearbeitungsmodus schließen"])
            local layout = manager.layoutInfo.layouts[pending.index]
            assert(layout and ours(layout.layoutName), L["Layoutliste hat sich geändert"])
            local active = C_EditMode.GetLayouts().activeLayout
            if attempts == 0 and active ~= pending.index then
                C_EditMode.SetActiveLayout(pending.index)
                return false -- Confirm on the next tick, never reload in a write callback.
            end
            return active == pending.index
        end)
        attempts = attempts + 1
        if ok and not selected and attempts < 5 then
            C_Timer.After(0.1, finish)
            return
        end
        UI.editLayoutFinalizing = nil
        UI.editLayoutPending = nil
        if not ok or not selected then
            UI.Message(L["Layoutauswahl nicht bestätigt. Bitte Einrichtung erneut starten."])
            return
        end
        uiDB.editLayoutResult = pending.action
        onReady()
    end
    C_Timer.After(0, finish)
end

-- One-shot confirmation for the explicit command, surviving its ReloadUI.
function UI.ReportEditLayoutResult()
    local result = uiDB and uiDB.editLayoutResult
    if not result then return end
    uiDB.editLayoutResult = nil
    local ok, activeName = pcall(function()
        local info = EditModeManagerFrame and EditModeManagerFrame.layoutInfo or C_EditMode.GetLayouts()
        local layout = info.layouts[info.activeLayout]
        return layout and layout.layoutName
    end)
    if ok and ours(activeName) then
        UI.Message(L["Layout-Import: "] .. result .. L[". Nach Reload aktiv: "] .. activeName .. ".")
    else
        UI.Message(L["Layout-Import: "] .. result .. L[". Nach Reload nicht bestätigt; aktives Layout: "] .. (ok and tostring(activeName) or L["nicht lesbar"]) .. ".")
    end
end

-- Read-only diagnosis without a reload, including when the addon is disabled.
function UI.PrintEditLayoutStatus()
    UI.Message(L["Layoutstatus: Import-Erweiterung geladen (Diagnose 2)."])
    local ok, failure = pcall(function()
        assert(C_EditMode and type(C_EditMode.GetLayouts) == "function", L["Layout-API fehlt"])
        local info = EditModeManagerFrame and EditModeManagerFrame.layoutInfo or C_EditMode.GetLayouts()
        assert(type(info) == "table" and type(info.layouts) == "table", L["Layoutliste nicht verfügbar"])
        UI.Message(L["Aktiver Layoutindex: "] .. tostring(info.activeLayout))
        local found = false
        for index, layout in pairs(info.layouts) do
            if type(layout) == "table" then
                UI.Message("Layout " .. tostring(index) .. ": " .. tostring(layout.layoutName)
                    .. (index == info.activeLayout and L[" [aktiv]"] or ""))
                if ours(layout.layoutName) then found = true end
            end
        end
        UI.Message(L["NoRushFlow-Layout: "] .. (found and L["vorhanden"] or L["fehlt"]))
    end)
    if not ok then UI.Message(L["Layoutstatus: "] .. tostring(failure)) end
end
end)
