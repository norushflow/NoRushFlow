-- Aurora Kompakt: settings model (additive, reversible), colours, fonts, command and skin robustness.
local addon = {}
local function load(path, env, ...)
    local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
    return chunk(...)
end

-- Model -----------------------------------------------------------------------------------------
load("Retail/Modules/Kompakt/Model.lua", setmetatable({}, {__index = _G}), "NoRushFlow", addon)
local Model = assert(addon.KompaktModel)

local ui = {enabled = true, auroraVariant = "dark", blizzardSkin = true, positions = {player = {x = 1, y = 2}},
    groupFrames = false}
local before = {}
for key, value in pairs(ui) do before[key] = value end
assert(not Model.IsEnabled(ui) and not Model.IsEnabled(nil) and not Model.IsEnabled({kompakt = "x"}))
assert(Model.SetEnabled(ui, true) == true and Model.IsEnabled(ui))
assert(ui.kompakt.version == Model.SETTINGS_VERSION)
-- Switching on and off again leaves every other key exactly as it was.
Model.SetEnabled(ui, false)
assert(not Model.IsEnabled(ui))
for key, value in pairs(before) do assert(ui[key] == value, "changed: " .. key) end
for key in pairs(ui) do assert(before[key] ~= nil or key == "kompakt", "new key: " .. key) end
assert(Model.SetEnabled(nil, true) == false)

-- Font size: default, clamp, rounding, derived sizes.
assert(Model.FontSize(nil) == 16 and Model.FontSize({}) == 16 and Model.FontSize({kompakt = {fontSize = "x"}}) == 16)
assert(Model.SetFontSize(ui, 3) == 10 and Model.SetFontSize(ui, 99) == 20 and Model.SetFontSize(ui, "13.4") == 13)
assert(Model.SetFontSize(ui, "abc") == nil and Model.FontSize(ui) == 13)
assert(Model.Size(ui, "name") == 13 and Model.Size(ui, "group") == 10 and Model.Size(ui, "cooldown") == 13)
assert(Model.Size(ui, "unknown") == 13)
ui.kompakt = nil

