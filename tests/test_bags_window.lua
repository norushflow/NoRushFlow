-- Bag window smoke test with stub frames: dormant switch, layout from a fake bag, combat rule, hooks.
local combat, now = false, 1
local timers, hooks, created = {}, {}, {}
local function stub(extra)
    local o = {shown = false}
    return setmetatable(o, {__index = function(t, k)
        if extra and extra[k] then return extra[k] end
        if type(k) == "string" and (k:sub(1, 3) == "nrf" or k == "NewItemTexture" or k == "BattlepayItemTexture" or k == "flashAnim" or k == "newitemglowAnim") then return nil end
        if k == "Show" then return function(self) self.shown = true if rawget(self,"scripts") and self.scripts.OnShow then self.scripts.OnShow(self) end end end
        if k == "Hide" then return function(self) local was = self.shown self.shown = false if was and rawget(self,"scripts") and self.scripts.OnHide then self.scripts.OnHide(self) end end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "SetScript" then return function(self, n, f) rawset(self,"scripts", rawget(self,"scripts") or {}) self.scripts[n] = f end end
        if k == "GetText" then return function(self) return rawget(self,"text") or "" end end
        if k == "SetText" then return function(self, v) rawset(self, "text", v) end end
        if k == "CreateTexture" or k == "CreateFontString" then return function() return stub() end end
        if k == "GetNumPoints" then return function() return 0 end end
        return function() return nil end
    end})
