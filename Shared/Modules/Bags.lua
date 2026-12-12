local _, NRF = ...
-- Retail and Forever register this window in their own Modules/Bags.lua. `client` holds what differs:
-- the look (window, title, search, tabs, headers), meter frame names, the shared bank's name and
-- frames of Blizzard that stay usable. Without a field the Retail behaviour applies.
function NRF.CreateBagWindow(UI, config, client)
client = client or {}
local Style = UI.Style
-- Own bag window, a replacement for Baganator and Syndicator (stage 2: backpack and carried bags).
-- Items sit in categories (NRFBagLayout), the contents are stored per character (NRFBagStore).
-- Taint safety: the item buttons are Blizzard's ContainerFrameItemButtonTemplate, so clicks, drags,
-- tooltips and cooldowns stay Blizzard's own secure code. Blizzard's bag functions are only
-- hooked (hooksecurefunc), never replaced. In combat the window only repaints; moving buttons waits
-- until combat ends. The module stays dormant while Baganator or Syndicator is loaded, unless
-- forced with /nrfbags on. Blizzard's bags remain the fallback whenever this window cannot open.
local Store, Layout = NRF.BagStore, NRF.BagLayout
if not (Store and Layout) then return end

config.account.bags = type(config.account.bags) == "table" and config.account.bags or {}
local db = config.account.bags
db.overrides = type(db.overrides) == "table" and db.overrides or {}

local de = GetLocale() == "deDE"

-- Errors in this module never reach Blizzard's code: they are caught, kept in bags.lastError and
-- shown once in chat, so a broken window can be reported instead of failing silently.
local lastShown
local function guard(fn)
    return function(...)
        local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. (debugstack and debugstack(2, 4, 0) or "") end, ...)
        if not ok then
            db.lastError = err
            -- Hand it on to the game's error handler, which BuddyReport listens to.
            local handler = geterrorhandler and geterrorhandler()
            if handler then pcall(handler, err) end
            if err ~= lastShown then
                lastShown = err
                UI.Message("Taschen: " .. err)
            end
        end
    end
end
local TEXT = {
    search = de and "Suchen" or "Search",
    free = de and "Frei" or "Free",
    unavailable = de and "NoRushFlow-Taschen: im Kampf nicht verfügbar, Blizzards Taschen bleiben offen."
        or "NoRushFlow bags: not available in combat, Blizzard's bags stay open.",
    on = de and "NoRushFlow-Taschen werden nach /reload verwendet." or "NoRushFlow bags will be used after /reload.",
    off = de and "NoRushFlow-Taschen sind nach /reload aus." or "NoRushFlow bags are off after /reload.",
    dormant = de and "NoRushFlow-Taschen ruhen, solange Baganator oder Syndicator geladen ist. Mit /nrfbags on erzwingen."
        or "NoRushFlow bags stay dormant while Baganator or Syndicator is loaded. Force them with /nrfbags on.",
}
local CATEGORY_NAMES = {
    new = de and "Neu" or "New",
    equipment = de and "Rüstung" or "Armor",
    weapons = de and "Waffen" or "Weapons",
    jewelry = de and "Schmuck & Ringe" or "Jewelry",
    openable = de and "Zum Öffnen" or "Openable",
    mounts = de and "Reittiere" or "Mounts",
    consumable = de and "Verbrauchsgüter" or "Consumables",
    crafting = de and "Rohstoffe" or "Materials",
    recipes = de and "Rezepte" or "Recipes",
    quest = de and "Quest" or "Quest",
    junk = de and "Ramsch" or "Junk",
    other = de and "Sonstiges" or "Other",
}

-- GetCoinTextureString moved into C_CurrencyInfo in 12.x; fall back to plain copper text.
local function coinText(money)
    local f = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
    if f then return f(money) end
    return tostring(money)
end

-- Aurora Kompakt look of the window (Aurora Gold colours, cut corners, octagon slots). Decided once when the
-- window is built; nil outside the preset, then everything below keeps the plain look.
local look
local function preset()
    if look ~= nil then return look or nil end
    local K, Shape = UI.Kompakt, NRF.KompaktShape
    if K and Shape and NRF.AuroraMenu then
        look = {Shape = Shape, P = NRF.AuroraMenu(Style).Palette}
    else
        look = false
    end
    return look or nil
end
local function qualityRing(L, quality)
    local color = ITEM_QUALITY_COLORS and quality and quality >= 2 and ITEM_QUALITY_COLORS[quality]
    if color then return {color.r, color.g, color.b, .95} end
    return L.P.rim
end
-- Octagon slot: icon, highlight and pushed texture clipped by the mask, dark octagon behind, thin ring in the
-- item colour. Only textures; the (secure) button, its clicks and its tooltip are untouched.
local shapeSlotNow
local function shapeSlot(b)
    local L = preset()
    if not L or b.nrfOct ~= nil then return end
    b.nrfOct = false -- claimed: a failing build is not retried and never doubled
    if _G.NRF_BAGS_FAIL_SKIN then return end
    pcall(shapeSlotNow, b, L)
