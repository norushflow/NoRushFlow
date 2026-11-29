local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI, config = ...
-- Forever: vendor page 2 next to page 1 (20 items instead of 10), in Blizzard's own look. The vendor
-- window keeps its size; a Blizzard-style panel docks to its right for the second block. Only used
-- with more than 10 items on the merchant tab, and switchable with merchantWide=false.
local settings = config and config.account and config.account.ui or {}
if settings.merchantWide == false then return end

local PER_PAGE, GAP = 20, 24
local state = {}
local panel

local function item(index) return _G["MerchantItem" .. index] end

local function capture()
    if state.captured then return true end
    if not MerchantFrame or not item(1) or not item(2) or not item(3) then return false end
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
    for index = 1, PER_PAGE do
        if not item(index) then
            local ok = pcall(CreateFrame, "Frame", "MerchantItem" .. index, MerchantFrame, "MerchantItemTemplate")
            if not ok or not item(index) then return false end
        end
    end
    return true
end

local function createPanel()
    if panel then return panel end
    local ok, frame = pcall(CreateFrame, "Frame", nil, MerchantFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if not ok or not frame then return end
    if frame.SetBackdrop then
        frame:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
            insets = {left = 4, right = 4, top = 4, bottom = 4}})
        frame:SetBackdropColor(.06, .05, .04, .96)
        frame:SetBackdropBorderColor(.8, .7, .5, 1)
    end
    frame:SetFrameLevel(math.max(0, MerchantFrame:GetFrameLevel() - 1))
    panel = frame
    return frame
end

local function layout()
    if not state.ready or InCombatLockdown() then return end
    local items = GetMerchantNumItems and GetMerchantNumItems() or 0
    local wide = (MerchantFrame.selectedTab == nil or MerchantFrame.selectedTab == 1)
        and type(items) == "number" and items > 10
    local frame = createPanel()
    if wide then
        local first, second = item(1), item(2)
        local blockWidth = (second:GetRight() and first:GetLeft()) and (second:GetRight() - first:GetLeft()) or 316
        if frame then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", -2, -8)
            frame:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMRIGHT", -2, 76)
            frame:SetWidth(blockWidth + GAP + 12)
            frame:Show()
        end
        for index = 11, PER_PAGE do
            local button = item(index)
            button:ClearAllPoints()
            -- Blizzard fills buttons 11-20 but does not show them in Forever: show what the page holds.
            if index <= items - ((MerchantFrame.page or 1) - 1) * PER_PAGE then button:Show() end
            local slot = index - 10
            if slot == 1 then
                button:SetPoint("TOPLEFT", second, "TOPRIGHT", GAP + 4, 0)
            elseif slot % 2 == 0 then
                local p = state.second
                button:SetPoint(p[1], item(index - 1), p[3], p[4], p[5])
            else
                local p = state.third
                button:SetPoint(p[1], item(index - 2), p[3], p[4], p[5])
            end
        end
    else
        if frame then frame:Hide() end
        for index, p in pairs(state.buyback) do
            local button = item(index)
            button:ClearAllPoints()
            button:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
        for index = (BUYBACK_ITEMS_PER_PAGE or 12) + 1, PER_PAGE do
            local button = item(index)
            if button then button:Hide() end
        end
    end
end

local function setup()
    if state.ready or InCombatLockdown() then return end
    if type(MerchantFrame_Update) ~= "function" or not capture() or not createButtons() then return end
    -- Only now, with all 20 buttons present, is the page size changed.
    MERCHANT_ITEMS_PER_PAGE = PER_PAGE
    state.ready = true
    hooksecurefunc("MerchantFrame_Update", layout)
    if MerchantFrame:IsShown() then pcall(MerchantFrame_Update) end
end

-- /nrfmerchant: state of the second block, for a vendor with more than 10 items.
SLASH_NRFMERCHANT1 = "/nrfmerchant"
SlashCmdList.NRFMERCHANT = function()
    local eleven = item(11)
    local name = GetMerchantItemInfo and GetMerchantItemInfo(11)
    local text = _G["MerchantItem11Name"]
    print(("NoRushFlow Händler: ready=%s items=%s perPage=%s page=%s item11 exists=%s shown=%s name=%s label=%s tab=%s"):format(
        tostring(state.ready), tostring(GetMerchantNumItems and GetMerchantNumItems()),
        tostring(MERCHANT_ITEMS_PER_PAGE), tostring(MerchantFrame and MerchantFrame.page),
        tostring(eleven ~= nil), tostring(eleven and eleven:IsShown()), tostring(name),
        tostring(text and text:GetText()), tostring(MerchantFrame and MerchantFrame.selectedTab)))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function() pcall(setup) end)
end)
