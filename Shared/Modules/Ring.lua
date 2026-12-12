local _, Project = ...
-- Ring menu: hold a key, a ring of spells, items, toys, mounts or macros opens around the cursor,
-- releasing the key over an entry uses it. Keys come from the WoW key bindings (Bindings.xml,
-- one CLICK binding per ring). The selection runs in a secure snippet and the click is performed
-- by Blizzard's SecureActionButtonTemplate, so the rings also work in combat. The visible ring is
-- an ordinary frame that only follows the secure state.
local SLOTS, MAX_ENTRIES = 8, 12
local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end
local function bindingCommand(slot) return "CLICK NoRushFlowRing" .. slot .. ":LeftButton" end
-- Bindings.xml files the rings under their own "NoRushFlow" category instead of "AddOns".
_G.BINDING_HEADER_NORUSHFLOWRING = tr("Ringmenü", "Ring menu")
for slot = 1, SLOTS do _G["BINDING_NAME_" .. bindingCommand(slot)] = "Ring " .. slot end

Project.Register("Both", "NRF", function(...)
local _, NRF = ...
local RETAIL = Project.client == "Retail"
local DEAD_ZONE = 18
local ICON_SIZE, OPEN_TIME, CLOSE_TIME = 40, .18, .14
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local RANDOM_MOUNT = "Interface\\Icons\\Ability_Mount_RidingHorse"
local KINDS = {spell = true, item = true, toy = RETAIL, mount = RETAIL, macro = true, system = true}

-- Game windows. "button" entries press Blizzard's micro menu button with /click, which also works in
-- combat; "func" entries call the toggle function Blizzard's own key bindings use. "needs" lists the
-- functions the button's OnClick calls: Forever has the Retail micro menu, but not every addon
-- behind it (the adventure guide's CanShowEncounterJournal, for example), and a missing one raises
-- a Lua error on every click. Forever offers only what its own micro menu has ("forever"), in that
-- order; "retail = false" entries exist only there. "label" names Blizzard's localized caption.
local QUICK = "KeybindFrames_InQuickKeybindMode"
local SYSTEM = {
    {id = "character", name = tr("Charakter", "Character"), button = "CharacterMicroButton", forever = true,
        needs = {QUICK, "ToggleCharacter"}, icon = "Interface\\Icons\\INV_Chest_Cloth_17"},
    {id = "professions", name = tr("Berufe", "Professions"), button = "ProfessionMicroButton", forever = true,
        needs = {QUICK, "ToggleProfessionsBook"}, icon = "Interface\\Icons\\Trade_BlackSmithing"},
    {id = "spellbook", name = tr("Zauberbuch", "Spellbook"), button = not RETAIL and "SpellbookMicroButton",
        needs = {QUICK, "PlayerSpellsUtil.TogglePlayerSpellsFrame"}, forever = true,
        func = RETAIL and "PlayerSpellsUtil.ToggleSpellBookFrame", icon = "Interface\\Icons\\INV_Misc_Book_09"},
    {id = "talents", name = tr("Talente", "Talents"), button = RETAIL and "PlayerSpellsMicroButton" or "TalentMicroButton",
        needs = {QUICK, "PlayerSpellsUtil.TogglePlayerSpellsFrame"}, forever = true,
        icon = "Interface\\Icons\\Ability_Marksmanship"},
    {id = "legacy", name = tr("Klassisch", "Legacy"), label = "LEGACY_BUTTON", button = "LegacyMicroButton",
        retail = false, forever = true, needs = {QUICK, "ToggleLegacySystemUI"},
        icon = "Interface\\Icons\\INV_Misc_Book_11"},
    {id = "questlog", name = tr("Questlog", "Quest log"), button = "QuestLogMicroButton", forever = true,
        needs = {QUICK, "ToggleQuestLog"}, icon = "Interface\\Icons\\INV_Misc_Book_08"},
    {id = "housing", name = "Housing", label = "HOUSING_MICRO_BUTTON", button = "HousingMicroButton",
        retail = false, forever = true, needs = {QUICK, "HousingFramesUtil.ToggleHousingDashboard"},
        icon = "Interface\\Icons\\INV_Misc_Key_03"},
    {id = "achievements", name = tr("Erfolge", "Achievements"), button = "AchievementMicroButton",
        needs = {QUICK, "ToggleAchievementFrame", "CanShowAchievementUI"},
        icon = "Interface\\Icons\\Achievement_Quests_Completed_08"},
    {id = "map", name = tr("Weltkarte", "World map"), func = "ToggleWorldMap",
        icon = "Interface\\Icons\\INV_Misc_Map_01"},
    {id = "bags", name = tr("Taschen", "Bags"), func = "ToggleAllBags",
        icon = "Interface\\Icons\\INV_Misc_Bag_08"},
    {id = "social", name = tr("Freunde", "Friends"), func = "ToggleFriendsFrame",
        icon = "Interface\\Icons\\INV_Letter_02"},
    {id = "guild", name = tr("Gilde und Communitys", "Guild and communities"), button = "GuildMicroButton",
        forever = true, needs = {QUICK, "ToggleGuildFrame"}, icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01"},
    {id = "lfd", name = tr("Dungeonbrowser", "Group finder"), button = "LFDMicroButton", forever = true,
        needs = {QUICK, "ToggleGroupFinderFrame"}, icon = "Interface\\Icons\\INV_Misc_GroupLooking"},
    {id = "pvp", name = tr("PvP", "PvP"), func = "TogglePVPUI", icon = "Interface\\Icons\\Achievement_BG_winWSG"},
    {id = "collections", name = tr("Sammlungen", "Collections"), button = "CollectionsMicroButton", forever = true,
        needs = {QUICK, "ToggleCollectionsJournal"}, icon = "Interface\\Icons\\INV_Box_PetCarrier_01"},
    {id = "journal", name = tr("Abenteuerführer", "Adventure guide"), button = "EJMicroButton",
        needs = {QUICK, "CanShowEncounterJournal", "ToggleEncounterJournal"}, icon = "Interface\\Icons\\INV_Misc_Book_17"},
    {id = "calendar", name = tr("Kalender", "Calendar"), func = "ToggleCalendar",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01"},
    {id = "shop", name = tr("Shop", "Shop"), button = "StoreMicroButton", needs = {"ToggleStoreUI"}, forever = true,
        icon = "Interface\\Icons\\INV_Misc_Coin_02"},
    -- Retail only: Blizzard's secure "teleporthome" action (the same one the housing dashboard uses),
    -- fed with the player's own plot from PLAYER_HOUSE_LIST_UPDATED. Offered once the house is known.
    -- Blizzard_MacroUI loads on demand; opening is skipped in combat (the window is not needed there).
    {id = "macros", name = tr("Makros", "Macros"), label = "MACROS", forever = true,
        text = '/run if InCombatLockdown() then return end C_AddOns.LoadAddOn("Blizzard_MacroUI") '
            .. 'if MacroFrame:IsShown() then HideUIPanel(MacroFrame) else ShowUIPanel(MacroFrame) end',
        icon = "Interface\\Icons\\INV_Misc_Note_01"},
    {id = "housetele", name = tr("Zum Haus teleportieren", "Teleport home"), label = "HOUSING_DASHBOARD_TELEPORT_TO_PLOT",
        house = true, icon = 7252953},
    -- The game menu button only reacts while the mouse is over it, so /click does nothing.
    {id = "menu", name = tr("Spielmenü", "Game menu"), func = "ToggleGameMenu", forever = true,
        icon = "Interface\\Icons\\INV_Misc_Gear_01"},
}
for _, info in ipairs(SYSTEM) do
    local caption = info.label and _G[info.label]
    if type(caption) == "string" and caption ~= "" then info.name = caption end
end
local SYSTEM_BY_ID = {}
for _, info in ipairs(SYSTEM) do SYSTEM_BY_ID[info.id] = info end

-- Game data (spells, items, mounts, macros, global lookups) comes from NRF.RingGame, so tests can feed
-- their own; the defaults below read the live client.
local Game = NRF.RingGame or {}
NRF.RingGame = Game
local function resolve(path) return Game.resolve(path) end

-- The player's house for the teleport entry, set by the PLAYER_HOUSE_LIST_UPDATED handler below.
local house
-- Housing neighborhood maps (Horde and Alliance), as Zygor's LibRover uses them to tell when the
-- player is in the housing zone; inside a house or plot C_Housing answers directly.
local HOUSING_MAPS = {[2351] = true, [2352] = true}
local function inHousing()
    if type(C_Housing) == "table" and type(C_Housing.IsInsideHouseOrPlot) == "function" then
        local ok, inside = pcall(C_Housing.IsInsideHouseOrPlot)
        if ok and inside == true then return true end
    end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    return type(map) == "number" and HOUSING_MAPS[map] == true
end

-- Only windows this client actually has.
local function systemAvailable(info)
    if not info then return false end
    if info.house then return RETAIL and house ~= nil end
    if info.text then return type(resolve("C_AddOns.LoadAddOn")) == "function" end
    if RETAIL and info.retail == false or not RETAIL and not info.forever then return false end
    if info.button then
        if resolve(info.button) == nil then return false end
        for _, path in ipairs(info.needs or {}) do
            if type(resolve(path)) ~= "function" then return false end
        end
        return true
    end
    return info.func and type(resolve(info.func)) == "function"
end

local function systemMacro(info)
    if info.text then return info.text end
    if info.button then return "/click " .. info.button end
    return "/run " .. info.func .. "()"
end

local db, buttons, pending = nil, {}, false

local function call(func, ...)
    if type(func) ~= "function" then return nil end
    local ok, a, b, c, d, e, f, g = pcall(func, ...)
    if ok then return a, b, c, d, e, f, g end
end

-- Entry data ------------------------------------------------------------------------------------




Game.resolve = Game.resolve or function(path)
    local value = _G
    for part in path:gmatch("[^.]+") do
        if type(value) ~= "table" then return nil end
        value = value[part]
    end
    return value
end
Game.spell = Game.spell or function(value)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = call(C_Spell.GetSpellInfo, value)
        if type(info) == "table" and info.spellID then return info.spellID, info.name, info.iconID end
    end
    if GetSpellInfo then
        local name, _, icon, _, _, _, id = call(GetSpellInfo, value)
        if name then return id or tonumber(value), name, icon end
    end
end

Game.item = Game.item or function(value)
    local id = tonumber(value)
    if not id then
        local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        id = call(instant, value)
    end
    if not id then return nil end
    local name = call(C_Item and C_Item.GetItemNameByID, id) or call(GetItemInfo, id)
    local icon = call(C_Item and C_Item.GetItemIconByID, id) or call(GetItemIcon, id)
    return id, name, icon
end

Game.mount = Game.mount or function(id)
    if id == 0 then return 0, tr("Zufälliges Lieblingsreittier", "Random favorite mount"), RANDOM_MOUNT end
    local journal = C_MountJournal
    local name, spellID, icon = call(journal and journal.GetMountInfoByID, id)
    if name then return id, name, icon, spellID end
end

Game.macro = Game.macro or function(id) return call(GetMacroInfo, id) end
local function spellInfo(value) return Game.spell(value) end
local function itemInfo(value) return Game.item(value) end
local function mountInfo(id) return Game.mount(id) end

local function macroInfo(entry)
    if entry.text then
        local first = entry.text:match("^[^\n]*") or ""
        return entry.text, entry.label or first, QUESTION
    end
    local name, icon = Game.macro(entry.id)
    return name, name or entry.id, icon
end

-- Name and icon for the editor and the ring display.
local function describe(entry)
    local name, icon
    if entry.kind == "spell" then
        local _, n, i = spellInfo(entry.id)
        name, icon = n, i
    elseif entry.kind == "item" or entry.kind == "toy" then
        local _, n, i = itemInfo(entry.id)
        name, icon = n, i
    elseif entry.kind == "mount" then
        local _, n, i = mountInfo(entry.id)
        name, icon = n, i
    elseif entry.kind == "macro" then
        local _, n, i = macroInfo(entry)
        name, icon = n, i
    elseif entry.kind == "system" then
        local info = SYSTEM_BY_ID[entry.id]
        if info then name, icon = info.name, info.icon end
        -- Inside the housing zone the entry brings the player back.
        if info and info.house and RETAIL and house and inHousing() then
            name = _G.HOUSING_DASHBOARD_RETURN or tr("Zurückkehren", "Return")
        end
    end
    return name or entry.name or tostring(entry.id or "?"), icon or QUESTION
end

-- Secure button attributes (type, attribute key, value) for one entry.
local function action(entry)
    if entry.kind == "spell" then
        local id, name = spellInfo(entry.id)
        -- Forever casts by name so the highest learned rank is used.
        if RETAIL then return "spell", "spell", id or entry.id end
        return "spell", "spell", name or entry.name or entry.id
    elseif entry.kind == "item" then
        return "item", "item", "item:" .. tostring(entry.id)
    elseif entry.kind == "toy" and RETAIL then
        return "toy", "toy", entry.id
    elseif entry.kind == "mount" and RETAIL then
        -- Mounts are not in the spellbook, so a spell button with the mount's spell ID does nothing.
        -- /cast with the name summons (and dismounts) like a macro; the random favorite has its own
        -- spell (150544).
        local name
        if entry.id == 0 then
            local _, randomName = spellInfo(150544)
            name = randomName
        else
            local _, mountName = mountInfo(entry.id)
            name = mountName
        end
        if name then return "macro", "macrotext", "/cast " .. name end
        return "macro", "macrotext", "/run C_MountJournal.SummonByID(" .. tonumber(entry.id) .. ")"
    elseif entry.kind == "macro" then
        if entry.text then return "macro", "macrotext", entry.text end
        return "macro", "macro", entry.id
    elseif entry.kind == "system" then
        local info = SYSTEM_BY_ID[entry.id]
        if info and info.house then
            -- The secure type needs three attributes; the snippet copies the other two by slice.
            if systemAvailable(info) and inHousing() then
                -- Both addons that use it press a secure "returnhome" button without attributes.
                return "returnhome", "nrf-return", true
            elseif systemAvailable(info) then
                return "teleporthome", "house-guid", house.houseGUID,
                    {["nrf-hn"] = house.neighborhoodGUID, ["nrf-hp"] = house.plotID}
            end
        elseif systemAvailable(info) then
            return "macro", "macrotext", systemMacro(info)
        end
    end
end

-- Entry description and secure attributes, for tests.
NRF.RingModel = {describe = describe, action = action}

-- Storage ---------------------------------------------------------------------------------------

local function ring(slot)
    local list = db.list
    local data = list[slot]
    if type(data) ~= "table" then
        data = {}
        list[slot] = data
    end
    data.entries = type(data.entries) == "table" and data.entries or {}
    if type(data.name) ~= "string" or data.name == "" then data.name = "Ring " .. slot end
    -- Drop entries this client cannot use (toys and mounts exist only on Retail).
    for index = #data.entries, 1, -1 do
        local entry = data.entries[index]
        if type(entry) ~= "table" or not KINDS[entry.kind] then table.remove(data.entries, index) end
    end
    return data
end

local function bindingKey(slot)
    local key = call(GetBindingKey, bindingCommand(slot))
    if key and GetBindingText then key = call(GetBindingText, key, "KEY_") or key end
    return key
end

-- Secure part -----------------------------------------------------------------------------------

-- Runs in the restricted environment. Down: remember the cursor as the ring centre and open the
-- display. Up: pick the slice by angle (slice 1 on top, clockwise), copy its action into the
-- regular attributes and let SecureActionButtonTemplate perform it (useOnKeyDown is false).
local PRE_CLICK = [[
    local count = self:GetAttribute("nrf-n") or 0
    if down then
        local x, y = self:GetMousePosition()
        if count == 0 or not x then return false end
        self:SetAttribute("nrf-cx", x)
        self:SetAttribute("nrf-cy", y)
        self:SetAttribute("nrf-open", true)
        return false
    end
    local cx, cy = self:GetAttribute("nrf-cx"), self:GetAttribute("nrf-cy")
    self:SetAttribute("nrf-cx", nil)
    self:SetAttribute("nrf-cy", nil)
    if self:GetAttribute("nrf-open") then self:SetAttribute("nrf-open", false) end
    local x, y = self:GetMousePosition()
    if count == 0 or not cx or not x then return false end
    local dx, dy = (x - cx) * self:GetWidth(), (y - cy) * self:GetHeight()
    local dead = self:GetAttribute("nrf-dead") or 18
    if dx * dx + dy * dy < dead * dead then return false end
    local angle = math.deg(math.atan2(dx, dy))
    if angle < 0 then angle = angle + 360 end
    local step = 360 / count
    local index = math.floor((angle + step / 2) / step) % count + 1
    local kind = self:GetAttribute("nrf-t" .. index)
    if not kind then return false end
    self:SetAttribute("spell", nil)
    self:SetAttribute("item", nil)
    self:SetAttribute("toy", nil)
    self:SetAttribute("macro", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("type", kind)
    self:SetAttribute(self:GetAttribute("nrf-k" .. index), self:GetAttribute("nrf-v" .. index))
    if kind == "teleporthome" then
        self:SetAttribute("house-neighborhood-guid", self:GetAttribute("nrf-hn" .. index))
        self:SetAttribute("house-plot-id", self:GetAttribute("nrf-hp" .. index))
    end
]]

local display, showRing, hideRing

local function apply(slot)
    local button = buttons[slot]
    if not button then return end
    local data = ring(slot)
    local count = 0
    for _, entry in ipairs(data.entries) do
        if count >= MAX_ENTRIES then break end
        local kind, key, value, extra = action(entry)
        if kind and value ~= nil then
            count = count + 1
            button:SetAttribute("nrf-t" .. count, kind)
            button:SetAttribute("nrf-k" .. count, key)
            button:SetAttribute("nrf-v" .. count, value)
            button:SetAttribute("nrf-hn" .. count, extra and extra["nrf-hn"])
            button:SetAttribute("nrf-hp" .. count, extra and extra["nrf-hp"])
            entry.slice = count
        else
            entry.slice = nil
        end
    end
    for index = count + 1, MAX_ENTRIES do
        button:SetAttribute("nrf-t" .. index, nil)
        button:SetAttribute("nrf-k" .. index, nil)
        button:SetAttribute("nrf-v" .. index, nil)
        button:SetAttribute("nrf-hn" .. index, nil)
        button:SetAttribute("nrf-hp" .. index, nil)
    end
    button:SetAttribute("type", nil)
    button:SetAttribute("nrf-n", count)
    _G["BINDING_NAME_" .. bindingCommand(slot)] = "Ring " .. slot .. ": " .. data.name
end

local function applyAll()
    if InCombatLockdown() then
        pending = true
        return false
    end
    pending = false
    for slot = 1, SLOTS do apply(slot) end
    return true
end

local function createButtons()
    local header = CreateFrame("Frame", "NoRushFlowRingHeader", UIParent, "SecureHandlerBaseTemplate")
    for slot = 1, SLOTS do
        local button = CreateFrame("Button", "NoRushFlowRing" .. slot, UIParent, "SecureActionButtonTemplate")
        -- Covers the screen so the snippet can read the cursor; never takes mouse input itself.
        button:SetAllPoints(UIParent)
        button:EnableMouse(false)
        button:RegisterForClicks("AnyDown", "AnyUp")
        button:SetAttribute("useOnKeyDown", false)
        button:SetAttribute("nrf-dead", DEAD_ZONE)
        button:SetAttribute("nrf-n", 0)
        SecureHandlerWrapScript(button, "OnClick", header, PRE_CLICK)
        button:HookScript("OnAttributeChanged", function(_, name, value)
            if name ~= "nrf-open" then return end
            if value then showRing(slot) else hideRing() end
        end)
        buttons[slot] = button
    end
end

-- Display ---------------------------------------------------------------------------------------

local function sliceAt(count, dx, dy)
    if count == 0 or dx * dx + dy * dy < DEAD_ZONE * DEAD_ZONE then return nil end
    local angle = math.deg(math.atan2(dx, dy))
    if angle < 0 then angle = angle + 360 end
    local step = 360 / count
    return math.floor((angle + step / 2) / step) % count + 1
end

local function cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x / scale, y / scale
end

-- Cooldowns ---------------------------------------------------------------------------------------
-- Shown on the ring icons while the ring is open. Spells use Blizzard's duration object (safe for
-- secret cooldowns in combat); items, toys and the housing teleport give plain numbers, which are
-- only used when they are not secret.

local function plain(value) return type(value) == "number" and not (issecretvalue and issecretvalue(value)) end

local function applyCooldown(icon, entry)
    local cooldown = icon.cooldown
    if not cooldown then return end
    local start, duration
    local kind = entry and entry.kind
    if kind == "spell" then
        local id = spellInfo(entry.id)
        if id and C_Spell and C_Spell.GetSpellCooldownDuration and cooldown.SetCooldownFromDurationObject then
            local object = call(C_Spell.GetSpellCooldownDuration, id, true)
            if object then
                cooldown:SetCooldownFromDurationObject(object)
                return
            end
        end
        local info = id and C_Spell and C_Spell.GetSpellCooldown and call(C_Spell.GetSpellCooldown, id)
        if type(info) == "table" then
            if info.isOnGCD ~= true then start, duration = info.startTime, info.duration end
        elseif id and GetSpellCooldown then
            -- Older clients: plain start and duration.
            start, duration = call(GetSpellCooldown, id)
        end
    elseif kind == "item" or kind == "toy" then
        local read = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        start, duration = call(read, tonumber(entry.id))
    elseif kind == "system" and entry.id == "housetele" and RETAIL and not inHousing()
        and C_Housing and C_Housing.GetVisitCooldownInfo then
        local info = call(C_Housing.GetVisitCooldownInfo)
        if type(info) == "table" then start, duration = info.startTime, info.duration end
    end
    -- The global cooldown (up to 1.5 s) is not worth showing.
    if plain(start) and plain(duration) and start > 0 and duration > 1.5 then
        cooldown:SetCooldown(start, duration)
    else
        cooldown:Clear()
    end
end

local function refreshCooldowns()
    if not display or not display:IsShown() then return end
    for index = 1, display.count do
        local icon = display.icons[index]
        if icon then applyCooldown(icon, icon.entry) end
    end
end

local function buildDisplay()
    display = CreateFrame("Frame", nil, UIParent)
    display:SetSize(1, 1)
    display:SetFrameStrata("FULLSCREEN_DIALOG")
    display:Hide()
    display.icons = {}
    local center = display:CreateTexture(nil, "BACKGROUND")
    center:SetSize(14, 14)
    center:SetPoint("CENTER")
    center:SetTexture("Interface\\COMMON\\Indicator-Gray")
    display.center = center
    display.label = display:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    display.label:SetPoint("CENTER", 0, -22)
    display.title = display:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    display.title:SetPoint("CENTER", 0, 20)
    for index = 1, MAX_ENTRIES do
        local icon = CreateFrame("Frame", nil, display)
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon.zoom = 1
        -- Round icons: every layer is cut by the same circular mask.
        local function round(layer, inset, r, g, b, a)
            local texture = icon:CreateTexture(nil, layer)
            texture:SetPoint("TOPLEFT", -inset, inset)
            texture:SetPoint("BOTTOMRIGHT", inset, -inset)
            if r then texture:SetColorTexture(r, g, b, a) end
            local mask = icon:CreateMaskTexture()
            mask:SetAllPoints(texture)
            mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            texture:AddMaskTexture(mask)
            return texture
        end
        icon.glow = round("BACKGROUND", 5, 1, .82, 0, .95)
        icon.border = round("BORDER", 2, 0, 0, 0, .9)
        icon.texture = round("ARTWORK", 0)
        icon.texture:SetTexCoord(.07, .93, .07, .93)
        local cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
        cooldown:SetAllPoints(icon)
        cooldown:SetSwipeTexture(CIRCLE)
        cooldown:SetDrawEdge(false)
        cooldown:SetDrawBling(false)
        cooldown:SetHideCountdownNumbers(false)
        icon.cooldown = cooldown
        display.icons[index] = icon
    end
    -- Cooldown changes only matter while the ring is on screen.
    local watcher = CreateFrame("Frame")
    local last = 0
    watcher:SetScript("OnEvent", function()
        local now = GetTime()
        if now - last < .1 then return end
        last = now
        refreshCooldowns()
    end)
    display.watcher = watcher
    display:SetScript("OnHide", function() watcher:UnregisterAllEvents() end)
    display:SetScript("OnUpdate", function(self, elapsed)
        local now = GetTime()
        -- Closing: the ring fades out, the chosen entry grows a little more.
        local closing = self.closing and math.min(1, (now - self.closing) / CLOSE_TIME)
        if closing and closing >= 1 then
            self:Hide()
            return
        end
        local x, y = cursor()
        local selected = closing and self.selected or sliceAt(self.count, x - self.x, y - self.y)
        if selected ~= self.selected then
            self.selected = selected
            self.label:SetText(selected and self.names[selected] or "")
            self.labelTime = now
        end
        self.label:SetAlpha(math.min(1, (now - (self.labelTime or now)) / .12))
        local pulse = .7 + .3 * math.sin(now * 7)
        local step = math.min(1, elapsed * 14)
        for index = 1, self.count do
            local icon = self.icons[index]
            -- Opening: all icons move straight out from the centre at the same time.
            local progress = math.min(1, (now - self.opened) / OPEN_TIME)
            local ease = 1 - (1 - progress) ^ 3
            local angle = icon.angle
            local radius = self.radius * ease
            if closing then radius = self.radius * (1 + .15 * closing) end
            icon:SetPoint("CENTER", self, "CENTER", radius * math.sin(angle), radius * math.cos(angle))
            local active = index == selected
            local target = active and (closing and 1.5 or 1.3) or (selected and .9 or 1)
            icon.zoom = icon.zoom + (target - icon.zoom) * step
            icon:SetSize(ICON_SIZE * icon.zoom * (.4 + .6 * ease), ICON_SIZE * icon.zoom * (.4 + .6 * ease))
            local alpha = ease * ((active or not selected) and 1 or .65)
            if closing then alpha = active and (1 - closing) or alpha * (1 - closing) * .6 end
            icon:SetAlpha(alpha)
            icon.glow:SetShown(active)
            icon.glow:SetAlpha(closing and 1 or pulse)
        end
        local base = closing and (1 - closing) or math.min(1, (now - self.opened) / OPEN_TIME)
        self.center:SetAlpha(base)
        self.title:SetAlpha(base)
        if not closing then self.label:SetAlpha(self.label:GetAlpha() * base) end
    end)
end

function showRing(slot)
    if not display then buildDisplay() end
    local data = ring(slot)
    local entries = {}
    for _, entry in ipairs(data.entries) do
        if entry.slice then entries[entry.slice] = entry end
    end
    local count = buttons[slot] and buttons[slot]:GetAttribute("nrf-n") or 0
    display.radius = count <= 6 and 76 or 76 + (count - 6) * 11
    display.names, display.count, display.selected = {}, count, nil
    display.opened, display.closing = GetTime(), nil
    for index = 1, MAX_ENTRIES do
        local icon = display.icons[index]
        local entry = entries[index]
        if index <= count then
            local name, texture = describe(entry or {})
            display.names[index] = name
            icon.texture:SetTexture(texture)
            icon.entry = entry
            icon.angle = math.rad((index - 1) * 360 / count)
            icon.zoom = 1
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", display, "CENTER", 0, 0)
            icon:SetAlpha(0)
            icon.glow:Hide()
            icon:Show()
        else
            icon:Hide()
        end
    end
    display.title:SetText(data.name)
    display.label:SetText("")
    display.x, display.y = cursor()
    display:ClearAllPoints()
    display:SetPoint("CENTER", UIParent, "BOTTOMLEFT", display.x, display.y)
    display:Show()
    refreshCooldowns()
    display.watcher:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    display.watcher:RegisterEvent("BAG_UPDATE_COOLDOWN")
end

function hideRing()
    if display and display:IsShown() and not display.closing then display.closing = GetTime() end
end

-- Adding entries --------------------------------------------------------------------------------

local function add(slot, entry)
    local data = ring(slot)
    if #data.entries >= MAX_ENTRIES then
        NRF.Message(tr("Ein Ring fasst höchstens " .. MAX_ENTRIES .. " Einträge.",
            "A ring holds at most " .. MAX_ENTRIES .. " entries."))
        return false
    end
    local name = describe(entry)
    entry.name = name
    data.entries[#data.entries + 1] = entry
    if not applyAll() then
        NRF.Message(tr("Gespeichert, gilt nach dem Kampf.", "Saved, applies after combat."))
    end
    return true
end

local function hasToy(id)
    return RETAIL and C_ToyBox and call(PlayerHasToy, id) and call(C_ToyBox.GetToyInfo, id) ~= nil
end

-- Converts what is on the cursor (spellbook, bags, toy box, mount journal, macro frame).
local function entryFromCursor()
    local kind, a, b, c = call(GetCursorInfo)
    if kind == "spell" then
        local id = tonumber(c)
        if not id and a and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
            local info = call(C_SpellBook.GetSpellBookItemInfo, a, b)
            id = type(info) == "table" and info.spellID or nil
        end
        if not id and a and GetSpellBookItemInfo then
            local _, spellID = call(GetSpellBookItemInfo, a, b)
            id = spellID
        end
        return id and {kind = "spell", id = id}
    elseif kind == "item" then
        local id = tonumber(a)
        if not id then return nil end
        local count = call(C_Item and C_Item.GetItemCount, id) or call(GetItemCount, id) or 0
        if count == 0 and hasToy(id) then return {kind = "toy", id = id} end
        return {kind = "item", id = id}
    elseif kind == "toy" then
        return {kind = "toy", id = tonumber(a)}
    elseif kind == "mount" and RETAIL then
        local id = tonumber(a)
        if id and mountInfo(id) then return {kind = "mount", id = id} end
        local fromIndex = call(C_MountJournal and C_MountJournal.GetDisplayedMountID, b)
        return fromIndex and {kind = "mount", id = fromIndex}
    elseif kind == "macro" then
        local name = call(GetMacroInfo, a)
        return name and {kind = "macro", id = name}
    end
end

local function findMount(text)
    if text == "" then return 0 end
    local journal = C_MountJournal
    local ids = call(journal and journal.GetMountIDs) or {}
    local wanted = text:lower()
    for _, id in ipairs(ids) do
        local name = call(journal.GetMountInfoByID, id)
        if name and name:lower() == wanted then return id end
    end
end

local function entryFromText(kind, text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if kind == "spell" then
        local id = spellInfo(tonumber(text) or text)
        return id and {kind = "spell", id = id}
    elseif kind == "item" or kind == "toy" then
        local id = itemInfo(text)
        if kind == "toy" and id and not hasToy(id) then return nil end
        return id and {kind = kind, id = id}
    elseif kind == "mount" then
        local id = findMount(text)
        return id and {kind = "mount", id = id}
    elseif kind == "macro" then
        local name = call(GetMacroInfo, text)
        return name and {kind = "macro", id = name}
    end
end

-- Editor ----------------------------------------------------------------------------------------

local Menu, C, NATIVE
local panel, selected = nil, 1
local slotButtons, rows = {}, {}
local nameBox, inputBox, macroBox, countText
local WIDTH, HEIGHT, HEADER, PAD = 680, 720, 50, 16
local LEFT_W = 200
local RIGHT_X = PAD + LEFT_W + PAD
local RIGHT_W = WIDTH - RIGHT_X - PAD
local ROW_H = 30
local KIND_LABEL = {
    spell = tr("Zauber", "Spell"), item = tr("Gegenstand", "Item"), toy = tr("Spielzeug", "Toy"),
    mount = tr("Reittier", "Mount"), macro = tr("Makro", "Macro"), system = tr("System", "System"),
}
local draw

local function label(parent, role, color)
    local text = Menu.Text(parent, role, color)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function styleInput(box)
    if Menu.EditBox then return Menu.EditBox(box) end
    if Menu.Font then Menu.Font(box, "body", nil, C.text) end
    return box
end

local function button(parent, text, width, onClick)
    local b = Menu.Button(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
    b:SetSize(width, 24)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- Move and remove buttons. Forever: Blizzard's textures, larger and cropped to the glyph. Retail:
-- the Aurora plate of the close button with a drawn glyph (chevron or cross) in the theme colours.
local function iconButton(parent, texture, onClick, glyph)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(NATIVE and 26 or 22, NATIVE and 26 or 22)
    b:SetScript("OnClick", onClick)
    if not NATIVE and Menu.Glyph and Menu.Glyph(b, glyph) then return b end
    b:SetNormalTexture(texture)
    b:SetPushedTexture((texture:gsub("%-Up$", "-Down")))
    b:SetDisabledTexture(texture)
    local normal, pushed, disabled = b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture()
    if disabled then
        disabled:SetDesaturated(true)
        disabled:SetAlpha(.35)
    end
    for _, region in ipairs({normal, pushed, disabled}) do
        if region then region:SetTexCoord(.1, .9, .1, .9) end
    end
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    return b
end

local function move(index, delta)
    local entries = ring(selected).entries
    local target = index + delta
    if not entries[target] then return end
    entries[index], entries[target] = entries[target], entries[index]
    applyAll()
    draw()
end

local function remove(index)
    table.remove(ring(selected).entries, index)
    applyAll()
    draw()
end

local function addAndDraw(entry, failText)
    if not entry then
        NRF.Message(failText or tr("Nicht gefunden.", "Not found."))
        return
    end
    if add(selected, entry) then
        ClearCursor()
        draw()
    end
end

local function inset(x, y, width, bottom)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, bottom)
    frame:SetWidth(width)
    Menu.Inset(frame)
    return frame
end

function draw()
    if not panel or not panel:IsShown() then return end
    for slot = 1, SLOTS do
        local data = ring(slot)
        local b = slotButtons[slot]
        b.name:SetText(slot .. " · " .. data.name)
        b.key:SetText((bindingKey(slot) or tr("keine Taste", "no key")) .. " · " .. #data.entries)
        b.marker:SetShown(slot == selected)
    end
    local data = ring(selected)
    if not nameBox:HasFocus() then nameBox:SetText(data.name) end
    countText:SetText(#data.entries .. " / " .. MAX_ENTRIES)
    for index = 1, MAX_ENTRIES do
        local row, entry = rows[index], data.entries[index]
        if entry then
            local name, texture = describe(entry)
            row.icon:SetTexture(texture)
            row.name:SetText(name)
            row.kind:SetText(KIND_LABEL[entry.kind] or entry.kind)
            row.up:SetEnabled(index > 1)
            row.down:SetEnabled(index < #data.entries)
            row:Show()
        else
            row:Hide()
        end
    end
end

local function build()
    Menu = Project.AuroraMenu(NRF.Style)
    NATIVE = Project.client == "Forever"
    if NATIVE and Project.NativeMenu then Menu = Project.NativeMenu(NRF.Style) end
    C = Menu.Color
    panel = CreateFrame("Frame", "NoRushFlowRingEditor", UIParent)
    -- New frames start shown; hidden here so the first toggle opens the editor instead of closing it.
    panel:Hide()
    panel:SetSize(WIDTH, HEIGHT)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    Menu.Window(panel, HEADER)
    local title = Menu.Text(panel, "title")
    title:SetPoint("TOPLEFT", PAD, -12)
    title:SetText("NoRushFlow · " .. tr("Ringmenü", "Ring menu"))
    if NATIVE then
        title:SetFontObject(GameFontNormal)
        title:ClearAllPoints()
        title:SetPoint("TOP", panel, "TOP", 0, -5)
    end
    local subtitle = label(panel, "small", C.muted)
    subtitle:SetPoint("TOPLEFT", PAD, -34)
    subtitle:SetText(tr("Taste halten, Eintrag mit der Maus wählen, Taste loslassen.",
        "Hold the key, point at an entry, release the key."))
    local close = Menu.Close(CreateFrame("Button", nil, panel, "UIPanelCloseButton"))
    close:SetPoint("TOPRIGHT", NATIVE and 2 or -3, NATIVE and 1 or -3)
    close:SetScript("OnClick", function() panel:Hide() end)

    -- Ring list
    local top = HEADER + 34
    local list = inset(PAD, top, LEFT_W, 96)
    local listHeading = label(panel, "heading")
    listHeading:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 2, 8)
    listHeading:SetText(tr("Ringe", "Rings"))
    for slot = 1, SLOTS do
        local b = CreateFrame("Button", nil, list)
        b:SetPoint("TOPLEFT", 6, -6 - (slot - 1) * 44)
        b:SetPoint("TOPRIGHT", -6, -6 - (slot - 1) * 44)
        b:SetHeight(40)
        b:SetHighlightTexture(Menu.WHITE or "Interface\\Buttons\\WHITE8X8", "ADD")
        local highlight = b:GetHighlightTexture()
        if highlight then highlight:SetVertexColor(1, 1, 1, .08) end
        b.marker = b:CreateTexture(nil, "BACKGROUND")
        b.marker:SetAllPoints()
        b.marker:SetColorTexture(1, 1, 1, .1)
        b.name = label(b, "body")
        b.name:SetPoint("TOPLEFT", 8, -5)
        b.name:SetPoint("RIGHT", -8, 0)
        b.key = label(b, "small", C.muted)
        b.key:SetPoint("TOPLEFT", 8, -23)
        b.key:SetPoint("RIGHT", -8, 0)
        b:SetScript("OnClick", function()
            selected = slot
            nameBox:ClearFocus()
            nameBox:SetText(ring(slot).name)
            draw()
        end)
        slotButtons[slot] = b
    end

    -- Selected ring
    local nameLabel = label(panel, "heading")
    nameLabel:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 10))
    nameLabel:SetText(tr("Name", "Name"))
    nameBox = styleInput(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    nameBox:SetSize(220, 22)
    nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 14, 0)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(32)
    local function saveName(box)
        local text = box:GetText():match("^%s*(.-)%s*$")
        if text ~= "" then ring(selected).name = text end
        box:ClearFocus()
        applyAll()
        draw()
    end
    nameBox:SetScript("OnEnterPressed", saveName)
    nameBox:SetScript("OnEditFocusLost", function(box)
        local text = box:GetText():match("^%s*(.-)%s*$")
        if text ~= "" and text ~= ring(selected).name then saveName(box) end
    end)
    nameBox:SetScript("OnEscapePressed", function(box) box:ClearFocus(); draw() end)
    countText = label(panel, "small", C.muted)
    countText:SetJustifyH("RIGHT")
    countText:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD - 2, -(HEADER + 14))

    local entriesFrame = inset(RIGHT_X, top, RIGHT_W, HEIGHT - top - MAX_ENTRIES * ROW_H - 10)
    for index = 1, MAX_ENTRIES do
        local row = CreateFrame("Frame", nil, entriesFrame)
        row:SetPoint("TOPLEFT", 6, -4 - (index - 1) * ROW_H)
        row:SetPoint("TOPRIGHT", -6, -4 - (index - 1) * ROW_H)
        row:SetHeight(ROW_H)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT", 2, 0)
        row.icon:SetTexCoord(.07, .93, .07, .93)
        row.remove = iconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
            function() remove(index) end, "remove")
        row.remove:SetPoint("RIGHT", -2, 0)
        row.down = iconButton(row, "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up",
            function() move(index, 1) end, "down")
        row.down:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
        row.up = iconButton(row, "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up",
            function() move(index, -1) end, "up")
        row.up:SetPoint("RIGHT", row.down, "LEFT", -3, 0)
        row.kind = label(row, "small", C.muted)
        row.kind:SetJustifyH("RIGHT")
        row.kind:SetWidth(90)
        row.kind:SetPoint("RIGHT", row.up, "LEFT", -8, 0)
        row.name = label(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetPoint("RIGHT", row.kind, "LEFT", -8, 0)
        rows[index] = row
    end
    -- Dropping onto the list also adds the entry.
    entriesFrame:EnableMouse(true)
    local function receive() if GetCursorInfo() then addAndDraw(entryFromCursor(),
        tr("Dieser Eintrag wird nicht unterstützt.", "This entry is not supported.")) end end
    entriesFrame:SetScript("OnReceiveDrag", receive)
    entriesFrame:SetScript("OnMouseUp", receive)

    -- Add section
    local drop = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    drop:SetPoint("TOPLEFT", entriesFrame, "BOTTOMLEFT", 0, -10)
    drop:SetPoint("TOPRIGHT", entriesFrame, "BOTTOMRIGHT", -126, -10)
    drop:SetHeight(30)
    drop:SetText(tr("Eintrag hierher ziehen", "Drop an entry here"))
    drop:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(RETAIL and tr("Zauber, Gegenstand, Spielzeug, Reittier oder Makro",
                "Spell, item, toy, mount or macro")
            or tr("Zauber, Gegenstand oder Makro", "Spell, item or macro"), 1, 1, 1)
        GameTooltip:Show()
    end)
    drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
    drop:SetScript("OnReceiveDrag", receive)
    drop:SetScript("OnClick", receive)

    -- Game windows such as the spellbook or the group finder.
    local systemButton = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    systemButton:SetSize(120, 30)
    systemButton:SetPoint("LEFT", drop, "RIGHT", 6, 0)
    systemButton:SetText("+ " .. KIND_LABEL.system)
    local picker = CreateFrame("Frame", nil, panel)
    picker:SetFrameStrata("FULLSCREEN_DIALOG")
    picker:EnableMouse(true)
    Menu.Inset(picker)
    picker:Hide()
    local available = {}
    for _, info in ipairs(SYSTEM) do
        -- Forever: only the buttons its micro menu shows (game rules hide some, such as housing).
        local frame = info.button and resolve(info.button)
        local shown = RETAIL or type(frame) ~= "table" or not frame.IsShown or frame:IsShown()
        if systemAvailable(info) and shown then available[#available + 1] = info end
    end
    local columns, pickW, pickH = 2, 190, 28
    local pickRows = math.ceil(#available / columns)
    picker:SetSize(columns * pickW + 16, pickRows * pickH + 16)
    picker:SetPoint("BOTTOMRIGHT", systemButton, "TOPRIGHT", 0, 4)
    for index, info in ipairs(available) do
        local entryButton = CreateFrame("Button", nil, picker)
        entryButton:SetSize(pickW - 4, pickH - 2)
        local column, rowIndex = (index - 1) % columns, math.floor((index - 1) / columns)
        entryButton:SetPoint("TOPLEFT", 8 + column * pickW, -8 - rowIndex * pickH)
        entryButton:SetHighlightTexture("Interface\\Buttons\\WHITE8X8", "ADD")
        local highlight = entryButton:GetHighlightTexture()
        if highlight then highlight:SetVertexColor(1, 1, 1, .12) end
        local icon = entryButton:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22)
        icon:SetPoint("LEFT", 2, 0)
        icon:SetTexture(info.icon)
        icon:SetTexCoord(.07, .93, .07, .93)
        local text = label(entryButton, "body")
        text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
        text:SetPoint("RIGHT", -4, 0)
        text:SetText(info.name)
        entryButton:SetScript("OnClick", function()
            picker:Hide()
            addAndDraw({kind = "system", id = info.id})
        end)
    end
    systemButton:SetScript("OnClick", function() picker:SetShown(not picker:IsShown()) end)
    panel:HookScript("OnHide", function() picker:Hide() end)

    local byName = label(panel, "small", C.muted)
    byName:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 2, -12)
    byName:SetText(tr("Name oder ID", "Name or ID"))
    inputBox = styleInput(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    inputBox:SetSize(RIGHT_W - 8, 22)
    inputBox:SetPoint("TOPLEFT", byName, "BOTTOMLEFT", 4, -4)
    inputBox:SetAutoFocus(false)
    inputBox:SetScript("OnEscapePressed", inputBox.ClearFocus)
    inputBox:SetScript("OnEnterPressed", inputBox.ClearFocus)
    local kinds = RETAIL and {"spell", "item", "toy", "mount", "macro"} or {"spell", "item", "macro"}
    local perRow = 3
    local width = math.floor((RIGHT_W - (perRow - 1) * 6) / perRow)
    local previous, rowStart
    for position, kind in ipairs(kinds) do
        local b = button(panel, "+ " .. KIND_LABEL[kind], width, function()
            addAndDraw(entryFromText(kind, inputBox:GetText()))
            inputBox:SetText("")
            inputBox:ClearFocus()
        end)
        if position == 1 then
            b:SetPoint("TOPLEFT", inputBox, "BOTTOMLEFT", -4, -6)
            rowStart = b
        elseif (position - 1) % perRow == 0 then
            b:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -6)
            rowStart = b
        else
            b:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        end
        if kind == "mount" then
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(tr("Leeres Feld: zufälliges Lieblingsreittier",
                    "Empty field: random favorite mount"), 1, 1, 1)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        previous = b
    end
    -- A removed teleport entry comes back here; the system list only offers it once the house is known,
    -- so it can be added before that and appears on the ring as soon as the game has sent the house.
    if RETAIL then
        local housing = button(panel, "+ Housing", width, function()
            if not house and C_Housing then call(C_Housing.GetPlayerOwnedHouses) end
            addAndDraw({kind = "system", id = "housetele"})
        end)
        housing:SetPoint("LEFT", previous, "RIGHT", 6, 0)
    end

    -- Footer: own macro text and binding hint
    local macroLabel = label(panel, "small", C.muted)
    macroLabel:SetPoint("BOTTOMLEFT", PAD + 2, 70)
    macroLabel:SetText(tr("Eigener Makrotext (eine Zeile, mehrere Befehle mit \\n trennen)",
        "Own macro text (one line, separate commands with \\n)"))
    macroBox = styleInput(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    macroBox:SetHeight(22)
    macroBox:SetPoint("TOPLEFT", macroLabel, "BOTTOMLEFT", 4, -4)
    macroBox:SetPoint("RIGHT", panel, "RIGHT", -PAD - 150, 0)
    macroBox:SetAutoFocus(false)
    macroBox:SetMaxLetters(255)
    macroBox:SetScript("OnEscapePressed", macroBox.ClearFocus)
    local addMacro = button(panel, "+ " .. tr("Makrotext", "Macro text"), 140, function()
        local text = macroBox:GetText():gsub("\\n", "\n"):match("^%s*(.-)%s*$")
        if text == "" then return end
        addAndDraw({kind = "macro", text = text, label = text:match("^[^\n]*")})
        macroBox:SetText("")
        macroBox:ClearFocus()
    end)
    addMacro:SetPoint("LEFT", macroBox, "RIGHT", 10, 0)
    macroBox:SetScript("OnEnterPressed", function() addMacro:Click() end)
    local hint = label(panel, "small", C.muted)
    hint:SetPoint("BOTTOMLEFT", PAD + 2, 18)
    hint:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
    hint:SetWordWrap(true)
    hint:SetText(tr("Tasten: Optionen › Tastaturbelegung › NoRushFlow › Ringmenü.",
        "Keys: Options › Keybindings › NoRushFlow › Ring menu."))

    panel:SetScript("OnShow", draw)
    panel:RegisterEvent("UPDATE_BINDINGS")
    panel:SetScript("OnEvent", draw)
    tinsert(UISpecialFrames, "NoRushFlowRingEditor")
end

local function toggleEditor()
    if not panel then build() end
    panel:SetShown(not panel:IsShown())
    draw()
end

-- Start -----------------------------------------------------------------------------------------

-- Takes the list from PLAYER_HOUSE_LIST_UPDATED and keeps the plot that matches the player's
-- faction (a neighborhood belongs to one faction). Returns true if the known house changed.
function NRF.RingHouse(list)
    local found
    if type(list) == "table" then
        local entries = list.houseGUID and {list} or list
        for _, entry in ipairs(entries) do
            if type(entry) == "table" and entry.houseGUID and entry.neighborhoodGUID and entry.plotID then
                local match = true
                if C_Housing and C_Housing.DoesFactionMatchNeighborhood then
                    match = call(C_Housing.DoesFactionMatchNeighborhood, entry.neighborhoodGUID) ~= false
                end
                if match then found = entry break end
            end
        end
    end
    local changed = (found and found.houseGUID) ~= (house and house.houseGUID)
    house = found and {houseGUID = found.houseGUID, neighborhoodGUID = found.neighborhoodGUID, plotID = found.plotID}
    return changed
end

function NRF.LoadRings()
    NRF.db.rings = type(NRF.db.rings) == "table" and NRF.db.rings or {}
    db = NRF.db.rings
    db.list = type(db.list) == "table" and db.list or {}
    for slot = 1, SLOTS do ring(slot) end
    createButtons()
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("SPELLS_CHANGED")
    if RETAIL then
        -- Teleport or return depends on where the player is.
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        -- Housing exists only on Retail; the event is registered only if this client knows it.
        local valid = not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid("PLAYER_HOUSE_LIST_UPDATED")
        if valid and C_Housing and C_Housing.GetPlayerOwnedHouses then
            events:RegisterEvent("PLAYER_HOUSE_LIST_UPDATED")
        end
    end
    events:SetScript("OnEvent", function(_, event, houses)
        if event == "PLAYER_HOUSE_LIST_UPDATED" then
            if not NRF.RingHouse(houses) then return end
        elseif event == "PLAYER_REGEN_ENABLED" and not pending then
            return
        end
        applyAll()
    end)
    applyAll()
    if RETAIL and C_Housing and C_Housing.GetPlayerOwnedHouses then call(C_Housing.GetPlayerOwnedHouses) end
    SLASH_NRFRING1 = "/nrfring"
    SlashCmdList.NRFRING = function()
        if InCombatLockdown() then
            NRF.Message(tr("Bitte das Kampfende abwarten.", "Please wait until combat ends."))
            return
        end
        toggleEditor()
    end
end
end)
