local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI, config = ...
-- Forever: own vendor window (see createPanel); pages 1 and 2 side by side inside one continuous frame.
-- With more than 10 items on the merchant tab the window is twice as wide and the page-2 buttons are
-- placed one window width to the right. Buttons 11-20 are filled by Blizzard, but not shown by it.
-- Switchable with merchantWide=false; nothing is changed in combat.
local settings = config and config.account and config.account.ui or {}
if settings.merchantWide == false then return end

local PER_PAGE = 10
local events = CreateFrame("Frame")
local state = {}
local panel
local C = {ground = {.055, .05, .045, .98}, inset = {.02, .02, .02, .85}, border = {.62, .46, .18, 1},
    insetBorder = {.30, .24, .13, 1}, title = {.20, .125, .06, 1}}

local function item(index) return _G["MerchantItem" .. index] end

local function capture()
    if state.captured then return true end
    if not MerchantFrame or not item(1) or not item(2) or not item(3) then return false end
    state.first = {item(1):GetPoint()}
    state.second = {item(2):GetPoint()}
    state.third = {item(3):GetPoint()}
    state.buyback = {}
    for index = 11, 12 do
        local button = item(index)
        if button then state.buyback[index] = {button:GetPoint()} end
    end
    state.captured = true
    return true
end

local function createButtons()
    for index = 1, 20 do
        if not item(index) then
            local ok = pcall(CreateFrame, "Frame", "MerchantItem" .. index, MerchantFrame, "MerchantItemTemplate")
            if not ok or not item(index) then return false end
        end
    end
    return true
end

local function solid(frame, layer, color)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    return texture
end

local function border(frame, color, size, layer)
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local edge = solid(frame, layer or "BORDER", color)
        if side == "TOP" or side == "BOTTOM" then
            edge:SetPoint(side .. "LEFT"); edge:SetPoint(side .. "RIGHT"); edge:SetHeight(size)
        else
            edge:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, -size)
            edge:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, size)
            edge:SetWidth(size)
        end
    end
end

-- Own window: a plain frame that draws the whole vendor look (gold-brown border, title bar with
-- portrait, name and close button, dark ground, one inset per page). Blizzard's MerchantFrame stays
-- as the invisible logic layer (alpha 0, no art); everything the player uses is moved into the window.
local MOVED = {"MerchantSellAllJunkButton", "MerchantRepairAllButton", "MerchantRepairItemButton",
    "MerchantGuildBankRepairButton", "MerchantBuyBackItem", "MerchantMoneyFrame", "MerchantPrevPageButton",
    "MerchantNextPageButton", "MerchantPageText", "MerchantRepairText", "MerchantFrameTab1",
    "MerchantFrameTab2", "MerchantFrameLootFilter", "MerchantToggleAltCurrencyButton"}

local function bar(frame, color, a, b, height)
    local t = solid(frame, "ARTWORK", color)
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", a, -6)
    t:SetPoint("TOPRIGHT", frame, "TOPRIGHT", b, -6)
    t:SetHeight(height)
    return t
end

local function createPanel()
    if panel then return panel end
    local ok, frame = pcall(CreateFrame, "Frame", "NoRushFlowMerchantWindow", UIParent)
    if not ok or not frame then return end
    pcall(function()
        frame:SetFrameStrata(MerchantFrame:GetFrameStrata())
        frame:SetFrameLevel(MerchantFrame:GetFrameLevel())
    end)
    frame:EnableMouse(true)
    solid(frame, "BACKGROUND", C.ground):SetAllPoints(frame)
    border(frame, C.border, 2)
    bar(frame, C.title, 6, -6, 30)
    frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.name:SetPoint("TOP", frame, "TOP", 0, -14)
    -- Round portrait with a gold ring.
    pcall(function()
        local ring = solid(frame, "OVERLAY", C.border)
        ring:SetSize(60, 60); ring:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 8)
        local portrait = frame:CreateTexture(nil, "OVERLAY", nil, 1)
        portrait:SetSize(54, 54); portrait:SetPoint("CENTER", ring, "CENTER")
        for _, texture in ipairs({ring, portrait}) do
            local mask = frame:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            mask:SetAllPoints(texture)
            texture:AddMaskTexture(mask)
        end
        frame.portrait = portrait
    end)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() HideUIPanel(MerchantFrame) end)
    frame.insets = {}
    for index = 1, 2 do
        local inset = {ground = solid(frame, "BACKGROUND", C.inset)}
        inset.ground:SetDrawLayer("BACKGROUND", 1)
        inset.lines = {}
        for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
            inset.lines[side] = solid(frame, "BORDER", C.insetBorder)
        end
        frame.insets[index] = inset
    end
    panel = frame
    return frame
end

local function placeInset(inset, from, to)
    local g, l = inset.ground, inset.lines
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", from, "TOPLEFT", -6, 6)
    g:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", 6, -6)
    g:Show()
    for side, t in pairs(l) do
        t:ClearAllPoints()
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT", g, side .. "LEFT"); t:SetPoint(side .. "RIGHT", g, side .. "RIGHT"); t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side, g, "TOP" .. side); t:SetPoint("BOTTOM" .. side, g, "BOTTOM" .. side); t:SetWidth(1)
        end
        t:Show()
    end
