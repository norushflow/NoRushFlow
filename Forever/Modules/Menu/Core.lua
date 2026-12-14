local _, Project = ...
Project.Register("Forever", "NRF", function(...)
local addonName, NRF = ...
local L = NRF.L
NRF.modules = {
    {key="characters", name=L["Charaktere"], loader="LoadCharacters", command="NRFCHARS"},
    {key="transmog", name=L["Dungeon-Transmog"], loader="LoadTransmog", command="NRFTRANSMOG"},
    {key="meters", name=L["Schaden und Heilung"], loader="LoadMeters", command="NRFMETERS"},
    {key="bars", name=L["Aktionsleisten"], loader="LoadBars", command="NRFBARS", argument="status"},
    {key="mail", name=L["Berufspost"], loader="LoadMail", command="NRFMAIL"},
    {key="consumables", name=L["Verbrauchsgüter"], loader="LoadConsumables",
        command="NRFCONSUMABLES", defaultEnabled=false},
    {key="rings", name=L["Ringmenü"], loader="LoadRings", command="NRFRING"},
}
function NRF.Foreign(frame, action)
    if (issecretvalue and issecretvalue(frame)) or not frame then return false end
    return pcall(function()
        local forbidden = frame:IsForbidden()
        if (issecretvalue and issecretvalue(forbidden)) or forbidden then error("forbidden") end
        return action(frame)
    end)
end
function NRF.HideTooltip()
    NRF.Foreign(GameTooltip, function(tooltip) tooltip:Hide() end)
end
function NRF.Message(text)
    local style = NRF.Style
    print(style.Hex(style.Color.gold) .. "NoRushFlow:|r " .. text)
end
function NRF.OpenModule(module)
    if module.key ~= "bars" and NRF.panel then NRF.panel:Hide() end
    if not NRF.loaded[module.key] then NRF.Message(L["Modul aktivieren und die Oberfläche neu laden."]); return end
    if module.key == "bars" then
        if NRF.Bars and NRF.Bars.SetAutomatic then
            NRF.Bars.SetAutomatic(not NRF.db.bars.automatic)
        end
    else
        local handler = SlashCmdList[module.command]
        if handler then
            handler(module.argument or "")
        end
    end
end
function NRF.SetConsumablesLockIcon(button, editing)
    local state = editing and "Unlocked" or "Locked"
    button:SetNormalTexture("Interface\\Buttons\\LockButton-" .. state .. "-Up")
    button:SetPushedTexture("Interface\\Buttons\\LockButton-" .. state .. "-Down")
    for _, texture in ipairs({button:GetNormalTexture(), button:GetPushedTexture()}) do
        texture:SetTexCoord(.12, .88, .12, .88)
    end
end

function NRF.CreateConsumablesLock(parent, editing, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(24, 24)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    NRF.SetConsumablesLockIcon(button, editing)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        local tooltip = NRF.Style.Tooltip(self, "ANCHOR_RIGHT")
        tooltip:SetText(L["Verbrauchsgüter · Bearbeitungsmodus"])
        NRF.Style.ShowTooltip()
    end)
    button:SetScript("OnLeave", NRF.Style.HideTooltip)
    return button
end

function NRF.Toggle(tab)
    if not NRF.panel then
        local style = Project.NativeMenu(NRF.Style)
        local panel = CreateFrame("Frame", "ForeverbuddyPanel", UIParent, "BackdropTemplate")
        NRF.panel = panel
        panel:SetSize(390, 500)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG")
        panel:SetClampedToScreen(true)
        panel:SetMovable(true)
        panel:EnableMouse(true)
        panel:RegisterForDrag("LeftButton")
        panel:SetScript("OnDragStart", panel.StartMoving)
        panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
        style.Window(panel,66)
        local title = style.Text(panel,"title")
        title:SetPoint("TOPLEFT",90,-25); title:SetText("NoRushFlow")
        -- Blizzard's title bar covers the top of the window; keep the logo below it.
        Project.SetMenuLogo(panel, 64, -45)
        local sub = style.Text(panel,"small",style.Color.muted)
        sub:SetPoint("TOPLEFT",90,-49); sub:SetText(L["Dein Begleiter in Forever"])
        local close = style.Close(CreateFrame("Button",nil,panel,"UIPanelCloseButton"))
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,1)
        NRF.BuildMenuTabs(panel, style,
            L["Häkchen: Modul beim Start laden. Änderungen mit /reload anwenden. Aktionsleisten-Vorlagen gelten je Klasse und Rolle."])
        local reload = style.Button(CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"))
        reload:SetSize(170,24); reload:SetPoint("BOTTOMRIGHT",-16,12)
        -- Second entry point next to the spellbook tab: opens the spellbook with the rotation editor.
        local rotation = style.Button(CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"))
        rotation:SetSize(170,24); rotation:SetPoint("BOTTOMLEFT",16,12)
        rotation:SetText(L["Rotation öffnen"])
        rotation:SetScript("OnClick",function()
            if InCombatLockdown() then NRF.Message(L["Bitte das Kampfende abwarten."]); return end
            panel:Hide()
            SlashCmdList.NORUSHFLOW("rotation")
        end)
        reload:SetText(L["Oberfläche neu laden"])
        reload:SetScript("OnClick",function()
            if InCombatLockdown() then NRF.Message(L["Bitte das Kampfende abwarten."]); return end
            ReloadUI()
        end)
        UISpecialFrames[#UISpecialFrames+1] = "ForeverbuddyPanel"
    elseif not tab then NRF.panel:SetShown(not NRF.panel:IsShown()) end
    if tab then
        NRF.panel:Show()
        NRF.panel.SelectTab(tab)
    end
end
function NRF.CreateMinimap()
    local style = NRF.Style
    local color = style.Color
    local button = CreateFrame("Button","ForeverbuddyMinimapButton",Minimap)
    button:SetSize(32,32); button:SetFrameStrata("MEDIUM")
    local icon = button:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("TOPLEFT",3,-3); icon:SetPoint("BOTTOMRIGHT",-3,3)
    Project.SetMinimapLogo(button, icon)
    local ring = button:CreateTexture(nil,"OVERLAY")
    ring:SetSize(52,52); ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetVertexColor(unpack(Project.AuroraMenu(style).Color.amber))
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local function place()
        NRF.Foreign(Minimap, function(map)
        local width, height = map:GetWidth(), map:GetHeight()
        if (issecretvalue and (issecretvalue(width) or issecretvalue(height)))
            or type(width)~="number" or type(height)~="number" then return end
        local angle = math.rad(NRF.db.minimap.angle)
        button:ClearAllPoints()
        button:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*(width/2+8),math.sin(angle)*(height/2+8))
        end)
    end
    button:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp")
    button:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" then
            NRF.OpenModule(NRF.modules[1])
        elseif mouse=="MiddleButton" then
            NRF.Meters.Toggle()
        elseif mouse=="LeftButton" then
            NRF.Toggle()
        end
    end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function()
            NRF.Foreign(Minimap, function(map)
            local x,y = GetCursorPosition()
            local cx,cy = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            for _,value in ipairs({x,y,cx,cy,scale}) do
                if (issecretvalue and issecretvalue(value)) or type(value)~="number" then return end
            end
            if not x or not y or not cx or not cy or not scale or scale<=0 then return end
            NRF.db.minimap.angle = math.deg(math.atan2(y/scale-cy,x/scale-cx))
            place()
            end)
        end)
    end)
    button:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    button:SetScript("OnEnter",function(self)
        local tooltip = style.Tooltip(self,"ANCHOR_LEFT")
        tooltip:AddLine("NoRushFlow",unpack(color.gold,1,3))
        tooltip:AddLine(L["Linksklick: Zentrale"],unpack(color.text,1,3))
        tooltip:AddLine(L["Rechtsklick: Charaktere"],unpack(color.text,1,3))
        tooltip:AddLine(L["Mittelklick: Schaden und Heilung umschalten"],unpack(color.text,1,3))
        tooltip:AddLine(L["Ziehen: Position ändern"],unpack(color.muted,1,3))
        style.ShowTooltip()
    end)
    button:SetScript("OnLeave",style.HideTooltip)
    button:SetScript("OnHide",style.HideTooltip)
    place()
end
end)