-- Layout builder: derives "Aurora Kompakt" from both shipped layout strings and changes only what the rules say.
local source = assert(io.open("Retail/Modules/Setup/EditLayout.lua")):read("*a")
for _, name in ipairs({"layoutString", "layoutString16x9"}) do
    local template = assert(source:match("local " .. name .. " = %[=%[(.-)%]=%]"), name)
    local built, reason = Model.KompaktLayout(template)
    assert(built, reason)
    local old, new = Model.ParseLayout(template), Model.ParseLayout(built)
    assert(#old.entries == #new.entries and old.version == new.version)
    local touched = {}
    for _, rule in ipairs(Model.Rules) do touched[rule[1] .. "/" .. rule[2]] = rule end
    local changed = 0
    for index, entry in ipairs(old.entries) do
        local rule = touched[entry[1] .. "/" .. entry[2]]
        local different = false
        for field = 1, 10 do
            if entry[field] ~= new.entries[index][field] then different = true end
        end
        if rule then
            changed = changed + 1
            if rule.anchor then
                local result = new.entries[index]
                assert(tonumber(result[4]) == rule.anchor[1] and tonumber(result[5]) == rule.anchor[2]
                    and result[6] == rule.anchor[3] and tonumber(result[7]) == rule.anchor[4]
                    and tonumber(result[8]) == rule.anchor[5], "anchor of " .. entry[1] .. "/" .. entry[2])
            end
            for id, value in pairs(rule.settings or {}) do
                assert(Model.GetSetting(new.entries[index], id) == value)
            end
        else
            assert(not different, "untouched record changed: " .. entry[1] .. "/" .. entry[2])
        end
    end
    assert(changed == #Model.Rules, "every rule found its record")
    -- The result is a valid layout of its own and building twice gives the same text.
    assert(Model.KompaktLayout(template) == built)
    assert(Model.ParseLayout(built) and not Model.KompaktLayout("nonsense"))
    -- Other settings of a changed bar stay (here: orientation, rows, icon size, padding).
    for _, id in ipairs({0, 1, 3, 4}) do
        local before = Model.GetSetting(old.entries[1], id)
        assert(before ~= nil and Model.GetSetting(new.entries[1], id) == before, "setting " .. id)
    end
end
-- The ultrawide layout equals the one adjusted by hand in Edit Mode (export of the current game, header
-- "5 0 51"): every record of that export is reproduced by the rules, only the obsolete system 26 of the
-- shipped string is not in the export.
do
    local export = assert(io.open("tests/data/kompakt-layout-edit-mode.txt")):read("*a"):gsub("%s+$", "")
    local tokens = {}
    for token in export:gmatch("%S+") do tokens[#tokens + 1] = token end
    assert(tokens[1] == "5" and tokens[3] == "51" and (#tokens - 3) % 10 == 0)
    local template = source:match("local layoutString = %[=%[(.-)%]=%]")
    local built = assert(Model.KompaktLayout(template, "ultrawide"))
    local made = {}
    for _, entry in ipairs(Model.ParseLayout(built).entries) do made[entry[1] .. "/" .. entry[2]] = entry end
    local compared = 0
    for slot = 0, 50 do
        local first = 4 + slot * 10
        local key = tokens[first] .. "/" .. tokens[first + 1]
        local ours = made[key]
        assert(ours, "record " .. key)
        for field = 1, 10 do
            local expected = tokens[first + field - 1]
            -- Only difference left: one option of the third cooldown viewer (not part of this preset, and its
            -- settings do not follow the simple key/value pairs of Model.SetSetting), so it keeps the shipped value.
            if key == "20/2" and field == 10 then expected = ours[field] end
            assert(ours[field] == expected, key .. " field " .. field .. ": " .. tostring(ours[field])
                .. " vs " .. tostring(expected))
        end
        compared = compared + 1
    end
    assert(compared == 51)
    -- Other screens: the same places as edge anchors (no offsets from the centre of an ultrawide).
    local plain = Model.ParseLayout(assert(Model.KompaktLayout(source:match("local layoutString16x9 = %[=%[(.-)%]=%]"))))
    for _, entry in ipairs(plain.entries) do
        if entry[1] == "13" then assert(entry[4] == "8" and entry[7] == "0.0" and entry[8] == "2.0") end
        if entry[1] == "12" then assert(entry[4] == "2" and entry[7] == "0.0") end
        if entry[1] == "11" then assert(entry[3] == "0" and entry[4] == "5" and entry[7] == "-420.0", "tooltip place on other screens") end
    end
end
-- Blizzard only rescales right action bars that are in their default position (to the space between minimap
-- and micro menu, which is empty in this layout): none of the right bars, the minimap and the micro menu
-- may be flagged as default, on any screen.
for _, name in ipairs({"layoutString", "layoutString16x9"}) do
    for _, kind in ipairs({"ultrawide", "16x9", nil}) do
        local built = assert(Model.KompaktLayout(source:match("local " .. name .. " = %[=%[(.-)%]=%]"), kind))
        for _, entry in ipairs(Model.ParseLayout(built).entries) do
            local key = entry[1] .. "/" .. entry[2]
            if key == "0/3" or key == "0/4" or key == "2/-1" or key == "13/-1" then
                assert(entry[3] == "0", "not default: " .. key)
            end
        end
    end
end
-- A template that lacks a record never gives a half-moved layout.
do
    local template = source:match("local layoutString16x9 = %[=%[(.-)%]=%]")
    local parsed = Model.ParseLayout(template)
    for index, entry in ipairs(parsed.entries) do
        if entry[1] == "13" then table.remove(parsed.entries, index); break end
    end
    local broken = Model.KompaktLayout(Model.FormatLayout(parsed))
    assert(broken == nil, "missing record is refused")
end
assert(Model.Previous(nil) == nil and Model.Previous({}) == nil)
Model.SetPrevious(ui, "Modern")
assert(Model.Previous(ui) == "Modern" and ui.kompakt.previousLayout == "Modern")
ui.kompakt = nil
assert(Model.UnitHeight(16) == Model.RowHeight(16) + 3 + Model.BAR_HEIGHT + 1 + Model.POWER_HEIGHT)

-- Fonts: Fira for Latin and Cyrillic, game font for Korean and Chinese.
assert(Model.UsesFira("roman") and Model.UsesFira("russian"))
assert(not Model.UsesFira("korean") and not Model.UsesFira("simplifiedchinese") and not Model.UsesFira("traditionalchinese"))
assert(Model.AlphabetFor("deDE") == "roman" and Model.AlphabetFor("enGB") == "roman" and Model.AlphabetFor("ruRU") == "russian")
assert(Model.AlphabetFor("koKR") == "korean" and Model.AlphabetFor("zhCN") == "simplifiedchinese"
    and Model.AlphabetFor("zhTW") == "traditionalchinese")
assert(#Model.ALPHABETS == 5)

-- Palette: every accent, rim and text colour is the one of Aurora Gold, also without the skin.
load("Shared/Aurora.lua", setmetatable({}, {__index = _G}), "NoRushFlow", addon)
local gold = addon.AuroraColors("gold")
local function same(a, b) for i = 1, 4 do assert(math.abs(a[i] - b[i]) < 1e-9) end end
local plain, tinted = Model.Palette(nil), Model.Palette(gold)
for _, pal in ipairs({plain, tinted}) do
    same(pal.accent, gold.mint); same(pal.violet, gold.mint); same(pal.channel, gold.info)
    same(pal.empower, gold.amber); same(pal.rim, gold.rim); same(pal.ink, gold.ink); same(pal.muted, gold.muted)
end
assert(gold.mint[1] == 1 and gold.mint[2] == .70 and gold.mint[3] == 0, "Aurora Gold accent")
local red = Model.Palette({mint = {1, 0, 0, 1}, info = {0, 1, 0, 1}, amber = {0, 0, 1, 1}})
assert(red.accent[1] == 1 and red.channel[2] == 1 and red.empower[3] == 1)
for _, key in ipairs({"plate", "bodyFill", "track", "rim", "rimHarm", "ink", "muted", "accent", "violet", "channel", "empower",
    "hostile", "pet", "spark"}) do
    assert(#plain[key] == 4, key)
end
tinted.accent[1] = 0
assert(Model.Palette({mint = {1, 0, 0, 1}}).accent[1] == 1, "palette copies the aurora colours")
local gold2 = Model.Palette(gold)
gold2.accent[1] = 0
assert(gold.mint[1] == 1, "palette is a copy")

-- Core: switch, command, fonts ---------------------------------------------------------------------
local function stub()
    local object
    object = setmetatable({}, {__index = function(_, key)
        if key == "GetFont" then return function() return "Fonts\\x.ttf", 12, "" end end
        if key == "IsShown" then return function() return false end end
        return function(self, ...) return self end
    end})
    return object
end
local function run(locale, options)
    options = options or {}
    local reloads, messages, families, updates = 0, {}, {}, {}
    local env = setmetatable({
        GetLocale = function() return locale end,
        ReloadUI = function() reloads = reloads + 1 end,
        CreateFont = function() return {SetFont = function() return not options.noFira end} end,
        CreateFontFamily = not options.noFamily and function(name, members) families[name] = members; return stub() end or nil,
        GameFontNormal = {GetFontObjectForAlphabet = function(_, alphabet)
            return {GetFont = function() return "Fonts\\" .. alphabet .. ".ttf", 12, "" end}
        end},
        CreateFrame = function()
            local frame = stub()
            frame.SetScript = function(self, kind, fn)
                if kind == "OnUpdate" then updates[#updates + 1] = fn end
                return self
            end
            return frame
        end,
        Minimap = options.minimap, MultiBarRight = options.bar4,
        PlayerCastingBarFrame = options.cast, ExpansionLandingPageMinimapButton = options.orb,
        hooksecurefunc = function(object, method, after)
            local original = object[method]
            object[method] = function(self, ...) original(self, ...); after(self, ...) end
        end,
        C_Timer = {After = function(_, fn) options.timers = options.timers or {}; options.timers[#options.timers + 1] = fn end},
        StaticPopupDialogs = {}, StaticPopup_Show = function() end,
        InCombatLockdown = function() return options.combat == true end,
    }, {__index = _G})
    env._G = env -- the code under test looks frames up by name
    for key, value in pairs(options.globals or {}) do env[key] = value end
    local registered = {}
    local nrf = setmetatable({Register = function(_, component, fn) registered[#registered + 1] = fn end,
        Inline = function(_, english) return english end}, {__index = addon})
    nrf.Inline = function(german, english) return english end
    nrf.KompaktModel = Model
    nrf.AuroraMenu = nil
    for _, path in ipairs({"Retail/Modules/Kompakt/Core.lua", "Retail/Modules/Kompakt/Skin.lua"}) do
        load(path, env, "NoRushFlow", nrf)
    end
    local account = {ui = options.ui or {}}
    local fonts = {}
    local calls = {specs = {}, selected = {}, completed = 0}
    local layoutText = not options.noTemplate and assert(io.open("Retail/Modules/Setup/EditLayout.lua")):read("*a")
        :match("local layoutString16x9 = %[=%[(.-)%]=%]") or nil
    local UI = {
        GetEditLayoutTemplate = function() return layoutText end,
        EnableEditLayout = function(spec)
            calls.specs[#calls.specs + 1] = spec
            if options.enableFails then return false end
            if options.previous and spec.remember then spec.remember(options.previous) end
            return true
        end,
        CompleteEditLayoutSetup = function(done) calls.completed = calls.completed + 1; done() end,
        ActiveEditLayoutName = function() return options.activeLayout end,
        SelectEditLayout = function(name) calls.selected[#calls.selected + 1] = name; return true end,
        GetCharacterSettings = function() return calls.character end,
        Style = {Font = function(region) region.styleFallback = true; return region end, Border = function() return {} end,
        WHITE = "white", SetFontFile = function(path) fonts[#fonts + 1] = path end,
        Color = {background = {.075, .075, .075, .94}, border = {.32, .32, .32, .85}, gold = {.94, .94, .94, 1}}}, Public = function() return true end, Message = function(text) messages[#messages + 1] = text end,
        Foreign = function(frame, action) return pcall(action, frame) end}
    for _, fn in ipairs(registered) do fn("NoRushFlow", UI, {account = account, character = {}}) end
    calls.character = {}
    return UI, account.ui, {calls = calls, fonts = fonts, reloads = function() return reloads end, messages = messages, families = families, nrf = nrf, popups = env.StaticPopupDialogs, updates = updates, env = env}
end

local UI, saved, probe = run("deDE", {previous = "Modern"})
local K = UI.Kompakt
assert(K and not K.active and K.ApplySkin == nil, "inactive: no skin installed")
assert(#probe.fonts == 0 and UI.Style.Color.background[1] == .075 and UI.Style.Color.border[1] == .32, "inactive: look untouched")
-- On: a new layout of its own is created from the shipped one, the previous layout is remembered, then reload.
K.Command("on")
local spec = probe.calls.specs[1]
assert(spec and spec.name == "Aurora Kompakt" and spec.match("Aurora Kompakt") and not spec.match("NoRushFlow")
    and not spec.match("Modern"), "own layout only")
assert(spec.template() and spec.template() == Model.KompaktLayout(UI.GetEditLayoutTemplate()))
assert(saved.kompakt and saved.kompakt.enabled == true and saved.kompakt.previousLayout == "Modern"
    and probe.calls.completed == 1)
-- No reload from the timer path (blocked by the client): only the button of the follow-up dialog reloads.
assert(probe.reloads() == 0, "no automatic reload after the layout change")
local ready = probe.popups.NORUSHFLOW_KOMPAKT_RELOAD
assert(ready and ready.OnAccept and ready.button2)
ready.OnAccept()
assert(probe.reloads() == 1)
-- Off: the layout that was active before is selected again.
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true, previousLayout = "Modern"}}, activeLayout = "Aurora Kompakt"})
UI.Kompakt.Command("off")
assert(saved.kompakt.enabled == false and probe.reloads() == 0 and probe.calls.selected[1] == "Modern"
    and #probe.calls.specs == 0, "off goes back, creates nothing")
probe.popups.NORUSHFLOW_KOMPAKT_RELOAD.OnAccept()
assert(probe.reloads() == 1)
assert(probe.calls.character.usesLayout == false)
-- Off while another layout is active (the player changed it): that choice is left alone.
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true, previousLayout = "Modern"}}, activeLayout = "Eigenes"})
UI.Kompakt.Command("off")
assert(saved.kompakt.enabled == false and #probe.calls.selected == 0 and probe.reloads() == 0)
-- Combat: nothing changes. A layout that cannot be created: the switch stays off, no reload.
UI, saved, probe = run("deDE", {combat = true})
local failedCalls = 0
UI.Kompakt.Apply(true, function() failedCalls = failedCalls + 1 end)
assert(failedCalls == 1 and saved.kompakt == nil and probe.reloads() == 0 and #probe.calls.specs == 0)
UI, saved, probe = run("deDE", {enableFails = true})
UI.Kompakt.Apply(true, function() failedCalls = failedCalls + 1 end)
assert(failedCalls == 2 and (saved.kompakt == nil or not saved.kompakt.enabled) and probe.reloads() == 0)
-- Unknown screen: the preset still loads, without a layout of its own.
UI, saved, probe = run("deDE", {noTemplate = true})
UI.Kompakt.Apply(true)
assert(saved.kompakt.enabled == true and probe.reloads() == 0 and #probe.calls.specs == 0)
probe.popups.NORUSHFLOW_KOMPAKT_RELOAD.OnAccept()
assert(probe.reloads() == 1)
-- The confirmation: accept applies, cancel restores the box and changes nothing.
UI, saved, probe = run("deDE")
local cancelled = 0
UI.Kompakt.Switch(true, function() cancelled = cancelled + 1 end)
local dialog = probe.popups.NORUSHFLOW_KOMPAKT
assert(dialog and dialog.OnAccept and dialog.OnCancel and dialog.button2)
dialog.OnCancel()
assert(cancelled == 1 and saved.kompakt == nil and probe.reloads() == 0)
dialog.OnAccept()
assert(saved.kompakt.enabled == true and probe.reloads() == 0 and cancelled == 1)
probe.popups.NORUSHFLOW_KOMPAKT_RELOAD.OnAccept()
assert(probe.reloads() == 1)
-- Off from the confirmation click reloads directly (the click is the allowed moment).
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}})
UI.Kompakt.Switch(false)
probe.popups.NORUSHFLOW_KOMPAKT.OnAccept()
assert(saved.kompakt.enabled == false and probe.reloads() == 1)
UI, saved, probe = run("deDE")
UI.Kompakt.Switch(true)
probe.popups.NORUSHFLOW_KOMPAKT.OnAccept()
probe.popups.NORUSHFLOW_KOMPAKT_RELOAD.OnAccept()
assert(probe.nrf.KompaktSwitch == UI.Kompakt.Switch)
K = UI.Kompakt
K.Command("font 16")
assert(saved.kompakt.fontSize == 16 and probe.reloads() == 1, "font size applies after /reload, no reload by itself")
K.Command("schrift 12")
assert(saved.kompakt.fontSize == 12)
local count = #probe.messages
K.Command("status")
K.Command("unsinn")
assert(#probe.messages == count + 2)

-- Look choice of the setup window (Aurora / Aurora Kompakt / Gold): one truth with the preset switch.
assert(table.concat(Model.LOOKS, ",") == "aurora,kompakt,gold")
assert(Model.Look({}) == "aurora" and Model.Look({auroraVariant = "aurora"}) == "aurora")
assert(Model.Look({auroraVariant = "dark"}) == "aurora", "a removed variant shows as the nearest look")
assert(Model.Look({auroraVariant = "unbekannt"}) == "aurora" and Model.Look(nil) == "aurora")
assert(Model.Look({auroraVariant = "gold"}) == "gold")
assert(Model.Look({auroraVariant = "gold", kompakt = {enabled = true}}) == "kompakt")
assert(Model.Look({auroraVariant = "dark", kompakt = {enabled = false}}) == "aurora")
assert(Model.VariantFor("gold") == "gold" and Model.VariantFor("aurora") == "aurora" and Model.VariantFor("kompakt") == nil)
-- To Kompakt: confirmation, own layout, the colour variant key is left as saved.
UI, saved, probe = run("deDE", {ui = {auroraVariant = "dark", positions = {a = 1}}})
assert(UI.Kompakt.ChooseLook("kompakt") == nil)
probe.popups.NORUSHFLOW_KOMPAKT.OnAccept()
assert(saved.kompakt.enabled == true and saved.auroraVariant == "dark" and saved.positions.a == 1
    and Model.Look(saved) == "kompakt" and #probe.calls.specs == 1)
assert(probe.nrf.KompaktChooseLook == UI.Kompakt.ChooseLook)
-- Already Kompakt: nothing happens.
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}})
assert(UI.Kompakt.ChooseLook("kompakt") == nil and probe.popups.NORUSHFLOW_KOMPAKT == nil)
-- Kompakt -> Gold: variant saved first, the old layout comes back with the reload; cancel restores the variant.
UI, saved, probe = run("deDE", {ui = {auroraVariant = "dark", kompakt = {enabled = true, previousLayout = "Modern"}},
    activeLayout = "Aurora Kompakt"})
local back = 0
UI.Kompakt.ChooseLook("gold", function() back = back + 1 end)
assert(saved.auroraVariant == "gold" and saved.kompakt.enabled == true)
probe.popups.NORUSHFLOW_KOMPAKT.OnCancel()
assert(saved.auroraVariant == "dark" and back == 1 and saved.kompakt.enabled == true, "cancel changes nothing")
UI.Kompakt.ChooseLook("gold")
probe.popups.NORUSHFLOW_KOMPAKT.OnAccept()
assert(saved.auroraVariant == "gold" and saved.kompakt.enabled == false and probe.calls.selected[1] == "Modern"
    and probe.reloads() == 1 and Model.Look(saved) == "gold")
-- Kompakt -> Aurora/Gold -> Kompakt again (BuddyReport: MultiBarRight:SetScale(): Scale must be > 0):
-- the minimap leaves the bottom corner BEFORE the previous layout is selected, the remembered layout is never
-- the preset's own, and choosing Kompakt again replaces the layout (the spec matches its own name only).
for _, look in ipairs({"aurora", "gold"}) do
    local events = {}
    local cluster = {}
    for _, name in ipairs({"SetScale", "ClearAllPoints", "SetPoint", "ClearFrameSnap", "IsForbidden"}) do
        cluster[name] = function(_, ...)
            events[#events + 1] = name .. (name == "SetPoint" and ":" .. table.concat({...}, ",", 1, 1) or "")
            return false
        end
    end
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true, previousLayout = "Modern"}},
        activeLayout = "Aurora Kompakt", globals = {MinimapCluster = cluster, UIParent = {}}})
    local select = UI.SelectEditLayout
    UI.SelectEditLayout = function(name) events[#events + 1] = "select:" .. name; return select(name) end
    UI.Kompakt.ChooseLook(look)
    assert(#events == 0, "nothing moves before the click")
    probe.popups.NORUSHFLOW_KOMPAKT.OnAccept()
    local order = table.concat(events, " ")
    assert(order:find("SetPoint:TOPRIGHT", 1, true) and order:find("select:Modern", 1, true)
        and order:find("SetPoint:TOPRIGHT", 1, true) < order:find("select:Modern", 1, true),
        "minimap neutral before the layout switch: " .. order)
    assert(saved.kompakt.enabled == false and saved.kompakt.previousLayout == "Modern" and probe.reloads() == 1)
    -- Cancel: no layout switch, minimap untouched.
    events = {}
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true, previousLayout = "Modern"}},
        activeLayout = "Aurora Kompakt", globals = {MinimapCluster = cluster, UIParent = {}}})
    UI.Kompakt.ChooseLook(look)
    probe.popups.NORUSHFLOW_KOMPAKT.OnCancel()
    assert(#events == 0 and #probe.calls.selected == 0 and saved.kompakt.enabled == true and probe.reloads() == 0)
    -- After the reload: back to Kompakt. The preset's own layout is the active one in the remembered list,
    -- so it must not replace "Modern" as the way back.
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = false, previousLayout = "Modern"}},
        activeLayout = "Modern", previous = "Aurora Kompakt"})
    UI.Kompakt.ChooseLook("kompakt")
    probe.popups.NORUSHFLOW_KOMPAKT.OnAccept()
    local again = probe.calls.specs[1]
    assert(again and again.name == "Aurora Kompakt" and again.match("Aurora Kompakt") and not again.match("Modern"))
    assert(saved.kompakt.enabled == true and saved.kompakt.previousLayout == "Modern", "way back stays Modern")
    assert(#probe.calls.selected == 0 and probe.reloads() == 0, "no layout switch from here, only the reload dialog")
    probe.popups.NORUSHFLOW_KOMPAKT_RELOAD.OnAccept()
    assert(probe.reloads() == 1)
    -- Without a usable previous layout the minimap is not touched.
    events = {}
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true, previousLayout = "Aurora Kompakt"}},
        activeLayout = "Aurora Kompakt", globals = {MinimapCluster = cluster, UIParent = {}}})
    UI.Kompakt.Apply(false)
    assert(#probe.calls.selected == 0 and #events == 0)
end

-- Plain variant change (preset off): saved at once, the caller is told to ask for /reload; no dialog, no layout.
UI, saved, probe = run("deDE", {ui = {auroraVariant = "dark"}})
assert(UI.Kompakt.ChooseLook("aurora") == true and saved.auroraVariant == "aurora" and probe.popups.NORUSHFLOW_KOMPAKT == nil
    and #probe.calls.specs == 0 and probe.reloads() == 0)
assert(UI.Kompakt.ChooseLook("aurora") == false, "same look again: nothing to save")
assert(UI.Kompakt.ChooseLook("gold") == true and saved.auroraVariant == "gold")

-- Preview with placeholders: only when the preset is on; hides itself again after the timer.
do
    local shown = {}
    UI, saved, probe = run("deDE")
    UI.KompaktCastDemo = function(on) shown[#shown + 1] = on and "cast on" or "cast off" end
    UI.RaidTest = function(argument) shown[#shown + 1] = "raid " .. argument end
    UI.Kompakt.Command("test")
    assert(#shown == 0, "off: no preview")
    local options = {ui = {kompakt = {enabled = true}}}
    UI, saved, probe = run("deDE", options)
    UI.KompaktCastDemo = function(on) shown[#shown + 1] = on and "cast on" or "cast off" end
    UI.RaidTest = function(argument) shown[#shown + 1] = "raid " .. argument end
    UI.Kompakt.Command("test")
    assert(shown[1] == "cast on" and shown[2] == "raid 5" and #options.timers >= 1)
    options.timers[#options.timers]()
    assert(shown[3] == "cast off" and shown[4] == "raid off")
end

-- Active: bar 4 fades with the mouse, the Transmog badge goes under the minimap.
do
    local alpha, over, points = 1, false, {}
    local bar4 = {IsForbidden = function() return false end, IsMouseOver = function() return over end,
        GetAlpha = function() return alpha end, SetAlpha = function(_, value) alpha = value end}
    local badge = {ClearAllPoints = function() points = {} end,
        SetPoint = function(_, ...) points[#points + 1] = {...} end}
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, bar4 = bar4, minimap = stub()})
    probe.nrf.Transmog = {badge = badge}
    assert(probe.nrf.PlaceTransmogBadge == UI.Kompakt.PlaceTransmog)
    UI.Kompakt.PlaceTransmog()
    assert(points[1] and points[1][1] == "TOPRIGHT" and points[1][3] == "BOTTOMRIGHT", "badge right-aligned under the map")
    for _ = 1, 20 do for _, update in ipairs(probe.updates) do update(nil, .06) end end
    assert(alpha == 0, "faded out without the mouse")
    over = true
    for _ = 1, 10 do for _, update in ipairs(probe.updates) do update(nil, .06) end end
    assert(alpha == 1, "visible under the mouse")
end

-- Active: the tooltip health bar is a thin line inside the lower edge, only for unit tooltips.
do
    local scripts, postCalls = {}, {}
    local function bar()
        local b = {points = {}, alpha = 1, height = nil, Background = stub()}
        b.IsForbidden = function() return false end
        b.ClearAllPoints = function(self) self.points = {} end
        b.SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end
        b.SetHeight = function(self, h) self.height = h end
        b.SetAlpha = function(self, a) self.alpha = a end
        b.SetFrameLevel = function() end
        return b
    end
    local unit, shown = "mouseover", true
    local tip = {StatusBar = bar()}
    tip.IsForbidden = function() return false end
    tip.GetName = function() return "GameTooltip" end
    tip.IsShown = function() return shown end
    tip.GetUnit = function() if unit then return "Badreal", unit, "guid" end end
    tip.GetFrameLevel = function() return 5 end
    tip.HookScript = function(_, script, fn) scripts[script] = fn end
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, globals = {GameTooltip = tip,
        Enum = {TooltipDataType = {Unit = 2}},
        TooltipDataProcessor = {AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end}}})
    UI.Kompakt.ApplySkin()
    assert(scripts.OnShow and scripts.OnHide and scripts.OnTooltipCleared and postCalls[2], "hooks installed")
    scripts.OnShow(tip)
    local strip = tip.StatusBar
    local a, b = strip.points[1], strip.points[2]
    assert(strip.height == UI.Kompakt.TOOLTIP_BAR_HEIGHT and UI.Kompakt.TOOLTIP_BAR_HEIGHT <= 3, "thin line")
    assert(a[1] == "BOTTOMLEFT" and a[2] == tip and a[3] == "BOTTOMLEFT" and a[4] > 0 and a[5] > 0
        and b[1] == "BOTTOMRIGHT" and b[2] == tip and b[3] == "BOTTOMRIGHT" and b[4] < 0 and b[5] > 0, "inside the tooltip")
    assert(strip.alpha == 1, "visible for a unit")
    -- Item/bag tooltip: no unit, the bar is gone.
    unit = nil
    scripts.OnTooltipCleared(tip)
    assert(strip.alpha == 0, "hidden for item tooltips")
    unit = "mouseover"
    postCalls[2](tip)
    assert(strip.alpha == 1, "unit data shows it again")
    shown = false
    scripts.OnHide(tip)
    assert(strip.alpha == 0, "hidden with the tooltip")
    -- Preset off: nothing is hooked.
    scripts = {}
    UI, saved, probe = run("deDE", {globals = {GameTooltip = tip, Enum = {TooltipDataType = {Unit = 2}},
        TooltipDataProcessor = {AddTooltipPostCall = function() error("no hook without the preset") end}}})
    assert(next(scripts) == nil and UI.Kompakt.ApplySkin == nil)
end

-- Active: healing (right) is next to the minimap, damage left of it, bottom-aligned; never moved in combat.
do
    local function meter(shown)
        local m = {points = {}, shown = shown}
        m.ClearAllPoints = function(self) self.points = {} end
        m.SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end
        m.IsShown = function(self) return self.shown end
        return m
    end
    local map, damage, healing = stub(), meter(), meter()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map,
        globals = {AzerothBuddyMeter1 = damage, AzerothBuddyMeter2 = healing}})
    UI.Kompakt.PlaceMeters()
    local h, d = healing.points[1], damage.points[1]
    assert(#healing.points == 1 and h[1] == "BOTTOMRIGHT" and h[2] == map and h[3] == "BOTTOMLEFT" and h[4] == -14 and h[5] == 0,
        "healing: bottom edge on the minimap's bottom edge, 14 px to its left")
    assert(#damage.points == 1 and d[1] == "BOTTOMRIGHT" and d[2] == healing and d[3] == "BOTTOMLEFT" and d[5] == 0,
        "damage left of healing")
    assert(probe.nrf.PlaceMeters == UI.Kompakt.PlaceMeters)
    local c1, c2 = meter(), meter()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map, combat = true,
        globals = {AzerothBuddyMeter1 = c1, AzerothBuddyMeter2 = c2}})
    UI.Kompakt.PlaceMeters()
    assert(#c1.points == 0 and #c2.points == 0, "no anchor change in combat")
    UI, saved, probe = run("deDE", {minimap = map, globals = {AzerothBuddyMeter1 = c1, AzerothBuddyMeter2 = c2}})
    assert(UI.Kompakt.PlaceMeters == nil and #c1.points == 0, "off: meters keep their own place")
end

-- Active: the bag window stands directly left of the minimap; with a meter window open it hangs 8 px above
-- the right (healing) meter window, right edges flush.
do
    local function meter(shown) return {IsShown = function() return shown end} end
    local map = stub()
    local damage, healing = meter(false), meter(false)
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map,
        globals = {AzerothBuddyMeter1 = damage, AzerothBuddyMeter2 = healing}})
    local frame, point, x, y = probe.nrf.KompaktBagAnchor()
    assert(frame == map and point == "BOTTOMLEFT" and x == -14 and y == 0, "no meter open: left of the minimap")
    damage = meter(true)
    probe.env.AzerothBuddyMeter1 = damage
    frame, point, x, y = probe.nrf.KompaktBagAnchor()
    assert(frame == healing and point == "TOPRIGHT" and x == 0 and y == 8, "meter open: above the right meter window")
    healing = meter(true)
    probe.env.AzerothBuddyMeter2 = healing
    frame = probe.nrf.KompaktBagAnchor()
    assert(frame == healing)
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map})
    frame, point, x, y = probe.nrf.KompaktBagAnchor()
    assert(frame == map and y == 0, "meters not loaded: left of the minimap")
end

-- Active: chat gets its own flat gradient surface, Blizzard's green surface stays invisible, the
-- active tab gets an accent line; the chat settings of the player are not written.
do
    local function chatFrame(shown)
        local texts = {}
        local frame = stub()
        frame.IsShown = function() return shown end
        frame.CreateTexture = function() texts[#texts + 1] = stub(); return texts[#texts] end
        frame.textures = texts
        return frame
    end
    local function tabFrame(clicks)
        local underline = {shown = nil}
        for _, method in ipairs({"SetPoint", "SetHeight", "SetColorTexture", "Hide"}) do
            underline[method] = function(self) return self end
        end
        underline.SetShown = function(self, value) self.shown = value end
        local tab = stub()
        tab.CreateTexture = function() return underline end
        tab.HookScript = function(_, kind, fn) if kind == "OnClick" then clicks[#clicks + 1] = fn end end
        return tab, underline
    end
    local clicks = {}
    local frame1, frame2 = chatFrame(true), chatFrame(false)
    local tab1, line1 = tabFrame(clicks)
    local tab2, line2 = tabFrame(clicks)
    local surface = {alpha = .5, SetAlpha = function(self, value) self.alpha = value end}
    local writes = 0
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, globals = {
        NUM_CHAT_WINDOWS = 2, ChatFrame1 = frame1, ChatFrame2 = frame2, ChatFrame1Tab = tab1, ChatFrame2Tab = tab2,
        ChatFrame1Background = surface, SELECTED_CHAT_FRAME = frame1,
        FCF_SetWindowAlpha = function() writes = writes + 1 end,
        CreateColor = function(r, g, b, a) return {r, g, b, a} end}})
    UI.Kompakt.ApplySkin()
    assert(surface.alpha == 0, "Blizzard surface invisible")
    surface:SetAlpha(1) -- the game re-applies the window opacity
    assert(surface.alpha == 0, "stays invisible")
    assert(#frame1.textures >= 2 and #frame2.textures >= 1, "own surface and accent line created")
    assert(line1.shown == true and line2.shown == false, "active tab underlined")
    assert(#clicks == 2)
    -- Selecting the other tab moves the line.
    probe.env.SELECTED_CHAT_FRAME = frame2
    clicks[1]()
    assert(line1.shown == false and line2.shown == true, "line follows the selected tab")
    assert(writes == 0, "no chat setting written")
end

-- Active: Blizzard's own cast bar and the landing page orb stay invisible (alpha locked), and come
-- back untouched when the preset is off.
do
    local function frame()
        local object = {alpha = 1, mouse = true}
        object.IsForbidden = function() return false end
        object.SetAlpha = function(self, value) self.alpha = value end
        object.EnableMouse = function(self, value) self.mouse = value end
        return object
    end
    local cast, orb = frame(), frame()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, cast = cast, orb = orb})
    UI.MinimapBar = {IsEnabled = function() return true end}
    UI.Kompakt.ApplySkin()
    assert(cast.alpha == 0 and orb.alpha == 0 and orb.mouse == false and cast.mouse == true)
    cast:SetAlpha(1) -- the game fades its bar in during a cast
    assert(cast.alpha == 0, "alpha locked")
    -- Without the button bar the orb is the only way to the landing page: left alone.
    orb = frame()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, orb = orb})
    UI.MinimapBar = {IsEnabled = function() return false end}
    UI.Kompakt.ApplySkin()
    assert(orb.alpha == 1 and orb.mouse == true)
    -- Off: nothing is touched.
    cast = frame()
    UI, saved, probe = run("deDE", {cast = cast})
    assert(cast.alpha == 1 and UI.Kompakt.ApplySkin == nil)
