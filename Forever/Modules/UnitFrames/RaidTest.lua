local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local L = UI.L
local Style = UI.Style
local Color = Style.Color
local function partyPreview()
    if not UI.partyPreview then
        local panel = CreateFrame("Frame",nil,UIParent)
        panel:SetScale(UI.partyScale or 1)
        panel:SetAllPoints(UI.group)
        panel:SetFrameStrata("DIALOG")
        panel.cells = {}
        local samples = {{"T","Kael",92},{"","Mira",100},{"","Aren",54},{"+","Taro",98},{"","Liora",86}}
        for i, sample in ipairs(samples) do
            local cell = CreateFrame("Frame",nil,panel)
            UI.PartyFace(cell,i,panel)
            local pct = sample[3]
            local color = pct < 60 and Color.gold or Color.text
            cell.role:SetText(sample[1])
            cell.name:SetText(sample[2])
            cell.percent = UI.Text(cell,12,"CENTER",nil,0,-5,color)
            cell.percent:SetFormattedText(pct < 60 and "! %d %%" or "%d %%",pct)
            cell.health:SetMinMaxValues(0,100)
            cell.health:SetValue(pct)
            cell.warning = pct < 60
            UI.PaintSample(cell,i)
            panel.cells[i]=cell
        end
        panel:RegisterEvent("PLAYER_REGEN_DISABLED")
        panel:RegisterEvent("GROUP_ROSTER_UPDATE")
        panel:SetScript("OnEvent",function(self) self:Hide() end)
        panel:SetScript("OnHide",function() if UI.PartyPreviewChanged then UI.PartyPreviewChanged() end end)
        UI.partyPreview=panel
    end
    UI.partyPreview:Show()
    if UI.PartyPreviewChanged then UI.PartyPreviewChanged() end
end

function UI.RaidTest(argument)
    if InCombatLockdown() then UI.Message(L["Raid-Vorschau nur außerhalb des Kampfes."]); return end
    if UI.partyPreview then UI.partyPreview:Hide() end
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
    if count == 5 then
        if UI.raidPreview then UI.raidPreview:Hide() end
        return partyPreview()
    end
    local panel = UI.raidPreview
    if not panel then
        -- Bare preview cells at the live raid anchor; no window decoration.
        panel = CreateFrame("Frame", nil, UIParent)
        UI.raidPreview = panel
        panel:SetFrameStrata("DIALOG")
        panel.cells = {}
        for i=1,40 do
            local cell = CreateFrame("Frame", nil, panel)
            cell:SetSize(56, 58)
            local health = CreateFrame("StatusBar", nil, cell)
            health:SetPoint("TOPLEFT", 1, -30)
            health:SetSize(54, 5)
            UI.StyleUnitSurface(cell, health, true)
            cell.health = health
            UI.PaintSample(cell,i)
            health:SetMinMaxValues(0, 100)
            local percent = 100 - ((i*7)%70)
            health:SetValue(percent)
            local overlay = CreateFrame("Frame", nil, cell)
            overlay:SetAllPoints(cell)
            overlay:SetFrameLevel(health:GetFrameLevel()+1)
            local role = i % 5 == 1 and "T" or i % 5 == 2 and "+" or ""
            UI.Text(overlay, 9, "TOPLEFT", nil, 3, -3, Color.gold):SetText(role)
            UI.Text(overlay, 10, "TOP", nil, 4, -3):SetFormattedText("Raid %02d", i)
            local color = percent <= 40 and Color.danger or percent <= 75 and Color.gold or Color.text
            local label = UI.Text(overlay, 9, "CENTER", nil, 0, 8, color)
            label:SetFormattedText(percent <= 75 and "! %d %%" or "%d %%", percent)
            local power = cell:CreateTexture(nil, "ARTWORK")
            power:SetPoint("BOTTOMLEFT", 2, 2)
            power:SetSize(52, 2)
            Style.BarTexture(power)
            power:SetVertexColor(unpack(Color.info))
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
    local scale, width, height, x, y = UI.RaidLayout(count)
    panel:SetSize(width, height)
    UI.Anchor(panel, "raid", "TOPLEFT", x, y)
    for i, cell in ipairs(panel.cells) do
        cell:SetScale(scale)
        cell:ClearAllPoints()
        local column, row = UI.RaidCell(i)
        cell:SetPoint("TOPLEFT", panel, "TOPLEFT", column, row)
        if i <= count then cell:Show() else cell:Hide() end
    end
    panel:Show()
end
end)