end
function shapeSlotNow(b, L)
    local icon = b.icon or b.Icon
    if type(icon) ~= "table" then icon = nil end
    local parts = {icon}
    for _, getter in ipairs({"GetPushedTexture", "GetHighlightTexture"}) do
        local texture = b[getter] and b[getter](b)
        if texture then parts[#parts + 1] = texture end
    end
    local normal = b.GetNormalTexture and b:GetNormalTexture()
    if type(normal) == "table" and normal.SetAlpha then normal:SetAlpha(0) end
    if type(b.IconBorder) == "table" then b.IconBorder:SetAlpha(0) end
    b.nrfOct = L.Shape.Octagon(b, {icon = icon, parts = parts, backColor = L.P.inset, ringColor = L.P.rim})
end

local function plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function loaded(name)
    local check = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return check and check(name)
end

-- Dormant next to the other bag add-ons unless forced; off when switched off.
local function active()
    if db.enabled == false then return false end
    if db.enabled == true then return true end
    return not (loaded("Baganator") or loaded("Syndicator"))
end

SLASH_NRFBAGS1 = "/nrfbags"
SlashCmdList.NRFBAGS = function(input)
    local word = (input or ""):lower():match("^%s*(%S*)")
    if word == "on" then db.enabled = true; UI.Message(TEXT.on)
    elseif word == "off" then db.enabled = false; UI.Message(TEXT.off)
    elseif word == "skip" then
        -- Switches single parts off for the next /reload, to find which one blocks an action.
        local part = (input or ""):lower():match("^%s*%S+%s+(%S+)")
        db.skip = type(db.skip) == "table" and db.skip or {}
        if part == "none" or not part then db.skip = {}
        elseif part == "all" then db.skip = {tooltip = true, buttons = true, hooks = true}
        else db.skip[part] = not db.skip[part] end
        local list = {}
        for k, v in pairs(db.skip) do if v then list[#list + 1] = k end end
        UI.Message("skip: " .. (#list > 0 and table.concat(list, ",") or "-") .. " (nach /reload)")
    elseif word == "mog" then
        -- Prints what the game says about the item under the mouse (for the transmog mark).
        local _, link = GameTooltip:GetItem()
        if not link then UI.Message("mog: kein Item unter der Maus") return end
        local appearance, source = C_TransmogCollection.GetItemInfo(link)
        UI.Message("mog: appearance=" .. tostring(appearance) .. " source=" .. tostring(source))
        if source then
            local info = C_TransmogCollection.GetAppearanceInfoBySource(source)
            for k, v in pairs(info or {}) do UI.Message("  " .. k .. "=" .. tostring(v)) end
            if C_TransmogCollection.PlayerCanCollectSource then
                UI.Message("  PlayerCanCollectSource=" .. tostring(select(1, C_TransmogCollection.PlayerCanCollectSource(source))) .. "," .. tostring(select(2, C_TransmogCollection.PlayerCanCollectSource(source))))
            end
        end
    elseif word == "transmog" then
        db.transmog = db.transmog == false
        UI.Message("Transmog-Markierung " .. (db.transmog == false and "aus" or "an") .. " (Fenster neu öffnen)")
    elseif word == "debug" then
        db.debug = not db.debug
        if db.debug then db.debugLog = {} end
        UI.Message("debug " .. tostring(db.debug) .. " (Protokoll in der Datei nach /reload)")
    elseif word == "auto" then db.enabled = nil; UI.Message(TEXT.on)
    elseif NRF.ToggleBags and active() then NRF.ToggleBags()
    else UI.Message(TEXT.dormant) end
end

if not active() then return end

-- ---------------- Game adapter ----------------
local index = Enum and Enum.BagIndex or {}
local BAGS = {index.Backpack or 0, index.Bag_1 or 1, index.Bag_2 or 2, index.Bag_3 or 3,
    index.Bag_4 or 4, index.ReagentBag or 5}

local function slotInfo(bag, slot)
    local data = C_Container.GetContainerItemInfo(bag, slot)
    if not data or not plain(data.itemID) then return nil end
    return data
end

-- Views: the carried bags, the character bank and the warband bank (the last two only while a
-- banker is open; the game returns no slots otherwise). Bank tabs are bag ids of their own.
local bankOpen, view = false, "bags"
local function tabIds(prefix, bankType)
    local ids = {}
    local count = 0
    if C_Bank and C_Bank.FetchPurchasedBankTabData then
        local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabData, bankType)
        if ok and type(tabs) == "table" then count = #tabs end
    end
    for i = 1, count do
        local id = index[prefix .. i]
        if id then ids[#ids + 1] = id end
    end
    return ids
end
local function bagsFor(name)
    if name == "bank" then return tabIds("CharacterBankTab_", Enum and Enum.BankType and Enum.BankType.Character) end
    if name == "warband" then
        if C_Bank and C_Bank.FetchBankLockedReason and Enum.BankType
            and C_Bank.FetchBankLockedReason(Enum.BankType.Account) ~= nil then return {} end
        return tabIds("AccountBankTab_", Enum.BankType and Enum.BankType.Account)
    end
    return BAGS
end

-- Live scan of one view. Returns items (with bag and slot), size, first free slot.
local function scanBags(name)
    local items, size, free = {}, 0, nil
    for _, bag in ipairs(bagsFor(name or "bags")) do
        local count = plain(C_Container.GetContainerNumSlots(bag)) or 0
        size = size + count
        for slot = 1, count do
            local data = slotInfo(bag, slot)
            if data then
                local quest = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
                items[#items + 1] = {id = plain(data.itemID), count = plain(data.stackCount), quality = plain(data.quality),
                    link = plain(data.hyperlink), bag = bag, slot = slot, opens = plain(data.hasLoot) == true or nil,
                    isQuest = quest and plain(quest.isQuestItem) == true or nil}
            elseif not free then
                free = {bag = bag, slot = slot}
            end
        end
    end
    return items, size, free
end

local source = {
    Scan = function(location)
        if location ~= "bags" and not (bankOpen and (location == "bank" or location == "warband")) then return nil end
        local items, size = scanBags(location)
        if location ~= "bags" and size == 0 then return nil end
        return items, size
    end,
    IsShared = function(location) return location == "warband" end,
}
local store = Store.New(db, source)
NRF.BagStoreInstance = store

local function characterKey()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName()
    return Store.Key(UnitName("player"), realm)
end

local snapshotQueued = false
local snapshotCharacter, prepareBags, inventoryChanged
-- Scanning every slot is not cheap: bursts of bag events (looting, crafting) share one scan, and
-- nothing is scanned during combat.
local function snapshotSoon()
    if snapshotQueued then return end
    snapshotQueued = true
    C_Timer.After(1, function()
        snapshotQueued = false
        if InCombatLockdown() then return end
        snapshotCharacter()
    end)
end

function snapshotCharacter()
    local key = characterKey()
    if not key then return end
    store:SetCharacter(key, {name = UnitName("player"), realm = GetRealmName(), class = select(2, UnitClass("player")),
        faction = UnitFactionGroup("player"), money = GetMoney(), seen = time()})
    local items, size, free = scanBags("bags")
    if size > 0 then store:Snapshot(key, "bags", items, size) end
    -- Reuse the coalesced inventory scan instead of scanning again for a closed window.
    if inventoryChanged then
        inventoryChanged = false
        prepareBags(items, size, free)
    end
    if bankOpen then
        store:Scan(key, "bank")
        store:Scan(key, "warband")
    end
end

-- Item facts for the layout; names load asynchronously and trigger a repaint when they arrive.
local infoCache, requested = {}, {}
local function info(id)
    local cached = infoCache[id]
    if cached and cached.name then return cached end
    local _, _, _, equipLoc, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if not name and not requested[id] then
        requested[id] = true
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    end
    cached = {name = name, classID = classID, subClassID = subClassID, equipLoc = equipLoc}
    infoCache[id] = cached
    return cached
end

local function isNew(item)
    if not (C_NewItems and C_NewItems.IsNewItem and item.bag and item.slot) then return false end
    return C_NewItems.IsNewItem(item.bag, item.slot) == true
end

-- ---------------- Window ----------------
local TILE, GAP, COLUMNS = 37, 3, 12

local PAD, TOP, BOTTOM, HEADER_H = 12, 56, 28, 18
local MAX_COLUMNS = 30
-- The window starts 12 tiles wide. Big contents (bank, warband bank) get more columns instead of a
-- window taller than the screen; it grows to the left because its bottom right corner is the anchor.
local function pickColumns(sections)
    local limit = (UIParent and UIParent:GetHeight() or 900) * 0.8 - TOP - BOTTOM
    for columns = COLUMNS, MAX_COLUMNS do
        local _, headerRows, rows = Layout.Grid(sections, columns)
        local isHeader = {}
        for _, h in ipairs(headerRows) do isHeader[h.row] = true end
        local height = 0
        for row = 1, rows do height = height + (isHeader[row] and HEADER_H or (TILE + GAP)) end
        if height <= limit or columns == MAX_COLUMNS then return columns end
    end
    return COLUMNS
end
local calm
local win, content, search, moneyText, freeText, tabs
local bagFrames, buttons, headers = {}, {}, {}
local query, lastSignature, dirty, refreshQueued, laidOut = "", nil, false, false, false
local lastToggle, closingBlizzard, settlePending, holdFrames = 0, false, false, false
local interactionAt = 0
local pendingClose = false
local VIEW_NAMES = {guild = de and "Gildenbank" or "Guild Bank", chars = de and "Charaktere" or "Characters", bags = de and "Taschen" or "Bags", bank = "Bank", warband = client.warbandName or (de and "Kriegsmeute" or "Warband")}
local setView

local function updateTabs()
    if not tabs then return end
    -- The visible tabs follow each other from the left (hidden ones leave no gap).
    local x = PAD
    for _, name in ipairs({"bags", "bank", "warband", "guild", "chars"}) do
        local tab = tabs and tabs[name]
        if tab then
            local shown = name == "bags" or name == "chars" or (name == "guild" and guildOpen)
                or ((name == "bank" or name == "warband") and bankOpen)
            tab:SetShown(shown)
            if tab.SetEnabled then tab:SetEnabled(name ~= view) end
            if shown and tab.GetWidth and tab.SetPoint then
                local width = tab:GetWidth()
                if type(width) == "number" and width > 0 then
                    local _, _, _, _, y = tab:GetPoint()
                    tab:ClearAllPoints()
                    tab:SetPoint("TOPLEFT", win, "TOPLEFT", x, type(y) == "number" and y or -44)
                    x = x + width + 6
                end
            end
        end
    end
end

local function bagFrame(bag)
    local frame = bagFrames[bag]
    if not frame then
        frame = CreateFrame("Frame", nil, win)
        frame:SetID(bag)
        frame:SetAllPoints(win)
        bagFrames[bag] = frame
    end
    return frame
end

local function button(bag, slot)
    local key = bag * 1000 + slot
    local b = buttons[key]
    if not b then
        b = CreateFrame("ItemButton", nil, bagFrame(bag), "ContainerFrameItemButtonTemplate")
        b:SetID(slot)
        b:SetSize(TILE, TILE)
        b.nrfBag = true
        b:HookScript("OnShow", function(self) calm(self) end)
        shapeSlot(b)
        buttons[key] = b
    end
    return b
end

-- Transmog status of gear, as a diamond bottom left: bright magenta = the look is missing and can be
-- learned, small green = already collected, small grey = missing but no use for this character. Nothing is
-- shown for items without a look (rings, necks, trinkets) or while the answer is unknown.
local MOG_MARK = {
    missing = {outer = 15, inner = 11, color = {1, 0.2, 1}},
    collected = {outer = 10, inner = 7, color = {0.3, 0.85, 0.4}},
    foreign = {outer = 10, inner = 7, color = {0.6, 0.6, 0.6}},
}
local function transmogState(link)
    if not (link and db.transmog ~= false and C_TransmogCollection and C_TransmogCollection.GetItemInfo
        and C_TransmogCollection.GetAppearanceInfoBySource) then return nil end
    local ok, appearance, source = pcall(C_TransmogCollection.GetItemInfo, link)
    appearance, source = plain(appearance), plain(source)
    if not (ok and type(appearance) == "number" and appearance > 0 and type(source) == "number" and source > 0) then return nil end
    local okInfo, info = pcall(C_TransmogCollection.GetAppearanceInfoBySource, source)
    if not okInfo or type(info) ~= "table" then info = nil end
    local collected
    if info then collected = plain(info.appearanceIsCollected) end
    if collected == true then return "collected" end
    if C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance then
        local okHas, has = pcall(C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance, source)
        if okHas and plain(has) == true then return "collected" end
    end
    -- A look the account can learn counts as missing, whatever this class can wear: a rogue learns a mail
    -- look by using the item.
    if C_TransmogCollection.AccountCanCollectSource then
        local okCan, hasData, canCollect = pcall(C_TransmogCollection.AccountCanCollectSource, source)
        if okCan and plain(hasData) == true and plain(canCollect) == true then return "missing" end
    end
    if not info or collected ~= false then return nil end
    -- Fields of the appearance record that say the look is no use for this character
    -- (a bow for a class that cannot use bows).
    if plain(info.canDisplayOnPlayer) == false or plain(info.isAnySourceValidForPlayer) == false
        or plain(info.meetsTransmogPlayerCondition) == false then
        return "foreign"
    end
    if C_TransmogCollection.PlayerCanCollectSource then
        local okCan, hasData, canCollect = pcall(C_TransmogCollection.PlayerCanCollectSource, source)
        hasData, canCollect = plain(hasData), plain(canCollect)
        if okCan and hasData == true and canCollect ~= true then return "foreign" end
    end
    return "missing"
end

local mogLinks = setmetatable({}, {__mode = "k"}) -- shown gear, repainted when a look is learned
local function setTransmog(b, link)
    mogLinks[b] = link
    local mark = b.nrfMog
    if not mark then
        -- A diamond (gem) with a black edge: a shape no other tile mark uses.
        mark = CreateFrame("Frame", nil, b)
        mark:SetSize(22, 22)
        mark:SetPoint("CENTER", b, "BOTTOMLEFT", b.nrfOct and 10 or 9, b.nrfOct and 10 or 9)
        mark.edge = mark:CreateTexture(nil, "OVERLAY", nil, 1)
        mark.edge:SetPoint("CENTER")
        mark.edge:SetColorTexture(0, 0, 0, 1)
        mark.edge:SetRotation(math.pi / 4)
        mark.centre = mark:CreateTexture(nil, "OVERLAY", nil, 2)
        mark.centre:SetPoint("CENTER")
        mark.centre:SetRotation(math.pi / 4)
        b.nrfMog = mark
    end
    mark.state = transmogState(link)
    local look = MOG_MARK[mark.state]
    if look then
        mark.edge:SetSize(look.outer, look.outer)
        mark.centre:SetSize(look.inner, look.inner)
        mark.centre:SetColorTexture(look.color[1], look.color[2], look.color[3], 1)
    end
    mark:SetShown(look ~= nil)
end

local function refreshTransmog()
    for button, link in pairs(mogLinks) do setTransmog(button, link) end
end

-- Item level of gear (weapons and armor) in the quality colour, empty for everything else.
local function setItemLevel(b, link, quality)
    local text = b.nrfLevel
    if not text then
        text = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
        if b.nrfOct then text:SetPoint("TOP", b, "TOP", 0, -3) else text:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2) end
        -- Outline and shadow keep the number readable on bright icons.
        local face, size = text:GetFont()
        if face and size then text:SetFont(face, size, "OUTLINE") end
        text:SetShadowOffset(1, -1)
        text:SetShadowColor(0, 0, 0, 1)
        text:SetDrawLayer("OVERLAY", 7) -- above the ring of the octagon slot
        b.nrfLevel = text
    end
    local level, gear
    if link and type(link) == "string" then
        -- Only gear that can be worn: not bags, not cosmetic armor, not tokens or other armor-class items.
        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(link)
        local wearable = C_Item.IsEquippableItem and C_Item.IsEquippableItem(link)
        gear = plain(wearable) == true and classID ~= Layout.CLASS.container
        -- Cosmetic armor has a look but no meaningful level.
        if gear and not (classID == Layout.CLASS.armor and subClassID == 5) then
            level = C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
            level = plain(level)
        end
    end
    if type(level) == "number" and level > 1 then
        local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
        if color then text:SetTextColor(color.r, color.g, color.b) else text:SetTextColor(1, 1, 1) end
        text:SetText(level)
    else
        text:SetText("")
    end
    setTransmog(b, gear and link or nil)
end

-- Blizzard's item button highlights new items with a blue glow; the layout has its own "New"
-- category, so the glow is switched off.
function calm(b)
    for _, key in ipairs({"NewItemTexture", "BattlepayItemTexture"}) do
        local texture = b[key]
        if texture and texture.Hide then texture:Hide() end
    end
    for _, key in ipairs({"flashAnim", "newitemglowAnim"}) do
        local anim = b[key]
        if anim and anim.Stop then anim:Stop() end
    end
end

local function paint(b, bag, slot)
    local data = C_Container.GetContainerItemInfo(bag, slot)
    local icon, count, quality, link, locked
    if data then
        icon, count, quality = plain(data.iconFileID), plain(data.stackCount), plain(data.quality)
        link, locked = plain(data.hyperlink), plain(data.isLocked)
    end
    SetItemButtonTexture(b, icon)
    SetItemButtonCount(b, count or 0)
    SetItemButtonQuality(b, quality, link)
    if b.nrfOct then
        if type(b.IconBorder) == "table" then b.IconBorder:SetAlpha(0) end
        b.nrfOct.SetRing(qualityRing(preset(), icon and quality))
    end
    SetItemButtonDesaturated(b, locked and true or false)
    setItemLevel(b, link, quality)
    calm(b)
end

local function header(i)
    local h = headers[i]
    if not h then
        local L = preset()
        h = UI.Text(content, "small", "TOPLEFT", content, 0, 0, L and L.P.mint or Style.Color.gold)
        headers[i] = h
        if client.header then pcall(client.header, h, content) end
        if L then
            -- Hairline under the category name, as wide as the tile grid (set with the layout).
            pcall(function()
                if _G.NRF_BAGS_FAIL_SKIN then error("skin failure (test)", 0) end
                local line = L.Shape.Line(content, L.P.rimSoft, 1, "ARTWORK", 0)
                line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", -2, -2)
                h.nrfLine = line
            end)
        end
    end
    return h
end

local function updateFooter()
    local free, size = 0, 0
    for _, bag in ipairs(bagsFor(view)) do
        local n = plain(C_Container.GetContainerNumSlots(bag)) or 0
        size = size + n
        free = free + (plain(C_Container.GetContainerNumFreeSlots(bag)) or 0)
    end
    if freeText then freeText:SetText(TEXT.free .. " " .. Layout.FreeText(free, size)) end
    if moneyText then moneyText:SetText(coinText(GetMoney())) end
end

-- Stored contents of another character: plain buttons (no secure item code), merged per item.
local offline = {}
local function offlineButton(i)
    local b = offline[i]
    if not b then
        b = CreateFrame("Button", nil, content)
        b:SetSize(TILE, TILE)
        b.nrfBag = true
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints(b)
        shapeSlot(b)
        b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b:SetScript("OnEnter", function(self)
            if not self.itemID or self.itemID == 0 then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(function()
                if self.gtab then GameTooltip:SetGuildBankItem(self.gtab, self.gslot)
                elseif self.link then GameTooltip:SetHyperlink(self.link)
                else GameTooltip:SetItemByID(self.itemID) end
            end)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- Guild bank tiles act on the real slot; Blizzard's functions do the picking up and storing.
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:RegisterForDrag("LeftButton")
        local function pick(self, mouse)
            if not self.gtab then return end
            if mouse == "RightButton" and self.itemID ~= 0 then AutoStoreGuildBankItem(self.gtab, self.gslot)
            else PickupGuildBankItem(self.gtab, self.gslot) end
        end
        b:SetScript("OnClick", pick)
        b:SetScript("OnDragStart", function(self) pick(self, "LeftButton") end)
        b:SetScript("OnReceiveDrag", function(self) pick(self, "LeftButton") end)
        offline[i] = b
    end
    return b
end

local function hideTiles()
    for _, b in pairs(buttons) do b:Hide() end
    for _, b in pairs(offline) do b:Hide() end
    for _, h in pairs(headers) do
        h:Hide()
        if h.nrfLine then h.nrfLine:Hide() end
    end
end

local guildOpen = false

-- Draws plain buttons for a list of entries. opts: merge, free (an empty slot tile), left, right.
local function drawPlain(entries, opts)
    hideTiles()
    local sections = Layout.Build(entries, {info = info, overrides = db.overrides, query = query, merge = opts.merge})
    if opts.free and query == "" then
        sections[#sections + 1] = {category = "free", items = {{id = 0, gtab = opts.free.gtab, gslot = opts.free.gslot}}}
    end
    local columns = pickColumns(sections)
    local tiles, headerRows, rows = Layout.Grid(sections, columns)
    local isHeader = {}
    for _, h in ipairs(headerRows) do isHeader[h.row] = true end
    local y, rowY = 0, {}
    for row = 1, rows do
        rowY[row] = y
        y = y + (isHeader[row] and HEADER_H or (TILE + GAP))
    end
    for i, h in ipairs(headerRows) do
        local section = sections[h.section]
        local text = header(i)
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -rowY[h.row] - 2)
        text:SetText(CATEGORY_NAMES[section.category] and (CATEGORY_NAMES[section.category] .. " " .. #section.items) or TEXT.free)
        text:Show()
        if text.nrfLine then
            text.nrfLine:SetWidth(columns * (TILE + GAP) - GAP)
            text.nrfLine:Show()
        end
    end
    for i, tile in ipairs(tiles) do
        local item = sections[tile.section].items[tile.index]
        local b = offlineButton(i)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", content, "TOPLEFT", (tile.col - 1) * (TILE + GAP), -rowY[tile.row])
        b.itemID, b.link, b.gtab, b.gslot = item.id, item.link, item.gtab, item.gslot
        if item.id == 0 then
            b.icon:SetTexture(nil)
            b.count:SetText("")
            setItemLevel(b, nil)
        else
            b.icon:SetTexture(C_Item.GetItemIconByID and C_Item.GetItemIconByID(item.id) or 134400)
            b.count:SetText(item.count > 1 and item.count or "")
            setItemLevel(b, item.link, item.quality)
        end
        b:Show()
    end
    win:SetSize(columns * (TILE + GAP) - GAP + PAD * 2, TOP + math.max(y, TILE) + BOTTOM)
    laidOut = true
    if freeText then freeText:SetText(opts.left or "") end
    if moneyText then moneyText:SetText(opts.right or "") end
end

local function relayoutOffline(key)
    local rec = store.db.chars[key]
    drawPlain(store:CharacterItems(key), {merge = true, left = rec and rec.name or key,
        right = rec and rec.money and coinText(rec.money) or ""})
end

-- Guild bank: every viewable tab; the contents arrive through GUILDBANKBAGSLOTS_CHANGED.
local GUILD_SLOTS = 98
local function guildItems()
    local items, free, size = {}, nil, 0
    local count = GetNumGuildBankTabs and GetNumGuildBankTabs() or 0
    for tab = 1, count do
        local _, _, viewable = GetGuildBankTabInfo(tab)
        if viewable then
            for slot = 1, GUILD_SLOTS do
                size = size + 1
                local texture, amount, _, _, quality = GetGuildBankItemInfo(tab, slot)
                if texture then
                    local link = GetGuildBankItemLink(tab, slot)
                    local id = link and plain(C_Item.GetItemInfoInstant(link))
                    if id then
                        items[#items + 1] = {id = id, count = plain(amount) or 1, quality = plain(quality), link = link,
                            gtab = tab, gslot = slot, bag = tab, slot = slot}
                    end
                elseif not free then
                    free = {gtab = tab, gslot = slot}
                end
            end
        end
    end
    return items, free, size
end
local function guildName() return GetGuildInfo and GetGuildInfo("player") end
local function relayoutGuild()
    local items, free, size = guildItems()
    local name = guildName()
    if name and #items > 0 then store:SnapshotShared("guild:" .. name, items, size) end
    drawPlain(items, {merge = false, free = free, left = (name or VIEW_NAMES.guild) .. "  " .. Layout.FreeText(size - #items, size),
        right = GetGuildBankMoney and coinText(GetGuildBankMoney()) or ""})
end

local function relayout(items, free)
    local sections = Layout.Build(items, {info = info, overrides = db.overrides, isNew = isNew,
        query = query, merge = false})
    -- One empty slot stays reachable so items can be dropped into the bags.
    if free and query == "" then
        sections[#sections + 1] = {category = "free", items = {{id = 0, bag = free.bag, slot = free.slot}}}
    end
    local columns = pickColumns(sections)
    local tiles, headerRows, rows = Layout.Grid(sections, columns)
    local isHeader = {}
    for _, h in ipairs(headerRows) do isHeader[h.row] = true end
    local y, rowY = 0, {}
    for row = 1, rows do
        rowY[row] = y
        y = y + (isHeader[row] and HEADER_H or (TILE + GAP))
    end
    hideTiles()
    for i, h in ipairs(headerRows) do
        local section = sections[h.section]
        local text = header(i)
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -rowY[h.row] - 2)
        text:SetText(CATEGORY_NAMES[section.category] and (CATEGORY_NAMES[section.category] .. " " .. #section.items)
            or TEXT.free)
        text:Show()
        if text.nrfLine then
            text.nrfLine:SetWidth(columns * (TILE + GAP) - GAP)
            text.nrfLine:Show()
        end
    end
    for _, tile in ipairs(tiles) do
        local item = sections[tile.section].items[tile.index]
        local b = button(item.bag, item.slot)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", content, "TOPLEFT", (tile.col - 1) * (TILE + GAP), -rowY[tile.row])
        b:Show()
        paint(b, item.bag, item.slot)
    end
    local width = columns * (TILE + GAP) - GAP + PAD * 2
    win:SetSize(width, TOP + math.max(y, TILE) + BOTTOM)
    laidOut = true
    -- scanBags returns a fresh, slot-ordered list. Stack counts are repainted on show.
    lastSignature = view == "bags" and query == "" and {items = items, free = free} or nil
end

local function repaint()
    if view:sub(1, 5) == "char:" or view == "guild" then return end
    for key, b in pairs(buttons) do
        if b:IsShown() then paint(b, math.floor(key / 1000), key % 1000) end
    end
end

local refresh
local function refreshNow()
    refreshQueued = false
    if not (win and win:IsShown()) then
        if dirty then prepareBags() end
        return
    end
    -- A refresh queued before combat may run after lockdown has begun.
    if InCombatLockdown() then
        dirty = true
        if laidOut then
            if view == "bags" then updateFooter() end
            repaint()
        end
        return
    end
    updateTabs()
    if view:sub(1, 5) == "char:" then
        relayoutOffline(view:sub(6))
        return
    end
    if view == "guild" then
        relayoutGuild()
        return
    end
    updateFooter()
    local items, _, free = scanBags(view)
    dirty = false
    relayout(items, free)
end

local requestRefresh
function setView(name)
    if (name == "bank" or name == "warband") and not bankOpen then name = "bags" end
    if name == "guild" and not guildOpen then name = "bags" end
    view = name
    lastSignature = nil
    laidOut = false
    if not InCombatLockdown() then updateTabs() end
    if name == "bags" then dirty = true end
    if dirty or (win and win:IsShown()) then requestRefresh() end
end

function requestRefresh()
    if refreshQueued then return end
    refreshQueued = true
    refresh = refresh or guard(refreshNow)
    C_Timer.After(0.05, refresh)
end

-- Blizzard's own bag frames stay out of sight while this window is shown (alpha and mouse, as the
-- bag bar does; never Hide, the frames belong to Blizzard's layout code).
local quietFrames, quiet = {}, false
local function silence(frame)
    if client.keepFrame and client.keepFrame(frame) then return end
    UI.Foreign(frame, function(native)
        native:SetAlpha(quiet and 0 or 1)
        if not InCombatLockdown() and native.EnableMouse then native:EnableMouse(not quiet) end
    end)
end
local function silenceAll()
    -- Nothing touches Blizzard's bag frames in combat unless the window itself is up.
    if InCombatLockdown() and not (win and win:IsShown()) then return end
    -- Bank frames can be unloaded. A hole must not skip the individual bags.
    local function apply(frame)
        if not frame then return end
        -- Hooking a protected frame is blocked in combat, so that part waits for the next calm moment.
        if not quietFrames[frame] and not InCombatLockdown() then
            quietFrames[frame] = true
            frame:HookScript("OnShow", function(self) if quiet then silence(self) end end)
        end
        silence(frame)
    end
    apply(_G.ContainerFrameCombinedBags)
    apply(_G.BankFrame)
    apply(_G.GuildBankFrame)
    for i = 1, 13 do apply(_G["ContainerFrame" .. i]) end
end

-- Item tooltips of this window sit above the window instead of beside the item.
local function placeTooltip(tooltip)
    if not (win and win:IsShown()) then return end
    local ok, owner = pcall(tooltip.GetOwner, tooltip)
    if not ok or not owner or not plain(owner) or not owner.nrfBag then return end
    tooltip:ClearAllPoints()
    tooltip:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", 0, 6)
end
local skip = db.skip or {}
for _, method in ipairs(skip.tooltip and {} or {"SetBagItem", "SetItemByGUID", "SetHyperlink", "SetItemByID", "SetGuildBankItem",
    "SetInventoryItem"}) do
    if GameTooltip and GameTooltip[method] then
        hooksecurefunc(GameTooltip, method, function(tooltip) pcall(placeTooltip, tooltip) end)
    end
end

local function meterFrame()
    for _, name in ipairs(client.meters or {"AzerothBuddyMeter2", "AzerothBuddyMeter1"}) do
        if _G[name] then return _G[name] end
    end
end

-- Tooltips that use Blizzard's default place (bottom right) go above the bag window while it is open,
-- or above the damage meter while that is showing; with neither up, they stay where Blizzard puts them.
if hooksecurefunc and _G.GameTooltip_SetDefaultAnchor and not skip.tooltip then
    hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip)
        pcall(function()
            if tooltip ~= GameTooltip then return end
            local target
            if win and win:IsShown() then
                target = win
            else
                local meter = meterFrame()
                if meter and meter:IsShown() then target = meter end
            end
            if not target then return end
            tooltip:ClearAllPoints()
            tooltip:SetPoint("BOTTOMRIGHT", target, "TOPRIGHT", 0, 6)
        end)
    end)
end

-- Where the NoRushFlow damage meter exists, the window always sits above its place (shown or not), so the
-- two never cover each other and the window does not jump when combat starts. Otherwise it stays on the place the player chose, or
-- bottom right. Never in combat: the item buttons hang below the window, and moving a frame that
-- carries them would be blocked.
local function anchorWindow()
    if not win or InCombatLockdown() then return end
    local meter = meterFrame()
    -- Aurora Kompakt: right side of the damage meter, or where it would be (placed in Kompakt/Skin.lua).
    local frame, point, x, y
    if NRF.KompaktBagAnchor then frame, point, x, y = NRF.KompaktBagAnchor() end
    win:ClearAllPoints()
    if frame then
        win:SetPoint("BOTTOMRIGHT", frame, point, x, y)
    elseif meter then
        win:SetPoint("BOTTOMRIGHT", meter, "TOPRIGHT", 0, 8)
    elseif db.rx and db.ry then
        win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", db.rx, db.ry)
    else
        win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
    end
end

-- Meter windows opening or closing outside combat: the window follows (Aurora Kompakt).
NRF.RefreshBagAnchor = function()
    if win and win:IsShown() then anchorWindow() end
end

local function tr(german, english) return de and german or NRF.Inline(german, english) end
local function showGoldTooltip(owner)
    local L = preset()
    local accent = L and L.P.mint or {1, .82, 0, 1}
    local summary = Store.GoldSummary(store:Characters(), characterKey(), time(), GetMoney())
    GameTooltip:SetOwner(owner, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine(tr("Gold im Account", "Account gold"), accent[1], accent[2], accent[3])
    for _, entry in ipairs(summary.entries) do
        local color = entry.class and C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(entry.class)
        local r, g, b = 1, 1, 1
        if entry.current then r, g, b = accent[1], accent[2], accent[3]
        elseif color then r, g, b = color.r, color.g, color.b end
        local name = tostring(entry.name or "?")
        if entry.stale then
            name = name .. " |cff8c8c8c(" .. string.format(tr("Stand vor %d Tagen", "as of %d days ago"), entry.age) .. ")|r"
        end
        GameTooltip:AddDoubleLine(name, coinText(entry.money), r, g, b, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(tr("Gesamt", "Total"), coinText(summary.total), accent[1], accent[2], accent[3], 1, 1, 1)
    -- Gold in the warband bank, where the game offers it.
    if C_Bank and C_Bank.FetchDepositedMoney and Enum and Enum.BankType then
        local ok, deposited = pcall(C_Bank.FetchDepositedMoney, Enum.BankType.Account)
        deposited = ok and plain(deposited) or nil
        if type(deposited) == "number" and deposited > 0 then
            GameTooltip:AddDoubleLine(client.warbandName or tr("Kriegsmeute-Bank", "Warband bank"), coinText(deposited), .8, .8, .8, 1, 1, 1)
        end
    end
    GameTooltip:Show()
end

-- Decoration never decides whether the window works: every skin part runs under pcall (the first errors are
-- kept in NRF.bagSkinErrors for the error report), the functional parts (search, tabs, free slots, gold,
-- content) are created first and always. `NRF_BAGS_FAIL_SKIN` makes every skin part fail (test hook).
local skinErrors = {}
NRF.bagSkinErrors = skinErrors
local function skin(label, fn, ...)
    local ok, err = pcall(function(...)
        if _G.NRF_BAGS_FAIL_SKIN then error("skin failure (test): " .. label, 0) end
        return fn(...)
    end, ...)
    if not ok and #skinErrors < 20 then skinErrors[#skinErrors + 1] = label .. ": " .. tostring(err) end
    return ok
end

local function create()
    if win then return win end
    win = CreateFrame("Frame", "NRFBagWindow", UIParent)
    win:Hide()
    local L = preset()
    -- Preset: header 36, an 8 px gap, the tab row (22), an 8 px gap, then the content.
    if L then TOP = 74 end
    if client.top then TOP = client.top end
    local flat = not L
    if client.window then flat = not skin("window", client.window, win) end
    if L then
        -- Aurora Gold window: flat charcoal plate with two cut corners, header band, gold line, hairlines.
        local P, Shape = L.P, L.Shape
        local drawn = skin("window plate", function()
            Shape.Plate(win, {cut = 14, corners = "tl,br", fill = P.petrol, border = P.rim, direct = true, sub = -8, borderSub = -6})
        end)
        if drawn then
            skin("header plate", function()
                Shape.Plate(win, {cut = 14, corners = "tl", fill = P.surface, height = 36, direct = true, sub = -7})
            end)
            skin("window lines", function()
                local accent = Shape.Line(win, P.mint, 2, "BACKGROUND", -5)
                accent:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -1)
                accent:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -1)
                local top = Shape.Line(win, P.rimSoft, 1, "BACKGROUND", -5)
                top:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -36)
                top:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -36)
                local foot = Shape.Line(win, P.rimSoft, 1, "BACKGROUND", -5)
                foot:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, 26)
                foot:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, 26)
            end)
        else
            flat = true -- no plate: the plain panel keeps the window readable
        end
    end
    if flat then pcall(Style.Panel, win) end
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- The bottom right corner is the anchor, so the window grows to the left and upwards.
        db.rx, db.ry = self:GetRight(), self:GetBottom()
    end)
    if db.rx and db.ry then
        win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", db.rx, db.ry)
    else
        win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
    end
    win:SetSize(COLUMNS * (TILE + GAP) + PAD * 2, 200)
    tinsert(UISpecialFrames, "NRFBagWindow")

    local title = UI.Text(win, "heading", "TOPLEFT", win, PAD + (L and 6 or 0), -12, L and L.P.mint or Style.Color.gold)
    title:SetText(BACKPACK_TOOLTIP or "Bags")
    if client.title then skin("title", client.title, title, win) end
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButtonNoScripts")
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() win:Hide() end)
    if L then
        close:SetSize(24, 24)
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -6)
        if not skin("close button", function()
            L.Shape.Button(close, {cut = 5, corners = "tl,br", colors = {fill = L.P.sunken, hover = L.P.raised, down = L.P.inset,
                border = L.P.rimSoft, hoverBorder = L.P.mint}})
            local glyph = L.Shape.Glyph(close, "close", L.P.ink, 1.6)
            if glyph then
                close:HookScript("OnEnter", function() glyph:SetColor(L.P.mint) end)
                close:HookScript("OnLeave", function() glyph:SetColor(L.P.ink) end)
            end
        end) then pcall(Style.Close, close) end
    else
        Style.Close(close)
    end

    local ok
    ok, search = pcall(CreateFrame, "EditBox", nil, win, "SearchBoxTemplate")
    if not ok then search = CreateFrame("EditBox", nil, win, "InputBoxTemplate") end
    search:SetSize(150, 20)
    search:SetPoint("TOPRIGHT", win, "TOPRIGHT", -(L and 40 or 34), L and -8 or -10)
    search:SetAutoFocus(false)
    if client.search then skin("search", client.search, search, win) end
    if L then
        skin("search plate", function()
            L.Shape.Plate(search, {cut = 5, corners = "tl,br", fill = L.P.inset, border = L.P.rimSoft, outset = {0, 0, 0, 0}})
            for _, key in ipairs({"Left", "Middle", "Right"}) do
                local part = search[key]
                if type(part) == "table" and part.SetAlpha then part:SetAlpha(0) end
            end
        end)
    end
    search:SetScript("OnTextChanged", function(self, user)
        if self.GetText then query = self:GetText() or "" end
        if SearchBoxTemplate_OnTextChanged then SearchBoxTemplate_OnTextChanged(self) end
        requestRefresh()
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)

    tabs = {}
    local x = PAD
    for _, name in ipairs({"bags", "bank", "warband", "guild", "chars"}) do
        local tab = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        tab:SetSize((name == "warband" or name == "chars" or name == "guild") and 92 or 70, L and 22 or 20)
        tab:SetPoint("TOPLEFT", win, "TOPLEFT", x, client.tabY or (L and -44 or -32))
        tab:SetText(VIEW_NAMES[name])
        if L then
            if not skin("tab " .. name, function()
                local P = L.P
                local fonts = {}
                for state, color in pairs({normal = P.ink, highlight = P.mint, disabled = P.mint}) do
                    local font = CreateFont("NoRushFlowBagTab" .. state)
                    Style.Font(font, "button", "", color)
                    font:SetShadowColor(0, 0, 0, .9)
                    font:SetShadowOffset(1, -1)
                    fonts[state] = font
                end
                L.Shape.Button(tab, {cut = 6, corners = "tl,br", fonts = fonts, disabledIsSelected = true,
                    colors = {fill = P.surface, hover = P.raised, down = P.sunken, selectedFill = P.raised,
                        border = P.rimSoft, hoverBorder = P.rim, selectedBorder = P.mint}})
            end) then pcall(Style.Button, tab) end
        else
            Style.Button(tab)
            if client.tab then skin("tab " .. name, client.tab, tab) end
        end
        tab:SetScript("OnClick", function()
            if name ~= "chars" then return setView(name) end
            -- A menu lists the other stored characters; without Blizzard's menu the button cycles through them.
            local list, current = {}, characterKey()
            for _, c in ipairs(store:Characters()) do
                if c.key ~= current then list[#list + 1] = c end
            end
            if #list == 0 then return end
            if _G.MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(tab, function(_, root)
                    for _, c in ipairs(list) do
                        local label = c.name or c.key
                        local color = c.class and C_ClassColor and C_ClassColor.GetClassColor(c.class)
                        if color and color.WrapTextInColorCode then label = color:WrapTextInColorCode(label) end
                        if c.realm and c.realm ~= "" then label = label .. " |cff999999" .. c.realm .. "|r" end
                        root:CreateRadio(label, function() return view == "char:" .. c.key end,
                            function() setView("char:" .. c.key) end)
                    end
                end)
                return
            end
            local nextKey = list[1].key
            for i, c in ipairs(list) do
                if view == "char:" .. c.key then nextKey = list[i % #list].key end
            end
            setView("char:" .. nextKey)
        end)
        x = x + ((name == "warband" or name == "chars" or name == "guild") and 96 or 74)
        tabs[name] = tab
    end
    content = CreateFrame("Frame", nil, win)
    content:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -TOP)
    content:SetSize(COLUMNS * (TILE + GAP), 10)

    moneyText = UI.Text(win, "small", "BOTTOMRIGHT", win, -PAD, 8, L and L.P.mint or Style.Color.text)
    freeText = UI.Text(win, "small", "BOTTOMLEFT", win, PAD, 8, L and L.P.muted or Style.Color.muted)
    -- Hover over the gold: gold of every known character and the sum (the stored amounts of NRFBagStore,
    -- the current character live). Display only; works in combat too.
    local goldHit = CreateFrame("Frame", nil, win)
    goldHit:SetPoint("TOPLEFT", moneyText, "TOPLEFT", -8, 6)
    goldHit:SetPoint("BOTTOMRIGHT", moneyText, "BOTTOMRIGHT", 8, -6)
    goldHit:EnableMouse(true)
    goldHit:SetScript("OnEnter", function(self) pcall(showGoldTooltip, self) end)
    goldHit:SetScript("OnLeave", function() GameTooltip:Hide() end)

    win:SetScript("OnShow", function()
        anchorWindow()
        quiet = true
        silenceAll()
        requestRefresh()
    end)
    win:SetScript("OnHide", function()
        quiet = false
        -- Closing the window ends the banker conversation, otherwise Blizzard's bank frame (kept
        -- invisible while this window was up) would show up underneath.
        if bankOpen then
            if InCombatLockdown() then pendingClose = true
            elseif _G.CloseBankFrame then pcall(_G.CloseBankFrame)
            elseif C_PlayerInteractionManager and Enum and Enum.PlayerInteractionType then
                pcall(C_PlayerInteractionManager.ClearInteraction, Enum.PlayerInteractionType.Banker)
            end
        end
        if guildOpen and _G.CloseGuildBankFrame and not InCombatLockdown() then pcall(_G.CloseGuildBankFrame) end
        if not holdFrames and not pendingClose then silenceAll() end
        if C_NewItems and C_NewItems.ClearAll then C_NewItems.ClearAll() end
        -- Blizzard's bags were "opened" together with this window: close them too, so the next B
        -- press opens instead of closing.
        if InCombatLockdown() then
            pendingClose = true
        elseif not closingBlizzard and _G.CloseAllBags and _G.IsAnyBagOpen and _G.IsAnyBagOpen() then
            closingBlizzard = true
            pcall(_G.CloseAllBags)
            closingBlizzard = false
        end
        if query ~= "" and view == "bags" then
            dirty = true
            requestRefresh()
        end
        if search then search:SetText("") end
        query = ""
    end)
    return win