end

-- Active: font family per alphabet, plain fallbacks, skin survives missing Blizzard frames.
UI, saved, probe = run("ruRU", {ui = {kompakt = {enabled = true}}})
K = UI.Kompakt
same(K.pal.accent, gold.mint); same(K.pal.rim, gold.rim)
same(UI.Style.Color.border, gold.rim)
assert(K.active and K.Size("name") == 16 and K.Size("group") == 13)
local region = stub()
assert(K.Font(region, 14, "") == region)
assert(K.FontName(14, "OUTLINE") == "NoRushFlowKompakt14OUTLINE" and K.FontName(14, "OUTLINE") == K.FontName(14, "OUTLINE"))
local members = probe.families.NoRushFlowKompakt14OUTLINE
assert(#members == 5)
for _, member in ipairs(members) do
    assert(member.height == 14 and member.flags == "OUTLINE")
    if member.alphabet == "roman" or member.alphabet == "russian" then
        assert(member.file:find("FiraSansCondensed", 1, true), member.alphabet)
    else
        assert(member.file == "Fonts\\" .. member.alphabet .. ".ttf", "stock font for " .. member.alphabet)
    end
end
assert(K.FontFile() and K.FontFile():find("Fira", 1, true))
assert(#probe.fonts == 1 and probe.fonts[1] == K.FontFile(), "HUD font follows the preset")
assert(UI.Style.Color.background[1] < .05 and UI.Style.Color.border[4] == K.pal.rim[4] and UI.Style.Color.gold[1] == .94,
    "quiet surfaces, other colours kept")
K.ApplySkin() -- no Blizzard frames in this environment: must neither raise nor change anything
K.StyleLayout()

UI, saved, probe = run("koKR", {ui = {kompakt = {enabled = true}}})
assert(UI.Kompakt.FontFile() == nil and #probe.fonts == 0, "Korean client keeps its own font for plain texts")

-- No font family API, or Fira missing: central HUD font, never an error.
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, noFamily = true})
local text = stub()
UI.Kompakt.Font(text, 12, "")
assert(UI.Kompakt.FontName(12, "") == nil)
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, noFira = true})
text = stub()
UI.Kompakt.Font(text, 12, "")
assert(text.styleFallback and UI.Kompakt.FontFile() == nil and UI.Kompakt.FontName(12, "") == nil)

print("test_kompakt: ok")