end
local items = {
    [1] = {itemID = 10, stackCount = 5, quality = 1, iconFileID = 1, hyperlink = "a"},
    [2] = {itemID = 11, stackCount = 1, quality = 4, iconFileID = 2, hyperlink = "b"},
    [3] = {itemID = 12, stackCount = 1, quality = 0, iconFileID = 3, hyperlink = "c"},
}
local classes = {[10] = 0, [11] = 2, [12] = 15}
local env = setmetatable({
    C_Bank = {FetchPurchasedBankTabData = function() return {{}, {}} end, FetchBankLockedReason = function() return nil end},
    Enum = {PlayerInteractionType = {GuildBanker = 10}, BankType = {Character = 1, Account = 2}, BagIndex = {CharacterBankTab_1 = 6, CharacterBankTab_2 = 7,
        AccountBankTab_1 = 12, AccountBankTab_2 = 13, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5}},
    GetLocale = function() return "enUS" end,
    C_AddOns = {IsAddOnLoaded = function() return false end},
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 5 or 0 end,
        GetContainerItemInfo = function(bag, slot) return bag == 0 and items[slot] or nil end,
        GetContainerNumFreeSlots = function(bag) return bag == 0 and 2 or 0 end,
    },
    C_Item = {IsEquippableItem = function(l) return l == "b" end, GetDetailedItemLevelInfo = function() return 500 end, GetItemInfoInstant = function(id) if type(id) == "string" then id = ({a = 10, b = 11, c = 12})[id] end return id, nil, nil, nil, nil, classes[id] end,
        GetItemNameByID = function(id) return "Item" .. id end},
    C_NewItems = {IsNewItem = function() return false end, ClearAll = function() end},
    C_Timer = {After = function(_, f) timers[#timers + 1] = f end},
    CreateFrame = function(kind, name, _, template) local f = stub() f.kind = kind f.name = name created[#created + 1] = f
        if name then _G_NAMED = f end return f end,
    InCombatLockdown = function() return combat end,
    GetTime = function() return now end,
    hooksecurefunc = function(name, fn) hooks[name] = fn end,
    UnitName = function() return "Ann" end, GetRealmName = function() return "R1" end,
    GetNormalizedRealmName = function() return "R1" end, UnitClass = function() return "Mage", "MAGE" end,
    UnitFactionGroup = function() return "Alliance" end, GetMoney = function() return 100 end,
    C_CurrencyInfo = {GetCoinTextureString = function() return "1s" end}, time = os.time, tinsert = table.insert, UISpecialFrames = {},
    SetItemButtonTexture = function() end, SetItemButtonCount = function() end, SetItemButtonQuality = function() end,
    SetItemButtonDesaturated = function() end, SlashCmdList = {},
    GetNumGuildBankTabs = function() return 1 end, GetGuildBankTabInfo = function() return "T", 1, true end,
    GetGuildBankItemInfo = function(_, slot) if slot == 1 then return 1234, 4, false, false, 1 end end,
    GetGuildBankItemLink = function(_, slot) return slot == 1 and "b" or nil end,
    QueryGuildBankTab = function() end, GetGuildBankMoney = function() return 77 end, GetGuildInfo = function() return "Gilde" end,
    PickupGuildBankItem = function(t, s) _G_PICKED = t .. ":" .. s end, AutoStoreGuildBankItem = function() end,
    ToggleAllBags = function() end, OpenAllBags = function() end, CloseAllBags = function() end,
    ContainerFrameCombinedBags = stub(),
}, {__index = _G})
env._G = env
local chunk = setfenv and setfenv(assert(loadfile("Retail/Modules/Bags.lua")), env) or assert(loadfile("Retail/Modules/Bags.lua", "t", env))
local nrf = {}
assert(loadfile("Shared/Modules/NRFBagStore.lua"))("NoRushFlow", nrf)
assert(loadfile("Shared/Modules/NRFBagLayout.lua"))("NoRushFlow", nrf)
local loader
nrf.Register = function(_, _, load) loader = load end
chunk("NoRushFlow", nrf)
local UI = {Style = {Button = function() end, Panel = function() end, Close = function() end, Color = setmetatable({}, {__index = function() return {1, 1, 1, 1} end})},
    Text = function() return stub() end, Foreign = function(f, fn) return pcall(fn, f) end, Message = function() end}
local config = {account = {}}
loader("NoRushFlow", UI, config)
assert(nrf.ToggleBags and hooks.ToggleAllBags and hooks.OpenAllBags and hooks.CloseAllBags)
local function flush() local list = timers timers = {} for _, f in ipairs(list) do f() end end

hooks.ToggleAllBags()
flush()
local win = _G_NAMED
assert(win and win:IsShown(), "window opens")
-- Three items plus one reachable empty slot become buttons: consumable, equipment, junk sections.
local shown = 0
for _, f in ipairs(created) do if f.kind == "ItemButton" and f.shown then shown = shown + 1 end end
assert(shown == 4, shown)
-- Same keypress, second hook: no double toggle.
hooks.ToggleAllBags()
assert(win:IsShown())
now = 2
hooks.CloseAllBags()
assert(not win:IsShown())
-- In combat with a built layout the window opens and only repaints.
now = 3
hooks.OpenAllBags(); flush()
combat = true
items[4] = {itemID = 10, stackCount = 1, quality = 1, iconFileID = 1, hyperlink = "a"}
env.C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 5 or 0 end
local before = shown
hooks.OpenAllBags(); flush()
combat = false
flush()
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "BAG_UPDATE_DELAYED") end end
flush()
assert(config.account.bags.chars["Ann-R1"].locations.bags, "bags snapshot stored")
-- Bank: opening the banker switches to the bank view and stores bank and warband.
env.C_Container.GetContainerNumSlots = function(bag) return (bag == 0 or bag == 6 or bag == 12) and 5 or 0 end
env.C_Container.GetContainerItemInfo = function(bag, slot)
    if bag == 6 and slot == 1 then return {itemID = 50, stackCount = 3, quality = 1, iconFileID = 5} end
    if bag == 12 and slot == 1 then return {itemID = 60, stackCount = 2, quality = 1, iconFileID = 6} end
    return bag == 0 and items[slot] or nil
end
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "BANKFRAME_OPENED") end end
flush()
local data = config.account.bags
assert(data.chars["Ann-R1"].locations.bank.items[1].id == 50, "bank stored")
assert(data.shared.warband.items[1].id == 60, "warband stored once, shared")
assert(select(1, nrf.BagStoreInstance:Count(50)) == 3)
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "BANKFRAME_CLOSED") end end
-- Character view: another character's stored items show on plain buttons.
nrf.BagStoreInstance:SetCharacter("Bob-R1", {name = "Bob", realm = "R1", class = "WARRIOR", money = 5})
nrf.BagStoreInstance:Snapshot("Bob-R1", "bags", {{id = 10, count = 4, quality = 1}, {id = 11, count = 1, quality = 4}}, 10)
local tab
for _, f in ipairs(created) do if rawget(f, "text") == "Characters" then tab = f end end
assert(tab, "characters tab exists")
tab.scripts.OnClick(tab)
flush()
local plainShown = 0
for _, f in ipairs(created) do if f.kind == "Button" and f.itemID and f.shown then plainShown = plainShown + 1 end end
assert(plainShown == 2, plainShown)
-- Tooltip counts come from the store across characters.
local total = nrf.BagStoreInstance:Count(10)
assert(total >= 4)
-- Guild bank: opens in the window, one tile per item plus a free slot, clicks go to the real slot.
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10) end end
flush()
local guildTiles = {}
for _, f in ipairs(created) do if f.kind == "Button" and f.gtab and f.shown then guildTiles[#guildTiles + 1] = f end end
assert(#guildTiles == 2, #guildTiles)
guildTiles[1].scripts.OnClick(guildTiles[1], "LeftButton")
assert(_G_PICKED == "1:1")
assert(config.account.bags.shared["guild:Gilde"], "guild bank stored")
-- Dormant while Baganator is loaded.
env.C_AddOns.IsAddOnLoaded = function(n) return n == "Baganator" end
hooks = {}
loader("NoRushFlow", UI, {account = {}})
assert(not hooks.ToggleAllBags, "dormant next to Baganator")
print("test_bags_window: ok")