end

-- Build the first bag layout behind a hidden parent, before the first B press.
-- Never simulate opening a bag: no OnShow, OnHide, native bag or new-item effects.
local function sameSlots(items, free)
    if not lastSignature or #items ~= #lastSignature.items then return false end
    local old = lastSignature.free
    if (free and free.bag) ~= (old and old.bag) or (free and free.slot) ~= (old and old.slot) then return false end
    for i, item in ipairs(items) do
        local prev = lastSignature.items[i]
        if item.bag ~= prev.bag or item.slot ~= prev.slot or item.id ~= prev.id
            or item.quality ~= prev.quality or item.isQuest ~= prev.isQuest or item.opens ~= prev.opens then return false end
    end
    return true
end
function prepareBags(items, size, free)
    if InCombatLockdown() or view ~= "bags" or (win and win:IsShown()) or not active() then return end
    if not items then items, size, free = scanBags("bags") end
    if size == 0 then return end -- inventory not ready yet, retry on BAG_UPDATE_DELAYED
    if laidOut and not dirty and sameSlots(items, free) then return end
    create()
    anchorWindow()
    updateTabs()
    updateFooter()
    relayout(items, free)
    dirty = false
end

local function open()
    if InCombatLockdown() and not laidOut then
        -- The buttons do not exist yet and cannot be placed in combat: Blizzard's bags stay.
        if GetTime() - (db.noticeAt or 0) > 5 then
            db.noticeAt = GetTime()
            UI.Message(TEXT.unavailable)
        end
        return
    end
    guard(function() create():Show() end)()
