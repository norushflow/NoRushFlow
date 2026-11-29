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
    for index, entry in ipairs(buttons) do
        local button = style.Button(CreateFrame("Button", nil, section, "UIPanelButtonTemplate"))
        button:SetSize(40, 24)
        button:SetPoint("TOPLEFT", 86 + (index - 1) * 44, -53)
        button:SetText(entry[1])
        button:SetScript("OnClick", function() raidTest(entry[2]()) end)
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
        section:SetHeight(108)
        section.extraHeight = 30
    end
    return section
end
end)
