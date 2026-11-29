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
    for index = 1, PER_PAGE do
        if not item(index) then
            local ok = pcall(CreateFrame, "Frame", "MerchantItem" .. index, MerchantFrame, "MerchantItemTemplate")
            if not ok or not item(index) then return false end
        end
    end
    return true
end

-- The right page is a copy of the vendor window's own art, shifted by the window width, so both pages
-- look like one piece. Regions that are anchored to other regions and the portrait are left out.
local function cloneArt(target)
    local count = 0
    for _, region in ipairs({MerchantFrame:GetRegions()}) do
        pcall(function()
            if not region.IsObjectType or not region:IsObjectType("Texture") then return end
            local name = region.GetName and region:GetName() or ""
            if type(name) == "string" and name:find("Portrait") then return end
            local clone = target:CreateTexture(nil, (region:GetDrawLayer()))
            local atlas = region.GetAtlas and region:GetAtlas()
            if atlas and atlas ~= "" then
                clone:SetAtlas(atlas)
            else
                local file = region:GetTexture()
                if file == nil then clone:Hide() return end
                clone:SetTexture(file)
                clone:SetTexCoord(region:GetTexCoord())
            end
            for index = 1, region:GetNumPoints() do
                local point, relative, relativePoint, x, y = region:GetPoint(index)
                if relative ~= MerchantFrame and relative ~= nil then error("anchored to a region") end
                clone:SetPoint(point, target, relativePoint or point, x or 0, y or 0)
            end
            if region:GetNumPoints() == 0 then error("no anchor") end
            local width, height = region:GetWidth(), region:GetHeight()
            if region:GetNumPoints() < 2 and width and height then clone:SetSize(width, height) end
            count = count + 1
        end)
    end
    return count
end

local function createPanel()
    if panel then return panel end
    local ok, frame = pcall(CreateFrame, "Frame", nil, MerchantFrame)
    if not ok or not frame then return end
    frame:SetFrameLevel(math.max(0, MerchantFrame:GetFrameLevel() - 1))
    frame.cloned = cloneArt(frame)
    if frame.cloned == 0 then
        -- Fallback: a flat Blizzard-style panel.
        local okBackdrop, backdrop = pcall(CreateFrame, "Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        if okBackdrop and backdrop and backdrop.SetBackdrop then
            backdrop:SetAllPoints(frame)
            backdrop:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
                insets = {left = 4, right = 4, top = 4, bottom = 4}})
            backdrop:SetBackdropColor(.06, .05, .04, .96)
            backdrop:SetBackdropBorderColor(.8, .7, .5, 1)
        end
    end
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
        local width = MerchantFrame:GetWidth() or 336
        if frame then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 0, 0)
            frame:SetSize(width, MerchantFrame:GetHeight() or 444)
            frame:Show()
        end
        local count = items - ((MerchantFrame.page or 1) - 1) * PER_PAGE
        for index = 11, PER_PAGE do
            local button = item(index)
            button:ClearAllPoints()
            -- Blizzard fills buttons 11-20 but does not show them in Forever: show what the page holds,
            -- hide empty slots.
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