end
local function close() if win then win:Hide() end end
local function toggle()
    if win and win:IsShown() then close() else open() end
end
NRF.ToggleBags = toggle

-- Blizzard's bag functions are only observed. B calls ToggleAllBags or ToggleBackpack, which call
-- OpenAllBags or CloseAllBags themselves: those nested calls are ignored (found by the call stack),
-- the outer toggle decides. Blizzard's own bags are closed again right after, so their open state
-- never decides what the next key press does.
local function nested()
    local stack = debugstack and debugstack(3, 10, 0)
    if type(stack) ~= "string" then return false end
    return stack:find("ToggleAllBags", 1, true) or stack:find("ToggleBackpack", 1, true)
        or stack:find("ToggleBag", 1, true)
end
-- ToggleAllBags walks through every bag itself and our hook already fires after the first one, so
-- Blizzard's bags are closed one frame later, when the whole call is over.
local function settleBlizzard(force)
    if settlePending then return end
    settlePending = true
    C_Timer.After(0, function()
        settlePending, holdFrames = false, false
        if closingBlizzard then return end
        if InCombatLockdown() then
            -- Closing Blizzard's protected bag frames in combat would be blocked; they stay invisible
            -- and are closed when the fight ends (only if this window had taken them over).
            if force or (win and win:IsShown()) then pendingClose = true end
        elseif (force or (win and win:IsShown())) and _G.CloseAllBags and _G.IsAnyBagOpen and _G.IsAnyBagOpen() then
            closingBlizzard = true
            pcall(_G.CloseAllBags)
            closingBlizzard = false
        end
        if not (win and win:IsShown()) and not InCombatLockdown() then silenceAll() end
    end)
