local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
local L = UI.L
local classes = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER"}
function UI.RaidTest(argument)
    if InCombatLockdown() then UI.Message(L["Raid-Vorschau nur außerhalb des Kampfes."]); return end
    if argument == "off" then
        if UI.raidPreview then UI.raidPreview:Hide() end
        return
    end
    if not UI.raidAnchor then
        UI.Message(L["Gruppenfenster aktivieren: /nrf ui groupframes on"])
        return
    end
    local count = argument == "" and 20 or tonumber(argument)
    if not count or count < 1 or count > 40 or count ~= math.floor(count) then
        UI.Message(L["/nrf ui raidtest 1–40 (z. B. 10, 20, 25, 30, 40) · /nrf ui raidtest off"])
        return
    end
    local panel = UI.raidPreview
    if not panel then
        -- Bare preview cells at the live raid anchor; no window decoration.
        panel = CreateFrame("Frame", nil, UIParent)
        UI.raidPreview = panel
        -- Same corner as the live grid: top-right with Aurora Kompakt, top-centre otherwise.
        if UI.Kompakt and UI.Kompakt.active then panel:SetPoint("TOPRIGHT", UI.raidAnchor, "TOPRIGHT", 0, 0)
        else panel:SetPoint("TOP", UI.raidAnchor, "TOP", 0, 0) end
        panel:SetFrameStrata("DIALOG")
        panel.cells = {}
        for i=1,40 do
            local cell = CreateFrame("Frame", nil, panel)
            local size = UI.GroupCell
            cell:SetSize(size.width, size.height)
            UI.CreateGroupMeters(cell, size.width, size.height)
            local color = RAID_CLASS_COLORS[classes[(i-1)%#classes+1]] or {r=.2,g=.6,b=.8}
            local health, power = cell.health, cell.power
            health:SetStatusBarColor(color.r, color.g, color.b)
            health:SetMinMaxValues(0, 100)
            local percent = 100 - ((i*7)%45)
            health:SetValue(percent)
            if cell.bodyFill then
                cell.bodyFill:SetStatusBarColor(unpack(UI.Kompakt.pal.bodyFill))
                cell.bodyFill:SetMinMaxValues(0, 100)
                cell.bodyFill:SetValue(percent)
            end
            local overlay = CreateFrame("Frame", nil, cell)
            overlay:SetAllPoints(cell)
            overlay:SetFrameLevel(health:GetFrameLevel()+1)
            if UI.Kompakt and UI.Kompakt.active then
                local size = UI.Kompakt.Size("group")
                local name = UI.UnitText(overlay, size, "TOPLEFT", 4, -9)
                name:SetPoint("RIGHT", overlay, "RIGHT", -3, 0)
                name:SetJustifyH("LEFT")
                name:SetWordWrap(false)
                name:SetFormattedText(i == 1 and "Crennhildur" or "Raid %02d", i)
                -- Like the live cards: the percentage only below full health.
                local label = UI.UnitText(overlay, size, "BOTTOMRIGHT", -3, 6, .86, .93, .88)
                label:SetFormattedText("%d%%", percent)
                label:SetShown(percent < 100)
            else
                UI.UnitText(overlay, 10, "CENTER", 0, 6):SetFormattedText("Raid %02d", i)
                local label = UI.UnitText(overlay, 11, "BOTTOM", 0, 17, .2, 1, .05)
                label:SetFormattedText("%d%%", percent)
            end
            power:SetStatusBarColor(.15, .55, 1)
            power:SetValue(1)
            -- Static sample debuffs only; preview never registers live unit auras.
            cell.debuffIcons = {}
            for j, texture in ipairs({"Spell_Shadow_ShadowWordPain", "Spell_Frost_FrostNova", "Ability_Poisons"}) do
                local icon = overlay:CreateTexture(nil, "ARTWORK")
                icon:SetSize(10, 10)
                icon:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 3+(j-1)*11, 4)
                icon:SetTexture("Interface\\Icons\\"..texture)
                icon:SetTexCoord(.07, .93, .07, .93)
                cell.debuffIcons[j] = icon
            end
            panel.cells[i] = cell
        end
        panel:RegisterEvent("PLAYER_REGEN_DISABLED")
        panel:SetScript("OnEvent", function(self) self:Hide() end)
    end
    local scale, rows, _, columns, vertical = UI.RaidLayout(count)
    local kompakt = UI.Kompakt and UI.Kompakt.active
    if kompakt then
        -- Like the live grid: five cards per column, more columns grow to the left.
        scale, columns, rows, vertical = 1, math.ceil(count / 5), math.min(5, count), true
    end
    local step = UI.GroupCell
    panel:SetSize((columns*step.stepX-3)*scale, (rows*step.stepY-2)*scale)
    for i, cell in ipairs(panel.cells) do
        cell:SetScale(scale)
        cell:ClearAllPoints()
        local column, row = UI.RaidCell(i, vertical, columns, rows)
        if kompakt then
            cell:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -column*step.stepX, -row*step.stepY)
        else
            cell:SetPoint("TOPLEFT", panel, "TOPLEFT", column*step.stepX, -row*step.stepY)
        end
        if i <= count then cell:Show() else cell:Hide() end
    end
    panel:Show()
end
end)