end

local function hideInset(inset)
    inset.ground:Hide()
    for _, t in pairs(inset.lines) do t:Hide() end
end

local function refreshHead()
    if not panel then return end
    pcall(function() panel.name:SetText(UnitName("npc") or UnitName("target") or "") end)
    pcall(function() if panel.portrait then SetPortraitTexture(panel.portrait, "npc") end end)
end

-- Reparent what the player uses into the window; Blizzard's anchors (relative to MerchantFrame) stay.
local function adopt()
    if state.adopted then return end
    local frame = createPanel()
    if not frame then return end
    for index = 1, 20 do
        local button = item(index)
        if button then pcall(button.SetParent, button, frame) end
    end
    for _, name in ipairs(MOVED) do
        local object = _G[name]
        if object and object.SetParent then pcall(object.SetParent, object, frame) end
    end
    pcall(MerchantFrame.SetAlpha, MerchantFrame, 0)
    pcall(MerchantFrame.EnableMouse, MerchantFrame, false)
    state.adopted = true
end

local function place(extra, wide, buyback, items)
    local frame = createPanel()
    if not frame then return end
    local anchor = MerchantFrame.NineSlice or MerchantFrame
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    frame:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", extra, 0)
    frame:SetShown(MerchantFrame:IsShown())
    refreshHead()
    local first = item(1)
    local last = item(buyback and (BUYBACK_ITEMS_PER_PAGE or 12) or 10)
    if first and last then placeInset(frame.insets[1], first, last) end
    if wide and item(11) and item(20) then placeInset(frame.insets[2], item(11), item(20)) else hideInset(frame.insets[2]) end
end

local function showWide(width, items)
    place(width, true, false, items)
    local count = items - ((MerchantFrame.page or 1) - 1) * PER_PAGE
    for index = 11, 20 do
        local button = item(index)
        button:ClearAllPoints()
        if index <= count then button:Show() else button:Hide() end
        local slot = index - 10
        local p = state.first
        if slot == 1 then
            button:SetPoint(p[1], MerchantFrame, p[3], (p[4] or 0) + width, p[5])
        elseif slot % 2 == 0 then
            local q = state.second
            button:SetPoint(q[1], item(index - 1), q[3], q[4], q[5])
        else
            local q = state.third
            button:SetPoint(q[1], item(index - 2), q[3], q[4], q[5])
        end
    end
end

local function showNormal(buyback, items)
    place(0, false, buyback, items)
    for index, p in pairs(state.buyback) do
        local button = item(index)
        button:ClearAllPoints()
        button:SetPoint(p[1], p[2], p[3], p[4], p[5])
    end
    for index = (buyback and (BUYBACK_ITEMS_PER_PAGE or 12) or 10) + 1, 20 do
        local button = item(index)
        if button then button:Hide() end
    end
end

local function layout()
    if not state.ready or InCombatLockdown() then return end
    local items = GetMerchantNumItems and GetMerchantNumItems() or 0
    local tab1 = MerchantFrame.selectedTab == nil or MerchantFrame.selectedTab == 1
    if tab1 and type(items) == "number" and items > 10 then
        showWide(MerchantFrame:GetWidth() or 336, items)
    else
        showNormal(not tab1, items)
    end
end

local function setup()
    if state.ready or InCombatLockdown() then return end
    if type(MerchantFrame_Update) ~= "function" or not capture() or not createButtons() then return end
    -- Only now, with all 20 buttons present, is the page size changed.
    MERCHANT_ITEMS_PER_PAGE = 20
    PER_PAGE = 20
    adopt()
    state.ready = true
    hooksecurefunc("MerchantFrame_Update", layout)
    MerchantFrame:HookScript("OnShow", function() if panel then panel:Show(); layout() end end)
    MerchantFrame:HookScript("OnHide", function() if panel then panel:Hide() end end)
    events:RegisterEvent("MERCHANT_SHOW")
    events:RegisterEvent("UNIT_PORTRAIT_UPDATE")
    if MerchantFrame:IsShown() then pcall(MerchantFrame_Update) end
end

-- /nrfmerchant: state of the second block, for a vendor with more than 10 items.
SLASH_NRFMERCHANT1 = "/nrfmerchant"
SlashCmdList.NRFMERCHANT = function()
    local eleven = item(11)
    print(("NoRushFlow Händler: ready=%s items=%s perPage=%s page=%s item11 shown=%s tab=%s"):format(
        tostring(state.ready), tostring(GetMerchantNumItems and GetMerchantNumItems()),
        tostring(MERCHANT_ITEMS_PER_PAGE), tostring(MerchantFrame and MerchantFrame.page),
        tostring(eleven and eleven:IsShown()), tostring(MerchantFrame and MerchantFrame.selectedTab)))
end

events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_SHOW" or event == "UNIT_PORTRAIT_UPDATE" then pcall(refreshHead) else pcall(setup) end
end)
end)
