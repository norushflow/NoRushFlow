local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF, config = ...
local legacyUI = {Forever = "Foreverbuddyui", Retail = "AzerothBuddyUI"}

-- Menu section for settings of the NoRushFlow HUD. The HUD owns these values
-- in account.ui; the section stays away while an older UI addon replaces it.
function NRF.BuildUIOptions(parent)
    -- The locale files load after this one; read the table only when the menu opens.
    local L = NRF.L
    local uiDB = config.account.ui
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(uiDB) ~= "table" or (isLoaded and isLoaded(legacyUI[Project.client])) then return end
    -- Match the menu around it: Blizzard look on Forever, Aurora on Retail.
    local style = (Project.client == "Forever" and Project.NativeMenu or Project.AuroraMenu)(NRF.Style)
    local section = CreateFrame("Frame", nil, parent)
    section:SetSize(346, 78)
    local heading = style.Text(section, "heading")
    heading:SetPoint("TOPLEFT", 0, 0)
    heading:SetText(L["UI-Optionen"])

    local check = CreateFrame("CheckButton", nil, section, "UICheckButtonTemplate")
    style.Check(check)
    check:SetSize(28, 28)
    check:SetPoint("TOPLEFT", -3, -18)
    check:SetChecked(uiDB.groupFrames ~= false)
    check:SetScript("OnClick", function(self)
        uiDB.groupFrames = self:GetChecked() and true or false
        NRF.Message(L["Gruppenfenster gespeichert. Mit /reload anwenden."])
    end)
    local label = style.Text(section, "body")
    label:SetPoint("LEFT", check, "RIGHT", 6, 0)
    label:SetText(L["Eigene Gruppen- und Raidfenster"])
    if label.SetWidth then
        label:SetWidth(346 - 40)
        label:SetJustifyH("LEFT")
    end

    local raidLabel = style.Text(section, "small", style.Color.muted)
    raidLabel:SetPoint("LEFT", section, "TOPLEFT", 0, -65)
    raidLabel:SetText(L["Raidtest"])
    -- Preview size shown in the label. Plus and minus move in steps of five.
    local count
    local function raidTest(size)
        SlashCmdList.NORUSHFLOW("ui raidtest " .. (size or "off"))
        if InCombatLockdown() then return end
        count = size
        raidLabel:SetText(size and (L["Raidtest"] .. ": " .. size) or L["Raidtest"])
    end
    local buttons = {
        {"5", function() return 5 end},
        {"10", function() return 10 end},
        {"20", function() return 20 end},
        {"-", function() return math.max(5, (count or 10) - 5) end},
        {"+", function() return math.min(40, (count or 0) + 5) end},
        {L["Aus"], function() return nil end},
    }
    -- The buttons start behind the label (also with the count shown) and shrink to fit the section.
    local labelWidth = 0
    if raidLabel.GetStringWidth then
        for _, sample in ipairs({L["Raidtest"], L["Raidtest"] .. ": 40"}) do
            raidLabel:SetText(sample)
            labelWidth = math.max(labelWidth, raidLabel:GetStringWidth() or 0)
        end
        raidLabel:SetText(L["Raidtest"])
    end
    local startX = math.max(86, math.ceil(labelWidth) + 10)
    -- The last button ("Off") takes the room its text needs; the number buttons share the rest.
    local lastWidth = 40
    local function build(index, entry, width, x)
        local button = style.Button(CreateFrame("Button", nil, section, "UIPanelButtonTemplate"))
        button:SetSize(width, 24)
        button:SetPoint("TOPLEFT", x, -53)
        button:SetText(entry[1])
        button:SetScript("OnClick", function() raidTest(entry[2]()) end)
        return button
    end
    do
        local probe = CreateFrame("Button", nil, section, "UIPanelButtonTemplate")
        probe:SetSize(120, 24)
        probe:SetText(buttons[#buttons][1])
        local label = probe.GetFontString and probe:GetFontString()
        if label and label.GetStringWidth then
            lastWidth = math.max(40, math.min(84, math.ceil(label:GetStringWidth() or 0) + 16))
        end
        probe:Hide()
    end
    local numberWidth = math.max(26, math.min(40, math.floor((346 - startX - lastWidth - 4 * #buttons) / (#buttons - 1))))
    local x = startX
    for index, entry in ipairs(buttons) do
        local width = index == #buttons and lastWidth or numberWidth
        build(index, entry, width, x)
        x = x + width + 4
    end
    -- Only Retail keeps one Edit Mode layout per specialization.
    if Project.client == "Retail" then
        local keep = CreateFrame("CheckButton", nil, section, "UICheckButtonTemplate")
        style.Check(keep)
        keep:SetSize(28, 28)
        keep:SetPoint("TOPLEFT", -3, -80)
        keep:SetChecked(uiDB.keepLayout ~= false)
        keep:SetScript("OnClick", function(self)
            uiDB.keepLayout = self:GetChecked() and true or false
        end)
        local keepLabel = style.Text(section, "body")
        keepLabel:SetPoint("LEFT", keep, "RIGHT", 6, 0)
        keepLabel:SetText(L["Layout nach Spec-Wechsel wiederherstellen"])
        if keepLabel.SetWidth then
            keepLabel:SetWidth(346 - 40)
            keepLabel:SetJustifyH("LEFT")
            keepLabel:SetWordWrap(true)
        end
        local wrapped = keepLabel.GetStringHeight and (keepLabel:GetStringHeight() or 0) > 20
        -- Blizzard's bag bar (bottom right) is hidden by default; the bags still open with B.
        local bagY = wrapped and -124 or -108
        local bags = CreateFrame("CheckButton", nil, section, "UICheckButtonTemplate")
        style.Check(bags)
        bags:SetSize(28, 28)
        bags:SetPoint("TOPLEFT", -3, bagY)
        bags:SetChecked(uiDB.hideBags ~= false)
        bags:SetScript("OnClick", function(self)
            uiDB.hideBags = self:GetChecked() and true or false
            if NRF.RefreshBagBar then NRF.RefreshBagBar() end
        end)
        local bagsLabel = style.Text(section, "body")
        bagsLabel:SetPoint("LEFT", bags, "RIGHT", 6, 0)
        bagsLabel:SetText(L["Taschenleiste unten rechts ausblenden"])
        if bagsLabel.SetWidth then
            bagsLabel:SetWidth(346 - 40)
            bagsLabel:SetJustifyH("LEFT")
            bagsLabel:SetWordWrap(true)
        end
        local bagsWrapped = bagsLabel.GetStringHeight and (bagsLabel:GetStringHeight() or 0) > 20
        -- Own bag window (module Bags.lua): auto = on unless Baganator or Syndicator is loaded.
        local bagWindowY = bagY - (bagsWrapped and 44 or 28)
        config.account.bags = type(config.account.bags) == "table" and config.account.bags or {}
        local bagDB = config.account.bags
        local window = CreateFrame("CheckButton", nil, section, "UICheckButtonTemplate")
        style.Check(window)
        window:SetSize(28, 28)
        window:SetPoint("TOPLEFT", -3, bagWindowY)
        local function other()
            local check = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
            return check and (check("Baganator") or check("Syndicator"))
        end
        window:SetChecked(bagDB.enabled == true or (bagDB.enabled == nil and not other()))
        window:SetScript("OnClick", function(self)
            bagDB.enabled = self:GetChecked() and true or false
        end)
        local windowLabel = style.Text(section, "body")
        windowLabel:SetPoint("LEFT", window, "RIGHT", 6, 0)
        windowLabel:SetText(L["Eigenes Taschenfenster verwenden (nach /reload)"])
        if windowLabel.SetWidth then
            windowLabel:SetWidth(346 - 40)
            windowLabel:SetJustifyH("LEFT")
            windowLabel:SetWordWrap(true)
        end
        local windowWrapped = windowLabel.GetStringHeight and (windowLabel:GetStringHeight() or 0) > 20
        -- Aurora Kompakt: optional flat HUD preset (module Kompakt); the switch applies after /reload.
        local kompaktY = bagWindowY - (windowWrapped and 44 or 28)
        local model = Project.KompaktModel
        local compact = CreateFrame("CheckButton", nil, section, "UICheckButtonTemplate")
        style.Check(compact)
        compact:SetSize(28, 28)
        compact:SetPoint("TOPLEFT", -3, kompaktY)
        compact:SetChecked(model and model.IsEnabled(uiDB) or false)
        if not model then compact:Disable() end
        compact:SetScript("OnClick", function(self)
            if not model then return end
            local wanted = self:GetChecked() and true or false
            if Project.KompaktSwitch then
                -- Asks first, creates or leaves the own Edit Mode layout, then reloads; Cancel restores the box.
                Project.KompaktSwitch(wanted, function() self:SetChecked(not wanted) end)
            else
                self:SetChecked(not wanted)
            end
        end)
        local compactLabel = style.Text(section, "body")
        compactLabel:SetPoint("LEFT", compact, "RIGHT", 6, 0)
        local de = GetLocale() == "deDE"
        compactLabel:SetText(de and "Aurora Kompakt (optionales HUD-Preset mit eigenem Layout)"
            or Project.Inline("Aurora Kompakt (optionales HUD-Preset mit eigenem Layout)", "Aurora Compact (optional HUD preset with its own layout)"))
        if compactLabel.SetWidth then
            compactLabel:SetWidth(346 - 40)
            compactLabel:SetJustifyH("LEFT")
            compactLabel:SetWordWrap(true)
        end
        local compactWrapped = compactLabel.GetStringHeight and (compactLabel:GetStringHeight() or 0) > 20
        local height = (wrapped and 124 or 108) + (bagsWrapped and 44 or 28) + (windowWrapped and 44 or 28)
            + (compactWrapped and 44 or 28)
        section:SetHeight(height)
        section.extraHeight = height - 78
    end
    return section
end
end)