end
local function once(action, direct, name)
    return function()
        if db.debug then
            db.debugLog = type(db.debugLog) == "table" and db.debugLog or {}
            local log = db.debugLog
            log[#log + 1] = string.format("%s t=%.2f fenster=%s blizzard=%s nested=%s eigenerAufruf=%s", name or "?", GetTime(),
                tostring(win and win:IsShown() or false), tostring(_G.IsAnyBagOpen and _G.IsAnyBagOpen()),
                tostring(direct and nested() and true or false), tostring(closingBlizzard))
            if #log > 300 then table.remove(log, 1) end
        end
        if closingBlizzard then return end
        -- Blizzard calls its toggle and close functions while the bank opens; they must not shut the
        -- window that just opened for the banker.
        if action ~= open and GetTime() - interactionAt < 0.8 then return end
        if direct and nested() then return end
        local now = GetTime()
        if now == lastToggle then return end
        lastToggle = now
        local wasShown = win and win:IsShown()
        holdFrames = true
        action()
        -- Blizzard opened its own bags for this key press: they go away again, whether the window
        -- just opened or just closed (otherwise the second press shows Blizzard's bags).
        settleBlizzard(wasShown)
    end
end
for _, name in ipairs(skip.hooks and {} or {"ToggleAllBags", "ToggleBackpack"}) do
    if _G[name] then hooksecurefunc(name, once(toggle, false, name)) end
end
for _, name in ipairs(skip.hooks and {} or {"OpenAllBags"}) do
    if _G[name] then hooksecurefunc(name, once(open, true, name)) end
end
for _, name in ipairs(skip.hooks and {} or {"CloseAllBags"}) do
    if _G[name] then hooksecurefunc(name, once(close, true, name)) end
end
-- The backpack button and the bag slot buttons toggle the window as well.
local function hookButton(b)
    if b and b.HookScript then b:HookScript("OnClick", once(toggle)) end
end
if not skip.buttons then
    hookButton(_G.MainMenuBarBackpackButton)
    for i = 0, 3 do hookButton(_G["CharacterBag" .. i .. "Slot"]) end
    hookButton(_G.CharacterReagentBag0Slot)
end

-- Item tooltips list the stored counts of all characters, the bank and the warband bank.
local function locationNames()
    return setmetatable({bags = VIEW_NAMES.bags, bank = VIEW_NAMES.bank, warband = VIEW_NAMES.warband,
        reagents = de and "Materialbank" or "Reagents", mail = de and "Post" or "Mail"},
        {__index = function(_, location)
            local guild = type(location) == "string" and location:match("^guild:(.+)$")
            return guild and ((de and "Gildenbank " or "Guild bank ") .. guild) or nil
        end})
end
-- The mark's meaning in words, in the item tooltip.
local function addTooltipTransmog(tooltip)
    local data = tooltip.GetPrimaryTooltipData and tooltip:GetPrimaryTooltipData()
    local link = data and plain(data.hyperlink)
    if not link and TooltipUtil and TooltipUtil.GetDisplayedItem then
        link = plain(select(2, TooltipUtil.GetDisplayedItem(tooltip)))
    end
    local state = transmogState(link)
    if not state then return end
    local text
    if state == "collected" then text = de and "Transmog: gesammelt" or NRF.Inline("Transmog: gesammelt", "Transmog: collected")
    elseif state == "missing" then text = de and "Transmog: fehlt, lernbar" or NRF.Inline("Transmog: fehlt, lernbar", "Transmog: missing, learnable")
    else text = de and "Transmog: nicht lernbar" or NRF.Inline("Transmog: nicht lernbar", "Transmog: cannot be learned") end
    local color = MOG_MARK[state].color
    tooltip:AddLine(text, color[1], color[2], color[3])
end

local function addTooltipCounts(tooltip)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    pcall(addTooltipTransmog, tooltip)
    pcall(function()
        if db.tooltipCounts == false or not tooltip.GetPrimaryTooltipData then return end
        local data = tooltip:GetPrimaryTooltipData()
        local id = data and plain(data.id)
        if type(id) ~= "number" then return end
        local total, parts = store:Count(id)
        local chars = {}
        for _, c in ipairs(store:Characters()) do chars[c.key] = c end
        local lines = Layout.TooltipLines(total, parts, chars, locationNames(), de and "Gesamt" or "Total")
        for _, line in ipairs(lines) do tooltip:AddDoubleLine(line[1], line[2], 0.8, 0.8, 0.8, 1, 1, 1) end
    end)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and not skip.tooltip then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addTooltipCounts)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "BAG_NEW_ITEMS_UPDATED", "ITEM_LOCK_CHANGED",
    "PLAYER_MONEY", "PLAYER_REGEN_ENABLED", "GET_ITEM_INFO_RECEIVED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
    "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANK_UPDATE_MONEY",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN"}) do
    events:RegisterEvent(event)
