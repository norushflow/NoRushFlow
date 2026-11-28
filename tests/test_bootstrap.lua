local function run(interface, opts)
    opts = opts or {}
    local frames, deferred, namespaces = {}, {}, {}
    local env = setmetatable({
        GetBuildInfo = function() return nil, nil, nil, interface end,
        GetLocale = function() return "enUS" end,
        print = function() end,
        C_AddOns = {
            IsAddOnLoaded = function(name) return (opts.active or {})[name] == true end,
            GetAddOnMetadata = function() return "0.1.0" end,
        },
        C_Timer = { After = function(_, callback) deferred[#deferred + 1] = callback end },
        InCombatLockdown = function() return false end,
        SlashCmdList = {},
        WOW_PROJECT_MAINLINE = 1,
        WOW_PROJECT_ID = opts.project or 1,
    }, { __index = _G })
    env._G = env
    function env.CreateFrame()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:SetScript(_, handler) self.handler = handler end
        function frame:GetScript() return self.handler end
        function frame:RegisterUnitEvent(event) self.events[event] = true end
        frames[#frames + 1] = frame
        return frame
    end
    local function fire(event, ...)
        for i = 1, #frames do
            local frame = frames[i]
            if frame.events[event] then frame.handler(frame, event, ...) end
        end
    end

    local nrf = {}
    for line in io.lines("NoRushFlow.toc") do
        if line:match("%.lua$") then
            local file = line:gsub("\\", "/")
            local chunk
            if setfenv then
                chunk = setfenv(assert(loadfile(file)), env)
            else
                chunk = assert(loadfile(file, "t", env))
            end
            chunk("NoRushFlow", nrf)
            if file == "Bootstrap.lua" then
                local register = nrf.Register
                nrf.Register = function(flavor, component, loader)
                    register(flavor, component, function(...)
                        local _, namespace = ...
                        loader(...)
                        namespaces[component] = namespace
                    end)
                end
            end
        end
    end

    -- WoW exposes the disk-backed variables when ADDON_LOADED fires.
    local storage = opts.storage or {}
    for key, value in pairs(storage) do env[key] = value end
    local profile = interface == 16001 and "Forever" or "Retail"
    local db = env.NoRushFlowDB or {}
    db[profile] = db[profile] or {}
    if not opts.legacyBuddy then
        db[profile].buddy = db[profile].buddy or { enabled = {
            characters = false, delves = false, omnium = false, transmog = false,
            meters = false, bars = false, mail = false, consumables = false,
        } }
    end
    env.NoRushFlowDB = db
    fire("ADDON_LOADED", "AnotherAddon")
    assert(not namespaces.Buddy and not namespaces.UI)
    fire("ADDON_LOADED", "NoRushFlow")
    return env, namespaces, fire, deferred, nrf
end

local retail, retailNS, _, _, project = run(120105)
assert(retailNS.Buddy.LoadDelves and retailNS.Buddy.LoadOmnium)
assert(not retailNS.Buddy.InitializeRotation)
assert(retail.SLASH_AZEROTHBUDDY1 == "/ab" and not retail.SLASH_FOREVERBUDDY1)
assert(retailNS.UI.InstallEquipment and retailNS.UI.Style.Color.gold[2] == .94)
local menu = project.AuroraMenu(retailNS.UI.Style)
assert(menu.Color.gold[2] == 217/255 and retailNS.UI.Style.Color.gold[2] == .94)
assert(retailNS.UI.VERSION == "0.1.0")

local forever, foreverNS = run(16001, { project = 18 })
assert(foreverNS.Buddy.LoadConsumables and foreverNS.Buddy.InitializeRotation)
assert(forever.SLASH_FOREVERBUDDY1 == "/fb" and not forever.SLASH_AZEROTHBUDDY1)
assert(foreverNS.UI.ActionStorage and foreverNS.UI.InstallEquipment)
assert(retailNS.UI.Style.Color.gold[2] ~= foreverNS.UI.Style.Color.gold[2])
local rotationStarts = 0
-- An active old UI suppresses its replacement, including its event listeners.
local _, isolated, login = run(16001, { active = { Foreverbuddyui = true } })
isolated.Buddy.InitializeRotation = function() rotationStarts = rotationStarts + 1 end
isolated.Buddy.InitializeGatherHighlight = nil
isolated.Buddy.CreateMinimap = function() end
login("PLAYER_LOGIN")
assert(rotationStarts == 1 and not isolated.UI)

local oldPosition = { x = 14, y = 15 }
local legacyChar = { actions = { slots = { [1] = { action = "spell", value = 5 } } } }
local oldUI = { positions = { player = oldPosition }, enabled = false }
local saved, skipped = run(16001, {
    active = { Foreverbuddy = true, Foreverbuddyui = true },
    legacyBuddy = true,
    storage = {
        ForeverbuddyDB = { mail = { recipient = "Valid" }, enabled = { mail = false } },
        ForeverbuddyCharDB = { rotations = { { key = "BuddyRot3" } } },
        ForeverbuddyuiDB = oldUI,
        ForeverbuddyuiCharDB = legacyChar,
        NoRushFlowDB = { Retail = { ui = { positions = { player = { x = 100 } } } } },
    },
})
assert(not skipped.Buddy and not skipped.UI)
local db, char = saved.NoRushFlowDB, saved.NoRushFlowCharDB
assert(db.Retail.ui.positions.player.x == 100)
assert(db.Forever.ui.positions.player.x == oldPosition.x and db.Forever.ui.positions.player ~= oldPosition)
assert(db.Forever.ui.enabled == false and db.Forever.buddy.enabled.mail == false)
assert(db.Forever.buddy.mail.recipient == "Valid")
assert(char.Forever.ui.actions.slots[1].value == 5 and char.Forever.ui.actions ~= legacyChar.actions)
assert(char.Forever.buddy.rotations[1].key == "BuddyRot3")

local fallback, _, fallbackEvent, fallbackTimers = run(120105, {
    active = { AzerothBuddy = true, AzerothBuddyUI = true },
    storage = { ScreenshotUIDB = { enabled = false, positions = { target = { x = 55 } } } },
})
assert(fallback.NoRushFlowDB.Retail.ui.positions.target.x == 55)
fallback.AzerothBuddyUICharDB = { welcomeVersion = "1.1.9" }
fallbackEvent("PLAYER_LOGIN")
for _, callback in ipairs(fallbackTimers) do callback() end
assert(fallback.NoRushFlowCharDB.Retail.ui.welcomeVersion == "0.1.0")

local standaloneData = { rotations = { { key = "BuddyRot5" } }, rotationSerial = 5 }
local rotated, disabled, dispatch = run(16001, {
    active = { BuddyRotation = true },
    storage = {
        NoRushFlowDB = { Forever = { ui = { enabled = false } } },
        NoRushFlowCharDB = char,
        BuddyRotationCharDB = standaloneData,
    },
})
assert(#standaloneData.rotations == 2 and standaloneData.rotations[2].key == "BuddyRot3")
assert(not disabled.UI and rotated.SLASH_FOREVERBUDDYUI1 == "/fbui")
disabled.Buddy.InitializeRotation = function() error("Standalone must own rotation") end
disabled.Buddy.InitializeGatherHighlight = nil
disabled.Buddy.CreateMinimap = function() end
dispatch("PLAYER_LOGIN")
standaloneData.rotationSerial = 6
table.remove(standaloneData.rotations, 2)
dispatch("PLAYER_LOGOUT")
assert(char.Forever.buddy.rotationSerial == 6 and #char.Forever.buddy.rotations == 1)
assert(char.Forever.buddy.rotations ~= standaloneData.rotations)
assert(rotated.NoRushFlowDB.Forever.ui.enabled == false)
rotated.SlashCmdList.FOREVERBUDDYUI("off")
assert(not disabled.UI)

local _, unsupported = run(11508)
assert(not unsupported.UI and not unsupported.Buddy)
print("NoRushFlow: Retail / Forever, UI off, legacy and standalone ownership, SavedVariables pass.")
