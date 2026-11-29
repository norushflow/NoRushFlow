local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI, config = ...
-- Forever: vendor pages 1 and 2 side by side in Blizzard's own colours, inside one continuous frame.
-- With more than 10 items on the merchant tab the window's own art is faded out, one wider frame
-- (gold-brown border, title bar, dark ground) is drawn behind both pages and the page-2 buttons are
-- placed one window width to the right. Buttons 11-20 are filled by Blizzard, but not shown by it.
-- Switchable with merchantWide=false; nothing is changed in combat.
local settings = config and config.account and config.account.ui or {}
if settings.merchantWide == false then return end

local PER_PAGE = 10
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

local function createPanel()
    if panel then return panel end
    local ok, frame = pcall(CreateFrame, "Frame", nil, MerchantFrame)
    if not ok or not frame then return end
    frame:SetFrameLevel(math.max(0, MerchantFrame:GetFrameLevel() - 1))
    solid(frame, "BACKGROUND", C.ground):SetAllPoints(frame)
    border(frame, C.border, 2)
    local bar = solid(frame, "ARTWORK", C.title)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 66, -6)
    bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
    bar:SetHeight(30)
    frame.insets = {}
    for index = 1, 2 do
        local inset = CreateFrame("Frame", nil, frame)
        solid(inset, "BACKGROUND", C.inset):SetAllPoints(inset)
        border(inset, C.insetBorder, 1)
        frame.insets[index] = inset
    end
    panel = frame
    return frame
end

-- The window's own textures (portrait and its ring stay): faded while the wide frame is drawn.
local function collectArt()
    if state.art then return end
    state.art = {}
    -- Frame-based art (nine-slice border, backgrounds, insets) hides the panel as well.
    for _, key in ipairs({"NineSlice", "Bg", "Inset", "TopTileStreaks", "TitleBg", "TitleContainerBg", "Background"}) do
        local part = MerchantFrame[key] or _G["MerchantFrame" .. key]
        if type(part) == "table" and part.SetAlpha then
            state.art[#state.art + 1] = {region = part, alpha = part:GetAlpha()}
        end
    end
    for _, region in ipairs({MerchantFrame:GetRegions()}) do
        pcall(function()
            if region.IsObjectType and region:IsObjectType("Texture") then
                local name = region.GetName and region:GetName() or ""
                if not (type(name) == "string" and name:find("Portrait")) then
                    state.art[#state.art + 1] = {region = region, alpha = region:GetAlpha()}
                end
            end
        end)
    end
end

local function setArt(visible)
    for _, entry in ipairs(state.art or {}) do
        pcall(entry.region.SetAlpha, entry.region, visible and entry.alpha or 0)
    end
end

-- Close button and title follow the wide frame; their original anchors are saved and restored.
local function moveTo(object, key, point, relative, relativePoint, x, y)
    if not object or not object.GetPoint then return end
    if not state[key] and object:GetNumPoints() > 0 then
        state[key] = {}
        for index = 1, object:GetNumPoints() do state[key][index] = {object:GetPoint(index)} end
    end
    object:ClearAllPoints()
    object:SetPoint(point, relative, relativePoint, x, y)
end

local function restore(object, key)
    if not object or not state[key] then return end
    object:ClearAllPoints()
    for _, p in ipairs(state[key]) do object:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end

local function title()
    return _G.MerchantFrameTitleText or MerchantFrame.TitleText
        or (MerchantFrame.TitleContainer and MerchantFrame.TitleContainer.TitleText)
end

local function showWide(width, items)
    local frame = createPanel()
    if not frame then return end
    collectArt()
    setArt(false)
    frame:ClearAllPoints()
    -- Flush with the window's own border box (its art may extend beyond MerchantFrame's bounds).
    local anchor = MerchantFrame.NineSlice or MerchantFrame
    frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    frame:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", width, 0)
    frame:Show()
    local close = _G.MerchantFrameCloseButton or MerchantFrame.CloseButton
    moveTo(close, "closePoints", "TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    moveTo(title(), "titlePoints", "TOP", frame, "TOP", 0, -12)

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
    -- Inset boxes around both item grids.
    for page, inset in ipairs(frame.insets) do
        local from, to = item((page - 1) * 10 + 1), item((page - 1) * 10 + 10)
        inset:ClearAllPoints()
        inset:SetPoint("TOPLEFT", from, "TOPLEFT", -6, 6)
        inset:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", 6, -6)
        inset:SetFrameLevel(math.max(0, frame:GetFrameLevel() + 1))
        inset:Show()
    end
end

local function showNormal(buyback)
    if panel then panel:Hide() end
    setArt(true)
    restore(_G.MerchantFrameCloseButton or MerchantFrame.CloseButton, "closePoints")
    restore(title(), "titlePoints")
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
        showNormal(not tab1)
    end
end

local function setup()
    if state.ready or InCombatLockdown() then return end
    if type(MerchantFrame_Update) ~= "function" or not capture() or not createButtons() then return end
    -- Only now, with all 20 buttons present, is the page size changed.
    MERCHANT_ITEMS_PER_PAGE = 20
    PER_PAGE = 20
    state.ready = true
    hooksecurefunc("MerchantFrame_Update", layout)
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

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function() pcall(setup) end)
end)