end
local LOOK_EVENTS = {TRANSMOG_COLLECTION_UPDATED = true, TRANSMOG_COLLECTION_SOURCE_ADDED = true,
    TRANSMOG_COSMETIC_COLLECTION_SOURCE_ADDED = true}
for event in pairs(LOOK_EVENTS) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", guard(function(_, event, arg1, arg2)
    if LOOK_EVENTS[event] then
        -- The bag content stays the same, only the marks change; the collection settles a moment later.
        refreshTransmog()
        C_Timer.After(.5, refreshTransmog)
        return
    end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        -- Names the protected function that was blocked, to find what in this module caused it.
        if arg1 == "NoRushFlow" then
            local text = "[Taschen] " .. event .. ": " .. tostring(arg2)
            db.lastBlocked = text .. "\n" .. (debugstack and debugstack(2, 8, 0) or "")
            UI.Message(text)
        end
        return
    end
    local types = Enum and Enum.PlayerInteractionType or {}
    if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        local shown = event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW"
        if shown then interactionAt = GetTime() end -- Blizzard shuffles its bags for any NPC window
        if arg1 and arg1 == types.Merchant then
            -- A vendor opens the bags (Blizzard's call is observed) and must not close the window again.
            if shown and not InCombatLockdown() then
                C_Timer.After(0.1, function()
                    if not (win and win:IsShown()) then open() end
                end)
            end
        elseif arg1 and arg1 == types.GuildBanker then
            if shown then
                interactionAt = GetTime()
                guildOpen = true
                open()
                for tab = 1, GetNumGuildBankTabs and GetNumGuildBankTabs() or 0 do QueryGuildBankTab(tab) end
                setView("guild")
                -- Blizzard's guild bank frame appears a moment later: keep it out of sight.
                C_Timer.After(0.2, function() if win and win:IsShown() then silenceAll() end end)
            else
                guildOpen = false
                if view == "guild" then setView("bags") end
            end
        elseif arg1 and (arg1 == types.Banker or arg1 == types.AccountBanker) then
            -- Retail 12 reports the banker through this event; BANKFRAME_OPENED may not come.
            if shown then
                interactionAt = GetTime()
                bankOpen = true
                snapshotCharacter()
                open()
                setView("bank")
                if win and win:IsShown() then silenceAll() end
                C_Timer.After(0.2, function() if win and win:IsShown() then silenceAll() end end)
            else
                bankOpen = false
                setView("bags")
            end
        end
        return
    end
    if event == "GUILDBANKBAGSLOTS_CHANGED" or event == "GUILDBANK_UPDATE_MONEY" then
        if view == "guild" then requestRefresh() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if not laidOut or dirty then prepareBags() end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if pendingClose then
            pendingClose = false
            C_Timer.After(0.2, function() settleBlizzard(true) end)
        end
        C_Timer.After(0.5, anchorWindow)
        snapshotSoon()
        if not laidOut then prepareBags() end
        if dirty then requestRefresh() end
        return
    end
    if event == "BANKFRAME_OPENED" then
        interactionAt = GetTime()
        bankOpen = true
        snapshotCharacter()
        open()
        setView("bank")
        C_Timer.After(0.2, function() if win and win:IsShown() then silenceAll() end end)
        return
    elseif event == "BANKFRAME_CLOSED" then
        bankOpen = false
        setView("bags")
        return
    end
    if event == "PLAYER_LOGIN" then
        snapshotCharacter()
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then
        if event == "BAG_UPDATE_DELAYED" and view == "bags" then inventoryChanged = true end
        snapshotSoon()
    end
    if view:sub(1, 5) == "char:" and event ~= "GET_ITEM_INFO_RECEIVED" and event ~= "BANKFRAME_OPENED" then return end
    if event == "ITEM_LOCK_CHANGED" and win and win:IsShown() then
        repaint()
        return
    end
    requestRefresh()
end))
end
