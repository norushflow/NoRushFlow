local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
-- Keep the header and footer on the window. Only the page contents change
-- visibility, so switching tabs never recreates controls or applies settings.
function NRF.BuildMenuTabs(panel, style, hintText)
    local L = NRF.L
    local tabs = {}
    local function page(key)
        local frame = CreateFrame("Frame", nil, panel)
        frame:SetPoint("TOPLEFT", 0, -117)
        tabs[key] = {page=frame}
        return frame
    end
    local modules, bars = page("modules"), page("bars")
    local options = NRF.BuildUIOptions(page("ui"))
    local footerHeight = options and 80 or 48
    if options then
        options:SetPoint("TOPLEFT", 22, 0)
        local setup = style.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
        setup:SetSize(358, 24)
        setup:SetPoint("BOTTOM", 0, 44)
        setup:SetText(GetLocale()=="deDE" and "Setup öffnen" or Project.Inline("Setup öffnen", "Open setup"))
        setup:SetScript("OnClick", function()
            if InCombatLockdown() then NRF.Message(L["Bitte das Kampfende abwarten."]); return end
            panel:Hide()
            SlashCmdList.NORUSHFLOW("setup")
        end)
    else
        -- A legacy UI owns the HUD settings.
        tabs.ui.page:Hide()
        tabs.ui = nil
    end
    for _, tab in pairs(tabs) do tab.page:SetPoint("BOTTOMRIGHT", 0, footerHeight) end

    local function button(parent, text, x, y, width, click)
        local b = style.Button(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
        b:SetSize(width, 30)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(text)
        b:SetScript("OnClick", click)
        return b
    end
    function panel.SelectTab(key)
        if not tabs[key] then return end
        for name, tab in pairs(tabs) do
            tab.page:SetShown(name == key)
            style.Select(tab.button, name == key)
        end
    end
    local function tab(key, label, x, width)
        tabs[key].button = button(panel, label, x, -74, width, function() panel.SelectTab(key) end)
    end
    local title = GetLocale()=="deDE" and "Module" or Project.Inline("Module", "Modules")
    tab("modules", title, 22, options and 86 or 170)
    tab("bars", L["Aktionsleisten"], options and 114 or 198, options and 125 or 170)
    if options then tab("ui", L["UI-Optionen"], 245, 123) end

    local function note(parent, text, y)
        local label = style.Text(parent, "small", style.Color.muted)
        label:SetPoint("TOPLEFT", 22, y)
        label:SetWidth(346)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
        label:SetText(text)
        return label:GetStringHeight() or 0
    end
    local barModule
    local height = 0
    for _, entry in ipairs(NRF.modules) do
        local check = style.Check(CreateFrame("CheckButton", nil, modules, "UICheckButtonTemplate"))
        check:SetSize(28, 28)
        check:SetPoint("TOPLEFT", 19, -height)
        check:SetChecked(NRF.db.enabled[entry.key])
        check:SetScript("OnClick", function(self)
            NRF.db.enabled[entry.key] = self:GetChecked() and true or false
            NRF.Message(L["Modulauswahl gespeichert. Mit /reload anwenden."])
        end)
        local function open() NRF.OpenModule(entry) end
        if entry.key == "bars" then
            barModule = entry
            button(modules, L["Aktionsleisten-Vorlagen"], 55, -height, 312, function() panel.SelectTab("bars") end)
        elseif entry.key == "consumables" then
            local row = button(modules, entry.name, 55, -height, 276, open)
            local lock = NRF.CreateConsumablesLock(modules, NRF.consumablesEditing, function()
                if NRF.loaded.consumables then SlashCmdList.NRFCONSUMABLES() else open() end
            end)
            lock:SetSize(30, 30)
            lock:SetPoint("LEFT", row, "RIGHT", 6, 0)
            NRF.consumablesMenuLock = lock
        else
            local suffix = entry.key == "meters" and L[" ein / aus"] or L[" öffnen"]
            button(modules, entry.name .. suffix, 55, -height, 312, open)
        end
        height = height + 40
    end
    if NRF.BuildGatherMenu then
        local gather = NRF.BuildGatherMenu(modules)
        gather:SetPoint("TOPLEFT", 22, -height)
        height = height + 36
    end
    height = height + note(modules, hintText, -height)
    -- Size for the tallest page so the tabs stay under the pointer. The
    -- template status can grow after loading a profile or changing role.
    local fixedHeight = math.max(height, options and 78 + options.extraHeight or 0)
    local function fit(templateHeight)
        local total = math.ceil(117 + math.max(fixedHeight, 42 + templateHeight) + footerHeight)
        panel:SetHeight(total)
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        if w > 40 and h > 40 then
            panel:SetScale(math.min(1, (w - 40) / 390, (h - 40) / total))
        end
    end
    local templateHeight = 0
    if NRF.loaded.bars and NRF.Bars and NRF.Bars.BuildMenu then
        NRF.Bars.menuButton = button(bars, NRF.Bars.RowText(), 22, 0, 346, function()
            NRF.OpenModule(barModule)
        end)
        templateHeight = NRF.Bars.BuildMenu(bars, -42, fit)
    else
        note(bars, L["Modul aktivieren und die Oberfläche neu laden."], 0)
        button(bars, title, 22, -42, 346, function() panel.SelectTab("modules") end)
    end
    fit(templateHeight)
    panel.SelectTab("modules")
end
end)
