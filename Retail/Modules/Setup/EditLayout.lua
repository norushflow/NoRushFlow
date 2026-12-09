local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local L = UI.L
local layoutName = "NoRushFlow"
-- Layouts saved before the rename keep working; the setup renames them when it replaces them.
local legacyName = "AzerothBuddyUI"
local function ours(name)
    return name == layoutName or name == legacyName
end
local layoutString = [=[2 52 0 0 0 4 4 UIParent 0.0 -243.7 -1 ##$$%*&''%)$+#,$ 0 1 0 0 6 MainActionBar 0.0 -4.0 -1 ##$$%*&''%(#,$ 0 2 0 4 4 UIParent 0.0 -200.0 -1 ##$$%*&''%(#,$ 0 3 0 7 7 UIParent 1195.0 2.0 -1 ##$$%/&%'%(#,$ 0 4 1 5 5 UIParent -5.0 -77.0 -1 #$$$%/&('%(#,$ 0 5 1 1 4 UIParent 0.0 0.0 -1 ##$$%/&('%(#,$ 0 6 1 1 4 UIParent 0.0 -50.0 -1 ##$$%/&('%(#,$ 0 7 1 1 4 UIParent 0.0 -100.0 -1 ##$$%/&('%(#,$ 0 10 0 4 4 UIParent 0.0 -160.0 -1 ##$$&('% 0 11 0 8 6 MultiBarRight -4.0 0.0 -1 ##$$&('%,# 0 12 0 5 3 MinimapCluster -4.0 -44.5 -1 #$$$&('% 1 -1 1 4 4 UIParent 0.0 0.0 -1 ##$#%# 2 -1 1 2 2 UIParent 0.0 0.0 -1 ##$#%(&( 3 0 1 8 7 UIParent -300.0 250.0 -1 $#3# 3 1 1 6 7 UIParent 300.0 250.0 -1 %#3# 3 2 1 6 7 UIParent 520.0 265.0 -1 %#&#3# 3 3 0 0 0 UIParent 1851.0 -940.0 -1 '$(#)#-=.+/#1$3#5#6(7-7$8(9( 3 4 0 0 0 UIParent 1943.0 -928.5 -1 ,%-=.+/#0#1#2(3#5#6(7-7$8(9( 3 5 0 2 2 UIParent -270.0 -293.0 -1 &#*$3# 3 6 1 5 5 UIParent 0.0 0.0 -1 -=.+/#4$5#6(7-7$8(9( 3 7 1 4 4 UIParent 0.0 0.0 -1 3# 4 -1 0 4 4 UIParent 0.0 398.3 -1 # 5 -1 0 4 4 UIParent 473.0 -500.0 -1 # 6 0 1 2 2 UIParent -255.0 -10.0 -1 ##$#%#&.(()( 6 1 0 4 4 UIParent -297.5 -87.5 -1 ##$#%#'+(()(-$ 6 2 1 1 1 UIParent 0.0 -25.0 -1 ##$#%$&.(()(+#,-,$ 7 -1 0 4 4 UIParent 0.0 485.8 -1 # 8 -1 1 6 6 UIParent 35.0 50.0 -1 #'$A%$&i 9 -1 0 5 3 MinimapCluster -4.0 -98.8 -1 # 10 -1 1 0 0 UIParent 16.0 -116.0 -1 # 11 -1 0 5 5 UIParent -2.0 -275.0 -1 # 12 -1 0 3 3 UIParent 32.0 145.6 -1 #K$#%% 13 -1 0 0 0 UIParent 2.0 -0.0 -1 ##$#%/&- 14 -1 0 5 5 UIParent -1.5 -580.8 -1 ##$#%# 15 0 0 5 5 UIParent -39.0 179.7 -1 &- 15 1 0 0 6 Minimap 0.0 -23.0 -1 &- 16 -1 0 2 8 SecondaryStatusTrackingBarContainer 0.0 -4.0 -1 #( 17 -1 1 1 1 UIParent 0.0 -100.0 -1 ## 18 -1 0 2 8 SecondaryStatusTrackingBarContainer 0.0 -4.0 -1 #- 19 -1 1 7 7 UIParent 0.0 0.0 -1 ## 20 0 1 7 7 UIParent 0.0 310.0 -1 ##$/%$&('%(-($)#+$,$-$ 20 1 1 7 7 UIParent 0.0 240.0 -1 ##$*%$&('%(-($)#+$,$-$ 20 2 1 7 7 UIParent 0.0 370.0 -1 ##$$%$&('((-($)#+$,$-$ 20 3 1 7 7 UIParent 420.0 430.0 -1 #$$$%#&('((-($)#*#+$,$-$.-.$ 21 -1 1 7 7 UIParent -410.0 380.0 -1 #$%$&$'((()#*-*$+#,&-$.#/(0#1# 22 0 1 8 7 UIParent -457.0 336.0 -1 #$$$%#&('((#)U*$+%,$-#.#/U0% 22 1 1 1 1 UIParent 0.0 -40.0 -1 &('()U*#+% 22 2 1 1 1 UIParent 0.0 -90.0 -1 &('()U*#+% 22 3 1 1 1 UIParent 0.0 -130.0 -1 &('()U*#+% 23 -1 0 5 5 UIParent -2.0 -480.8 -1 ##$#%$&7&%'7(%)U+$,$-$.(/U 24 -1 1 1 1 UIParent 0.0 -182.0 -1 # 26 -1 1 4 4 UIParent 0.0 0.0 -1 #(]=]
-- Supported 16:9 screens use the supplied common Blizzard Edit Mode export.
local layoutString16x9 = [=[2 52 0 0 0 4 4 UIParent 0.0 -243.7 -1 ##$$%*&''%)$+#,$ 0 1 0 0 6 MainActionBar 0.0 -4.0 -1 ##$$%*&''%(#,$ 0 2 0 4 4 UIParent 0.0 -200.0 -1 ##$$%*&''%(#,$ 0 3 0 7 7 UIParent 1195.0 2.0 -1 ##$$%/&%'%(#,$ 0 4 1 5 5 UIParent -5.0 -77.0 -1 #$$$%/&('%(#,$ 0 5 1 1 4 UIParent 0.0 0.0 -1 ##$$%/&('%(#,$ 0 6 1 1 4 UIParent 0.0 -50.0 -1 ##$$%/&('%(#,$ 0 7 1 1 4 UIParent 0.0 -100.0 -1 ##$$%/&('%(#,$ 0 10 0 4 4 UIParent 0.0 -158.8 -1 ##$$&('% 0 11 0 8 6 MultiBarRight -4.0 0.0 -1 ##$$&('%,# 0 12 0 5 3 MinimapCluster -4.0 -44.5 -1 #$$$&('% 1 -1 1 4 4 UIParent 0.0 0.0 -1 ##$#%# 2 -1 1 2 2 UIParent 0.0 0.0 -1 ##$#%(&( 3 0 1 8 7 UIParent -300.0 250.0 -1 $#3# 3 1 1 6 7 UIParent 300.0 250.0 -1 %#3# 3 2 1 6 7 UIParent 520.0 265.0 -1 %#&#3# 3 3 0 0 0 UIParent 1851.0 -940.0 -1 '$(#)#-=.+/#1$3#5#6(7-7$8(9( 3 4 0 0 0 UIParent 1349.3 -928.5 -1 ,%-=.+/#0#1#2(3#5#6(7-7$8(9( 3 5 0 2 2 UIParent -270.0 -293.0 -1 &#*$3# 3 6 1 5 5 UIParent 0.0 0.0 -1 -=.+/#4$5#6(7-7$8(9( 3 7 1 4 4 UIParent 0.0 0.0 -1 3# 4 -1 0 4 4 UIParent 0.0 398.3 -1 # 5 -1 0 4 4 UIParent 473.0 -500.0 -1 # 6 0 1 2 2 UIParent -255.0 -10.0 -1 ##$#%#&.(()( 6 1 0 4 4 UIParent -297.5 -87.5 -1 ##$#%#'+(()(-$ 6 2 1 1 1 UIParent 0.0 -25.0 -1 ##$#%$&.(()(+#,-,$ 7 -1 0 4 4 UIParent 0.0 485.8 -1 # 8 -1 1 6 6 UIParent 35.0 50.0 -1 #'$A%$&i 9 -1 0 5 3 MinimapCluster -4.0 -98.8 -1 # 10 -1 1 0 0 UIParent 16.0 -116.0 -1 # 11 -1 0 5 5 UIParent -2.0 -275.0 -1 # 12 -1 0 3 3 UIParent 32.0 145.6 -1 #K$#%% 13 -1 0 0 0 UIParent 2.0 -0.0 -1 ##$#%/&- 14 -1 0 5 5 UIParent -1.5 -580.8 -1 ##$#%# 15 0 0 5 5 UIParent -39.0 179.7 -1 &- 15 1 0 0 6 Minimap 0.0 -23.0 -1 &- 16 -1 0 2 8 SecondaryStatusTrackingBarContainer 0.0 -4.0 -1 #( 17 -1 1 1 1 UIParent 0.0 -100.0 -1 ## 18 -1 0 2 8 SecondaryStatusTrackingBarContainer 0.0 -4.0 -1 #- 19 -1 1 7 7 UIParent 0.0 0.0 -1 ## 20 0 1 7 7 UIParent 0.0 310.0 -1 ##$/%$&('%(-($)#+$,$-$ 20 1 1 7 7 UIParent 0.0 240.0 -1 ##$*%$&('%(-($)#+$,$-$ 20 2 1 7 7 UIParent 0.0 370.0 -1 ##$$%$&('((-($)#+$,$-$ 20 3 1 7 7 UIParent 420.0 430.0 -1 #$$$%#&('((-($)#*#+$,$-$.-.$ 21 -1 1 7 7 UIParent -410.0 380.0 -1 #$%$&$'((()#*-*$+#,&-$.#/(0#1# 22 0 1 8 7 UIParent -457.0 336.0 -1 #$$$%#&('((#)U*$+%,$-#.#/U0% 22 1 1 1 1 UIParent 0.0 -40.0 -1 &('()U*#+% 22 2 1 1 1 UIParent 0.0 -90.0 -1 &('()U*#+% 22 3 1 1 1 UIParent 0.0 -130.0 -1 &('()U*#+% 23 -1 0 5 5 UIParent -2.0 -480.8 -1 ##$#%$&7&%'7(%)U+$,$-$.(/U 24 -1 1 1 1 UIParent 0.0 -182.0 -1 # 26 -1 1 4 4 UIParent 0.0 0.0 -1 #(]=]

-- "ultrawide", "16x9" or nil (unknown screen).
function UI.GetEditLayoutKind()
    if type(GetPhysicalScreenSize) ~= "function" then return nil end
    return NRF.Display.Kind(NRF.Display.Read(GetPhysicalScreenSize))
end

function UI.GetEditLayoutTemplate()
    local kind = UI.GetEditLayoutKind()
    if kind == "ultrawide" then return layoutString end
    if kind == "16x9" then return layoutString16x9 end
    return nil -- Unknown screen resolutions never silently overwrite a layout.
end

local function reportLayoutError(reason)
    if EventRegistry and type(reason) == "string" and not (issecretvalue and issecretvalue(reason)) then
        pcall(function()
            local stack = type(debugstack) == "function" and debugstack(2, 32, 0)
            EventRegistry:TriggerEvent("BuddyReport.HandledError", "AzerothBuddyUI", reason, stack)
        end)
    end
    return reason
end

-- Layout the setup works on. Default: the NoRushFlow layout from the shipped string. Aurora Kompakt passes
-- its own spec ({name, template(), match(name), remember}) and so only ever touches its own layout.
local function defaultSpec()
    return {name = layoutName, match = ours, template = UI.GetEditLayoutTemplate}
end

local function activeLayout(info, manager)
    local presetCount = Enum.EditModePresetLayoutsMeta.NumValues
    local layout
    if info.activeLayout > presetCount then
        layout = info.layouts[info.activeLayout - presetCount]
    elseif manager and manager.layoutInfo and manager.layoutInfo.layouts then
        layout = manager.layoutInfo.layouts[info.activeLayout]
    end
    return layout
end
local function nameOfActive(info, manager)
    local layout = activeLayout(info, manager)
    return layout and layout.layoutName
end

-- A layout that belongs to NoRushFlow: the setup layout or the Aurora Kompakt layout.
local function known(name)
    local model = NRF.KompaktModel
    return ours(name) or (model ~= nil and (name == model.LAYOUT_NAME or model.IsLegacyLayout(name)))
end

-- Layout the automatic restore after a specialization switch looks for: with Aurora Kompakt on only
-- its own layout, otherwise the setup layout (as before).
local function restoring(name)
    local kompakt = UI.Kompakt
    if kompakt and kompakt.active and NRF.KompaktModel then
        return name == NRF.KompaktModel.LAYOUT_NAME or NRF.KompaktModel.IsLegacyLayout(name)
    end
    return ours(name)
end

-- The compact layout to select: a "NoRushFlow" layout without stale default flags (the old Aurora setup layout
-- of that name has them and is not the compact one), else a legacy "Aurora Kompakt" layout that is fine.
local function compactSlot(layouts)
    local model = NRF.KompaktModel
    local function usable(layout)
        return not (model.StaleDefaults and #model.StaleDefaults(layout.systems) > 0)
    end
    local legacy
    for slot, layout in ipairs(layouts) do
        if layout.layoutName == model.LAYOUT_NAME and usable(layout) then return slot end
        if model.IsLegacyLayout(layout.layoutName) and usable(layout) then legacy = legacy or slot end
    end
    return legacy
end

-- The active layout's record (name, systems), or nil.
function UI.ActiveEditLayout()
    local ok, layout = pcall(function() return activeLayout(C_EditMode.GetLayouts(), EditModeManagerFrame) end)
    return ok and layout or nil
end

-- False while the active Edit Mode layout is unknown or flags the minimap "default position" (a Blizzard preset such as
-- "Modern" on a fresh account, or any layout that was not built by NoRushFlow). Blizzard then measures the free space
-- for the right action bars from the minimap's bottom edge (UpdateRightActionBarPositions), so the minimap must not be
-- moved down by the HUD: a space <= 0 raises "MultiBarRight:SetScale(): Scale must be > 0" at login.
function UI.MinimapMayMove()
    local layout = UI.ActiveEditLayout()
    if type(layout) ~= "table" or type(layout.systems) ~= "table" then return false end
    for _, record in ipairs(layout.systems) do
        if type(record) == "table" and record.system == 2 and record.isInDefaultPosition then return false end
    end
    return true
end

function UI.ActiveEditLayoutName()
    local ok, name = pcall(function() return nameOfActive(C_EditMode.GetLayouts(), EditModeManagerFrame) end)
    return ok and name or nil
end

-- Selects an existing layout (preset or saved) by name. Only the selection changes; like every layout
-- switch from addon code the caller reloads right after it. Returns true when it is active afterwards.
function UI.SelectEditLayout(name)
    if InCombatLockdown() or type(name) ~= "string" then return false end
    local ok, result = pcall(function()
        local info = C_EditMode.GetLayouts()
        local presetCount = Enum.EditModePresetLayoutsMeta.NumValues
        local manager = EditModeManagerFrame
        local target
        for slot, layout in ipairs(info.layouts) do
            if layout.layoutName == name then target = presetCount + slot end
        end
        if not target and manager and manager.layoutInfo and manager.layoutInfo.layouts then
            for index = 1, presetCount do
                local layout = manager.layoutInfo.layouts[index]
                if layout and layout.layoutName == name then target = index end
            end
        end
        if not target then return false end
        if info.activeLayout == target then return true end
        local activated, failure = xpcall(function() C_EditMode.SetActiveLayout(target) end, reportLayoutError)
        if not activated then error(failure, 0) end
        return true
    end)
    return ok and result == true
end

-- Explicit setup confirmation only; never change the selected layout during login.
function UI.EnableEditLayout(spec)
    if InCombatLockdown() or UI.editLayoutFinalizing then return false end
    spec = spec or defaultSpec()
    local action = L["bereits vorhanden"]
    local ok, failure = pcall(function()
        local api = C_EditMode
        assert(api and type(api.GetLayouts) == "function" and type(api.SetActiveLayout) == "function")
        if C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_EditMode") end
        local manager = EditModeManagerFrame
        assert(manager and not manager:IsForbidden(), L["Bearbeitungsmodus nicht verfügbar"])
        assert(not manager:IsShown(), L["Bitte Bearbeitungsmodus schließen"])
        local template = spec.template()
        assert(template, L["Bildschirmauflösung nicht unterstützt"])
        local replacement = api.ConvertStringToLayoutInfo(template)
        assert(type(replacement) == "table" and type(replacement.systems) == "table" and #replacement.systems > 0, L["Vorlage ungültig"])
        local function copy(value)
            if type(value) ~= "table" then return value end
            local result = {}
            for k, v in pairs(value) do result[k] = copy(v) end
            return result
        end
        -- Keep the active native chat settings when applying the layout template.
        local chatSystem = Enum.EditModeSystem.ChatFrame
        local saved = copy(api.GetLayouts())
        local presetCount = Enum.EditModePresetLayoutsMeta.NumValues
        local current
        if saved.activeLayout > presetCount then
            current = saved.layouts[saved.activeLayout - presetCount]
        else
            current = manager.layoutInfo.layouts[saved.activeLayout]
        end
        assert(current and type(current.systems) == "table", L["Layoutdaten nicht verfügbar"])
        for slot = #replacement.systems, 1, -1 do
            if replacement.systems[slot].system == chatSystem then
                table.remove(replacement.systems, slot)
            end
        end
        local hasChat
        for _, system in ipairs(current.systems) do
            if system.system == chatSystem then
                replacement.systems[#replacement.systems + 1] = copy(system)
                hasChat = true
            end
        end
        assert(hasChat, L["Layoutdaten nicht verfügbar"])
        assert(type(api.SaveLayouts) == "function", L["Layouts können nicht gespeichert werden"])
        local layoutType = Enum.EditModeLayoutType
        local index, accountCount, insertAt = nil, 0, #saved.layouts + 1
        for slot, existing in ipairs(saved.layouts) do
            if spec.match(existing.layoutName) then index = slot end
            if existing.layoutType == layoutType.Account then accountCount = accountCount + 1 end
            if existing.layoutType == layoutType.Character then insertAt = math.min(insertAt, slot) end
        end
        replacement.layoutName = spec.name
        if spec.remember then
            -- Name of the layout that was active before, so switching the preset off can go back to it.
            local before = nameOfActive(saved, manager)
            if before and not spec.match(before) then spec.remember(before) end
        end
        if index then
            local kind = saved.layouts[index].layoutType
            assert(kind ~= layoutType.Preset, L["Blizzard-Vorlagen bleiben unverändert"])
            replacement.layoutType = kind or layoutType.Account
            saved.layouts[index] = replacement
            action = L["überschrieben"]
        else
            local maxLayouts = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType
            assert(not maxLayouts or accountCount < maxLayouts, L["Layout import failed"])
            replacement.layoutType = layoutType.Account
            table.insert(saved.layouts, insertAt, replacement)
            action = L["neu importiert"]
        end

        -- Saving the snapshot avoids ImportLayout/OnLayoutAdded refreshing frames in this call.
        local savedOK, result = xpcall(function() return api.SaveLayouts(saved) end, reportLayoutError)
        if not savedOK then error(result, 0) end
        assert(result ~= false, L["Layout import failed"])
        UI.editLayoutPending = {action=action, spec=spec}
    end)
    if not ok then
        UI.Message(L["Layout konnte nicht aktiviert werden: "] .. tostring(failure))
    end
    return ok
end

-- Resolve the saved layout from the client, even if the closed manager still has its old list.
function UI.CompleteEditLayoutSetup(onReady)
    local pending = UI.editLayoutPending
    if not pending or UI.editLayoutFinalizing then return end
    UI.editLayoutFinalizing = true
    local attempts, requested = 0, nil
    local function finish()
        if UI.editLayoutPending ~= pending then UI.editLayoutFinalizing = nil; return end
        local ok, selected = pcall(function()
            assert(not InCombatLockdown(), L["Bitte nach dem Kampf erneut versuchen"])
            local manager = EditModeManagerFrame
            assert(manager and not manager:IsForbidden() and not manager:IsShown(), L["Bitte Bearbeitungsmodus schließen"])
            local info = C_EditMode.GetLayouts()
            local presetCount = Enum.EditModePresetLayoutsMeta.NumValues
            local match = pending.spec and pending.spec.match or ours
            for slot, layout in ipairs(info.layouts) do
                if match(layout.layoutName) then
                    local index = presetCount + slot
                    if info.activeLayout == index then
                        pending.action = pending.action .. L[requested and ", ausgewählt" or ", bereits aktiv"]
                        return true
                    end
                    if requested ~= index then
                        requested = index
                        local activated, failure = xpcall(function()
                            return C_EditMode.SetActiveLayout(index)
                        end, reportLayoutError)
                        if not activated then error(failure, 0) end
                    end
                    break
                end
            end
            return false
        end)
        attempts = attempts + 1
        if ok and not selected and attempts < 11 then
            C_Timer.After(0.2, finish)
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
        local info = C_EditMode.GetLayouts()
        local presetCount = Enum.EditModePresetLayoutsMeta.NumValues
        local layout
        if info.activeLayout > presetCount then
            layout = info.layouts[info.activeLayout - presetCount]
        elseif EditModeManagerFrame then
            layout = EditModeManagerFrame.layoutInfo.layouts[info.activeLayout]
        end
        return layout and layout.layoutName
    end)
    if ok and known(activeName) then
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

-- Retail remembers the active Edit Mode layout per specialization. Once this character has used
-- the NoRushFlow layout, it is selected again after a switch. Only the selection changes; the
-- preset is not applied again, so the player's own adjustments stay.
local function layoutState()
    if not (C_EditMode and C_EditMode.GetLayouts and Enum and Enum.EditModePresetLayoutsMeta) then return end
    local info = C_EditMode.GetLayouts()
    if type(info) ~= "table" or type(info.layouts) ~= "table" then return end
    local kompakt = UI.Kompakt
    if kompakt and kompakt.active and NRF.KompaktModel then
        local slot = compactSlot(info.layouts)
        if not slot then return end
        local index = Enum.EditModePresetLayoutsMeta.NumValues + slot
        return index, info.activeLayout == index
    end
    for slot, layout in ipairs(info.layouts) do
        if restoring(layout.layoutName) then
            local index = Enum.EditModePresetLayoutsMeta.NumValues + slot
            return index, info.activeLayout == index
        end
    end
end

local restorePending
-- One question and one chat hint per specialization switch (the timers and layout events below look again).
local promptShown, hintShown, specAt
local function clock() return GetTime and GetTime() or 0 end
local function say(german, english)
    local de = GetLocale and GetLocale() == "deDE"
    return de and german or (NRF.Inline and NRF.Inline(german, english)) or english
end
function UI.RememberEditLayout()
    local ok, _, active = pcall(layoutState)
    if ok and active then UI.GetCharacterSettings().usesLayout = true end
end

-- Aurora Kompakt on: the compact HUD (minimap bottom right) is account-wide, the active layout is per
-- character and specialization. Any other layout flags the right bar as default and Blizzard then fails
-- with "Scale must be > 0", so here the layout is offered even if this character never used it.
local function kompaktOn()
    local kompakt = UI.Kompakt
    return kompakt ~= nil and kompakt.active == true and NRF.KompaktModel ~= nil
end

-- True when Aurora Kompakt is on, its layout exists and is not the active one (nothing is changed).
function UI.KompaktLayoutOffered()
    if not kompaktOn() then return false end
    local ok, index, active = pcall(layoutState)
    return ok and index ~= nil and not active
end

function UI.RestoreEditLayout()
    if not UI.started or uiDB.keepLayout == false then return end
    if not kompaktOn() and not UI.GetCharacterSettings().usesLayout then return end
    if InCombatLockdown() then
        restorePending = true
        -- In combat (or a dungeon fight) nothing is asked: a hint now, the question after the fight.
        local ok, _, active = pcall(layoutState)
        if ok and active == false and not hintShown then
            hintShown = true
            UI.Message(say("Für diese Spezialisierung ist das Layout nicht aktiv. Nach dem Kampf folgt die Frage zum Neuladen.",
                "The layout is not active for this specialization. The reload prompt follows after combat."))
        end
        return
    end
    restorePending = nil
    local manager = EditModeManagerFrame
    if manager and manager.IsShown and manager:IsShown() then return end
    local ok, index, active = pcall(layoutState)
    if ok and active then promptShown = false end
    if not ok or not index or active or promptShown then return end
    promptShown = true
    -- Selecting a layout from addon code taints the action bars until the next reload; in combat
    -- Blizzard then blocks showing their buttons. So the switch and the reload happen in one click,
    -- and declining leaves Blizzard's layout for this specialization untouched.
    StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED = {
        text = kompaktOn()
            and say("Das Layout „NoRushFlow“ für diesen Charakter bzw. diese Spezialisierung laden? Die UI wird dazu neu geladen.",
                "Load the layout \"NoRushFlow\" for this character or specialization? The UI reloads for this.")
            or L["NoRushFlow-Layout für diese Spezialisierung laden? Die UI wird dazu neu geladen."],
        button1 = L["UI neu laden"],
        button2 = L["Später"],
        OnAccept = function()
            if InCombatLockdown() then return end
            local current, slot, isActive = pcall(layoutState)
            if not current or not slot then return end
            if not isActive and not xpcall(function() C_EditMode.SetActiveLayout(slot) end, reportLayoutError) then
                return
            end
            ReloadUI()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("NORUSHFLOW_LAYOUT_RESTORED")
end

local specSwitching, loginChecked
local watcher = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "EDIT_MODE_LAYOUTS_UPDATED"}) do
    pcall(watcher.RegisterEvent, watcher, event)
end
watcher:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED" then
        if unit and unit ~= "player" or not C_Timer then return end
        specSwitching, promptShown, hintShown, specAt = true, false, false, clock()
        -- Blizzard switches to the layout of the new specialization first.
        C_Timer.After(1.5, function() specSwitching = nil; UI.RestoreEditLayout() end)
        -- Entering a dungeon or a loading screen can delay that switch: look again later (one question at most).
        C_Timer.After(6, function() if not specSwitching then UI.RestoreEditLayout() end end)
        C_Timer.After(15, function() if not specSwitching then UI.RestoreEditLayout() end end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if restorePending then UI.RestoreEditLayout() end
    elseif UI.started and not specSwitching then
        UI.RememberEditLayout()
        -- Login or reload with Aurora Kompakt on: a layout that is not "NoRushFlow" is offered once.
        -- Also after every loading screen (dungeon, portal) and layout update: the game applies the layout of the
        -- specialization again there. One question at most (promptShown), nothing while the layout is right.
        if (event == "PLAYER_ENTERING_WORLD" or event == "EDIT_MODE_LAYOUTS_UPDATED") and not loginChecked
            and kompaktOn() and C_Timer then
            loginChecked = true
            C_Timer.After(3, function()
                loginChecked = nil
                if not specSwitching then UI.RestoreEditLayout() end
            end)
        end
        -- Layout data that arrives after a switch (instance entry, loading screen) is checked as well.
        if specAt and clock() - specAt < 30 then UI.RestoreEditLayout() end
    end
end)
end)
