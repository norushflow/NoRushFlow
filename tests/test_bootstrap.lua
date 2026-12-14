-- Permissive widget for tests that build real windows. Template regions such as
-- button.Left stay absent; visibility and parents are tracked.
local numbers = { GetWidth = 1920, GetHeight = 1080, GetStringHeight = 24, GetStringWidth = 100,
    GetFrameLevel = 1, GetEffectiveScale = 1, GetRight = 1000, NumLines = 0 }
local function widget(kind)
    local object = { kind = kind, scripts = {}, shown = true }
    return setmetatable(object, { __index = function(self, key)
        if type(key) ~= "string" or not key:match("^%u") then return nil end
        if key == "Text" and kind == "CheckButton" then
            local label = widget("FontString")
            rawset(self, key, label)
            return label
        end
        if numbers[key] then return function() return numbers[key] end end
        if key == "SetScript" then return function(_, name, handler) self.scripts[name] = handler end end
        if key == "SetText" then return function(_, text) rawset(self, "label", text) end end
        if key == "GetText" then return function() return rawget(self, "label") or "" end end
        if key == "Show" then return function() self.shown = true end end
        if key == "Hide" then return function() self.shown = false end end
        if key == "SetShown" then return function(_, value) self.shown = value and true or false end end
        if key == "IsShown" or key == "IsVisible" then return function() return self.shown end end
        if key == "SetParent" then return function(_, value) rawset(self, "parent", value) end end
        if key == "GetParent" then return function() return rawget(self, "parent") end end
        if key:match("^Create") then return function() return widget(key) end end
        if key:match("^Get.*Texture$") or key == "GetFontString" then
            return function() return widget(key) end
        end
        if key:match("^Get") or key:match("^Is") then return function() return nil end end
        if key:match("^Set") or key:match("^Clear") or key:match("^Register") or key:match("^Enable")
            or key:match("^Hook") or key:match("^Add") or key:match("^Start") or key:match("^Stop") then
            return function() return true end
        end
    end })
end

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
        UnitClass = function() return "Mage", "MAGE" end,
        GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return 62 end,
        GetPrimaryTalentTree = function() return 1 end,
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
        function frame:RegisterForClicks() end
        function frame:RegisterUnitEvent(event) self.events[event] = true end
        function frame:Show() self.shown = true end
        function frame:Hide() self.shown = false end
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
            meters = false, bars = false, mail = false, consumables = false, rings = false,
        } }
    end
    env.NoRushFlowDB = db
    fire("ADDON_LOADED", "AnotherAddon")
    assert(not namespaces.NRF and not namespaces.UI)
    fire("ADDON_LOADED", "NoRushFlow")
    return env, namespaces, fire, deferred, nrf
end

local retail, retailNS, _, _, project = run(120105)
assert(retailNS.NRF.LoadDelves and retailNS.NRF.LoadOmnium)
assert(retailNS.NRF.InitializeRotation)
assert(retail.SLASH_NORUSHFLOW1 == "/nrf" and retail.SLASH_AZEROTHBUDDY1 == nil)
assert(retailNS.UI.InstallEquipment and retailNS.UI.Style.Color.gold)
local menu = project.AuroraMenu(retailNS.UI.Style)
assert(menu.Color.gold)
assert(retailNS.UI.VERSION == "0.1.0")

do
    local env, namespaces = run(120105)
    local messages = {}
    namespaces.UI.Message = function(message) messages[#messages + 1] = message end
    env.C_CVar = {
        GetCVar = function(name)
            if name == "autoDismountFlying" then return "1" end
            if name == "RenderScale" then return "0.833333313" end
        end,
        SetCVar = function() error("Preset status is read-only") end,
    }
    env.C_VoiceChat = { GetVADSensitivity = function() return 43 end }
    env.SlashCmdList.NORUSHFLOW("ui presetstatus")
    assert(messages[1] == "Norushflow preset: 2 of 309 options confirmed.")
    assert(messages[2]:find("Could not read: deselectOnClick", 1, true))
    assert(messages[3] == "Different value: autoDismountFlying (1 → 0)")
end

do
    local function checkPower(class, spec)
        local env, namespaces = run(120105)
        local ui = namespaces.UI
        local power = { Energy = 3, Rage = 1, ComboPoints = 4, Chi = 12 }
        local formPower, inCombat = power.Energy, false
        env.Enum = { PowerType = power }
        env.UnitClass = function() return class, class end
        env.UnitPowerType = function() return formPower end
        env.UnitPowerMax = function() return 6 end
        env.UnitPower = function() return 3 end
        env.UnitHealthMax = function() return 100 end
        env.UnitStagger = function() return 20 end
        env.C_SpecializationInfo = { GetSpecialization = function() return spec end }
        env.PowerBarColor, env.RAID_CLASS_COLORS = {}, {}
        env.InCombatLockdown = function() return inCombat end
        env.C_NamePlate = { GetNamePlateForUnit = function() end }
        ui.player, ui.target = {}, { GetFrameLevel = function() return 1 end }
        ui.StyleFadedBar = function() end; ui.Style.WHITE = ui.Style.WHITE or "w"
        local create = env.CreateFrame
        env.CreateFrame = function(kind, name, parent)
            local frame = create(kind, name, parent)
            frame.parent = parent
            frame.level = 1
            function frame:GetFrameLevel() return self.level end
            function frame:SetFrameLevel(v) self.level = v end
            function frame:CreateMaskTexture() return { SetAllPoints = function() end, SetPoint = function() end, SetTexture = function() end } end
            function frame:GetStatusBarTexture() return { AddMaskTexture = function() end } end
            function frame:CreateTexture() return { SetAllPoints = function() end, SetPoint = function() end, SetColorTexture = function() end, AddMaskTexture = function() end } end
            for _, method in ipairs({ "SetStatusBarTexture", "SetFrameStrata", "Hide", "Show" }) do frame[method] = frame[method] or function() end end
            for _, method in ipairs({ "SetSize", "ClearAllPoints", "SetStatusBarColor", "SetMinMaxValues" }) do
                frame[method] = function() end
            end
            function frame:SetParent(value) assert(not inCombat); self.parent = value end
            function frame:SetPoint(...) self.point = { ... } end
            function frame:Show() self.shown = true end
            function frame:Hide() self.shown = false end
            function frame:IsShown() return self.shown end
            function frame:SetValue(value) self.value = value end
            return frame
        end
        ui.CreateClassPower()
        local holder = ui.classPower
        assert(holder.parent == ui.player and holder.point[2] == ui.player)
        assert(holder.shown and holder.count == 6 and holder.segments[1].value == 3)
        if class == "DRUID" then
            inCombat, formPower = true, power.Rage
            holder.Poll()
            assert(not holder.shown)
            formPower = power.Energy
            holder.Poll()
            assert(holder.shown and holder.parent == ui.player)
        elseif class == "MONK" then
            spec = 1
            holder.Poll()
            assert(holder.parent == ui.player and holder.mode == "stagger")
        end
    end
    checkPower("ROGUE")
    checkPower("DRUID")
    checkPower("MONK", 3)
end

for _, resolution in ipairs({ { 3440, 1440 }, { 2560, 1440 }, { 1920, 1080 } }) do
    retail.GetPhysicalScreenSize = function() return unpack(resolution) end
    local layout = retailNS.UI.GetEditLayoutTemplate()
    retail.GetBindingAction = function() return "MULTIACTIONBAR1BUTTON1" end
    assert(retailNS.UI.GetEditLayoutTemplate() == layout)
    assert(layout:find(" 0 1 0 0 6 MainActionBar 0.0 -4.0 -1 ", 1, true))
    assert(layout:find(" 0 2 0 4 4 UIParent 0.0 -200.0 -1 ", 1, true))
end

local forever, foreverNS, _, _, foreverProject = run(16001, { project = 18 })
assert(foreverNS.NRF.LoadConsumables and foreverNS.NRF.InitializeRotation)
assert(forever.SLASH_NORUSHFLOW1 == "/nrf" and forever.SLASH_FOREVERBUDDY1 == nil)
assert(foreverNS.UI.ActionStorage and foreverNS.UI.InstallEquipment)
assert(retailNS.UI.Style.Color.gold[2] ~= foreverNS.UI.Style.Color.gold[2])

do
    local function verify(env, menu, ui, module, command, args)
        assert(env.SLASH_NORUSHFLOW1 == "/nrf")
        local calls = {}
        for _, id in ipairs({ menu, ui, module }) do
            env.SlashCmdList[id] = function(argument) calls[#calls + 1] = id .. ":" .. argument end
        end
        env.SlashCmdList.NORUSHFLOW("")
        env.SlashCmdList.NORUSHFLOW("UI on")
        env.SlashCmdList.NORUSHFLOW("  " .. command .. "    " .. args .. "  ")
        env.SlashCmdList.NORUSHFLOW("setup")
        assert(calls[1] == menu .. ":" and calls[2] == ui .. ":on" and calls[3] == module .. ":" .. args)
        assert(calls[4] == ui .. ":on")
    end
    verify(run(120105), "NRFMENU", "NRFUI", "TIEFENBEGLEITER", "delves", "scale 1.1")
    -- /nrf taint switches Blizzard's taint log (level 2) on and off without touching other commands.
    do
        local env = run(120105)
        local cvars = {}
        env.SetCVar = function(name, value) cvars[#cvars + 1] = name .. "=" .. value end
        env.SlashCmdList.NORUSHFLOW("taint")
        env.SlashCmdList.NORUSHFLOW("taint off")
        assert(cvars[1] == "taintLog=2" and cvars[2] == "taintLog=0", table.concat(cvars, ","))
    end
    local env, foreverSpaces = run(16001)
    verify(env, "NRFMENU", "NRFUI", "NRFBARS", "bars", "save")
    foreverSpaces.NRF.InitializeRotation = nil
    local opened = false
    env.SlashCmdList.BUDDYROTATION = function() opened = true end
    env.SlashCmdList.NORUSHFLOW("rotation")
    assert(opened)
end

-- The early rotation command starts the rotation on demand and reports a failed start.
do
    local env, namespaces = run(120105)
    local addon = namespaces.NRF
    local opened, printed = false, nil
    env.print = function(text) printed = text end
    addon.InitializeRotation = function() error("boom") end
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(printed and printed:find("boom", 1, true), "a failed rotation start must be reported")
    addon.InitializeRotation = function() env.SlashCmdList.NRFROTATION = function() opened = true end end
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(opened, "the early command must start the rotation and open it")
end

-- The Forever setup warning belongs below the Aurora header and disappears on success.
do
    local logo
    local function widget()
        local frame = {}
        for _, method in ipairs({ "SetSize", "SetFrameStrata", "EnableMouse", "SetClampedToScreen",
            "SetWidth", "SetJustifyH", "SetWordWrap", "SetScript" }) do
            frame[method] = function() end
        end
        for _, name in ipairs({"SetHeight","SetStatusBarTexture","SetAllPoints","SetColorTexture",
            "SetMinMaxValues","SetValue","SetStatusBarColor","SetAlpha"}) do frame[name] = frame.SetScript end
        frame.SetChecked = frame.SetScript
        function frame:GetStringHeight() return self.linesHeight or 24 end
        function frame:SetHeight(h) self.height = h end
        function frame:SetJustifyH(value) self.align = value end
        frame.Text = { SetText = function() end }
        function frame:CreateTexture()
            local texture = widget()
            texture.SetTexture = function(_, file) logo = file end
            return texture
        end
        function frame:SetPoint(...) self.point = { ... } end
        function frame:ClearAllPoints() self.point = nil end
        function frame:SetText(value) self.text = value end
        function frame:Show() self.shown = true end
        function frame:Hide() self.shown = false end
        return frame
    end
    local style = foreverProject.NativeMenu(foreverNS.UI.Style)
    style.Window = function(frame, height) frame.headerHeight = height end
    style.Text = widget
    style.Button = function(button) return button end
    style.Close = style.Button
    style.Check = style.Button
    forever.CreateFrame = widget

    foreverNS.UI.ShowWelcome(true)
    local panel = foreverNS.UI.welcome
    assert(logo == "Interface\\AddOns\\NoRushFlow\\Shared\\Media\\NoRushFlowMark.tga")
    assert(panel.warning.shown and panel.warning.point[2] == panel)
    assert(panel.warning.point[5] == -panel.headerHeight - style.Spacing.gap)
    assert(panel.description.point[2] == panel.warning)
    assert(panel.description.align == "CENTER" and panel.warning.align == "CENTER")
    assert(panel.height == 574)
    panel.description.linesHeight = 220
    foreverNS.UI.ShowWelcome(true)
    assert(panel.height >= 220 + 310 + panel.headerHeight)
    panel.description.linesHeight = nil

    foreverNS.UI.ShowSetupComplete()
    assert(not panel.warning.shown and not panel.presetButton.shown)
    assert(panel.description.point[2] == panel and panel.description.point[5] == panel.warning.point[5])

    foreverNS.UI.ShowWelcome(true)
    assert(panel.warning.shown and panel.description.point[2] == panel.warning)
end

-- Patch setup is acknowledged per character. Only the first confirmation
-- updates the shared layout, and no positions change on open or failure.
do
    local account = {Forever={ui={quietMode=false, unitFrameStyle="class", positions={player={x=10,y=30}}},
        bags={rx=400,ry=50,overrides={test=true}}}}
    local function character()
        return {Forever={ui={welcomeVersion="0.1.0",cooldownMode="own"},
            buddy={consumables={food={x=8,y=30,bottom=true},usable={x=8,y=10,bottom=true}},actions={test=true}}}}
    end
    local saved = {layouts={{layoutName="NoRushFlow",layoutType=1,systems={{old=true}}},
        {layoutName="Other",layoutType=1,systems={{keep=true}}}},activeLayout=1}
    local writes = 0
    local viewer = "1"
    local function boot(char,patch)
        local env,ns,_,_,project = run(16001,{storage={NoRushFlowDB=account,NoRushFlowCharDB=char}})
        env.GetBuildInfo=function() return patch or "1.60.1", "71346", nil, 16001 end
        env.GetPhysicalScreenSize=function() return 2560,1440 end
        env.CreateFrame=widget
        env.UIParent=widget("Frame")
        env.Enum={EditModeLayoutType={Preset=0,Account=1}}
        env.EditModeManagerFrame=widget("Frame")
        env.EditModeManagerFrame:Hide()
        env.EditModeManagerFrame.layoutInfo=saved
        env.C_EditMode={
            GetLayouts=function() return saved end,
            SetActiveLayout=function(i) saved.activeLayout=i end,
            ConvertStringToLayoutInfo=function() return {systems={{updated=true}}} end,
            SaveLayouts=function(info)
                writes=writes+1
                saved=info
                env.EditModeManagerFrame.layoutInfo=info
            end,
        }
        env.Settings={GetValue=function() return true end,SetValue=function() error("unexpected option change") end}
        env.C_CVar={
            GetCVar=function(name) if name=="cooldownViewerEnabled" then return viewer end end,
            SetCVar=function(name,value) assert(name=="cooldownViewerEnabled"); viewer=value end,
        }
        env.C_Timer.After=function(_,fn) fn() end
        local ui=ns.UI
        ui.ShowWelcome()
        return ui,env,project,ns.NRF
    end
    local first=character()
    local ui,env,project,addon=boot(first)
    local shared=account.Forever
    local barPositions=first.Forever.buddy.consumables
    local listener
    env.CreateFrame=function(kind)
        local f=widget(kind)
        function f:SetPoint(...) self.point={...} end
        function f:GetScript(name) return self.scripts[name] end
        function f:SetSize(_,height) self.height=height end
        function f:GetHeight() return self.height end
        function f:RegisterEvent(event) if event=="BAG_UPDATE_DELAYED" then listener=self end end
        return f
    end
    env.Foreverbuddyui_player=widget("Button")
    env.C_Container={
        GetContainerNumSlots=function(bag) return bag==0 and 2 or 0 end,
        GetContainerItemInfo=function(_,slot) return {itemID=slot} end,
        GetItemCooldown=function() return 0,0,1 end,
    }
    env.GetItemInfoInstant=function(id) return nil,nil,nil,nil,1,0,id==1 and 5 or 1 end
    env.GetItemSpell=function() return "Use" end
    addon.Style.Border=function() return {} end
    addon.Style.Icon=function(button) return button end
    addon.Style.Text=function() return widget("FontString") end
    addon.LoadConsumables()
    listener.scripts.OnEvent(listener,"PLAYER_ENTERING_WORLD")
    local food,usable=unpack(project.foreverConsumableBars)
    assert(food.point[2]==env.UIParent and usable.point[2]==env.UIParent)
    shared.buddy.campfire={x=2,y=5,enabled=false}
    shared.buddy.minimap={angle=96}
    assert(ui.welcome and shared.ui.positions.player and barPositions.food and writes==0)
    env.EditModeManagerFrame:Show()
    ui.RunSetup()
    assert(shared.ui.positions.player and barPositions.food and not first.Forever.ui.welcomeSetup)
    env.EditModeManagerFrame:Hide()
    ui.welcome.setupButton.scripts.OnClick()
    assert(writes==1 and saved.layouts[1].systems[1].updated and saved.layouts[2].systems[1].keep)
    assert(food.point[2]==env.Foreverbuddyui_player and food.point[3]=="BOTTOMLEFT")
    assert(usable.point[2]==food and usable.point[5]==-34)
    listener.scripts.OnEvent(listener,"BAG_UPDATE_DELAYED")
    assert(food.point[2]==env.Foreverbuddyui_player and usable.point[2]==food)
    assert(shared.ui.editLayoutBackup.systems[1].old and shared.ui.positionBackup.positions.player.x==10)
    assert(not next(shared.ui.positions) and not barPositions.food and not barPositions.usable)
    assert(first.Forever.buddy.consumablePositionBackup.usable.y==10)
    assert(not shared.bags.rx and not shared.bags.ry and shared.bags.overrides.test)
    assert(not shared.buddy.campfire.x and shared.buddy.campfire.enabled==false and shared.buddy.minimap.angle==220)
    assert(first.Forever.buddy.actions.test and first.Forever.ui.cooldownMode=="own")
    assert(viewer=="1","setup must keep the selected cooldown layout")
    assert(shared.ui.quietMode==false and shared.ui.unitFrameStyle=="class")
    shared.ui.positions.target={x=43,y=77}
    barPositions.food={x=85,y=10}
    assert(not boot(first).welcome and barPositions.food.x==85)
    local alt=character()
    alt.Forever.ui.cooldownMode=nil
    local second,altEnv=boot(alt)
    assert(second.welcome and second.ReuseSetupLayout())
    assert(viewer=="1","opening setup must not change the manager")
    second.RunSetup()
    assert(viewer=="0","confirming the default Action bars layout must disable the manager")
    assert(writes==1 and shared.ui.positions.target.x==43 and barPositions.food.x==85)
    assert(not alt.Forever.buddy.consumables.food and not boot(alt).welcome)
    local patched=boot(first,"1.60.2")
    assert(patched.welcome and not patched.ReuseSetupLayout())
    patched.welcome.closeButton.scripts.OnClick()
    assert(not boot(first,"1.60.2").welcome and writes==1 and barPositions.food.x==85)
    second.ShowWelcome(true)
    assert(not second.ReuseSetupLayout())
    viewer="1"
    local buttons=second.welcome.cooldownPicker.buttons
    buttons.auto.scripts.OnClick()
    buttons.off.scripts.OnClick()
    assert(viewer=="0" and not alt.Forever.ui.cooldownMode,"Action bars must disable a pre-enabled manager immediately")

    -- Render scale belongs to the opt-in preset only. Leave UI scale alone.
    local values={RenderScale="1",useUiScale="1",uiScale="0.8",cooldownViewerEnabled="1"}
    altEnv.C_CVar={GetCVar=function(name) return values[name] end,
        SetCVar=function(name,value) values[name]=value end}
    altEnv.StaticPopupDialogs={}
    altEnv.StaticPopup_Show=function() end
    second.welcome.presetButton.scripts.OnClick()
    assert(values.RenderScale=="1")
    altEnv.StaticPopupDialogs.NRF_NORUSHFLOW_PRESET.OnAccept()
    assert(values.RenderScale=="0.83333331346512" and values.cooldownViewerEnabled=="0")
    assert(values.useUiScale=="1" and values.uiScale=="0.8")
end

local rotationStarts = 0
-- An active old UI suppresses its replacement, including its event listeners.
local _, isolated, login = run(16001, { active = { Foreverbuddyui = true } })
isolated.NRF.InitializeRotation = function() rotationStarts = rotationStarts + 1 end
isolated.NRF.InitializeGatherHighlight = nil
isolated.NRF.CreateMinimap = function() end
login("PLAYER_LOGIN")
assert(rotationStarts == 1 and not isolated.UI)

-- Login activates rotation in both clients, including the macro update and error filter.
for _, client in ipairs({ { 120105, "AzerothBuddyUI" }, { 16001, "Foreverbuddyui" } }) do
    local env, namespaces, fire = run(client[1], { active = { [client[2]] = true } })
    local addon = namespaces.NRF
    local now, displayed = 10, {}
    local oldBody = "#showtooltip\n/brq\n/castsequence reset=target Zorn"
    local currentBody = oldBody
    local key = client[1] == 120105 and "NRFRot4" or "BuddyRot4"
    local legacy = { key = key, label = "Zorn", steps = {{name = "Zorn"}}, resetMode = "target", body = oldBody }
    addon.char.rotations = { legacy }
    addon.Bars.MacroLookup = function(key)
        assert(key == legacy.key)
        return 121, "character"
    end
    env.GetMacroInfo = function() return legacy.key, 134400, currentBody end
    env.EditMacro = function(index, key, _, body)
        assert(index == 121 and key == legacy.key)
        currentBody = body
    end
    env.GetTime = function() return now end
    env.UIErrorsFrame = env.CreateFrame()
    env.UIErrorsFrame.IsForbidden = function() return false end
    env.UIErrorsFrame.IsProtected = function() return false end
    env.UIErrorsFrame:SetScript("OnEvent", function(_, _, _, message) displayed[#displayed + 1] = message end)
    addon.CreateMinimap = function() end
    addon.InitializeGatherHighlight = nil
    -- BuddyRotation's empty placeholder command must not keep NoRushFlow from starting.
    env.SlashCmdList.BUDDYROTATION = function() end
    fire("PLAYER_LOGIN")

    local stored = addon.db.rotationStore.MAGE.specs[client[1] == 120105 and 62 or 1]
    assert(#stored == 1 and stored[1].key == key and stored[1] ~= legacy and addon.char.rotations[1] == legacy)
    assert(currentBody:find("\n/nq\n", 1, true) and stored[1].body == currentBody)
    assert(env.SLASH_NRFROTATION1 == "/nrfrotation" and env.SLASH_NRFROTATION2 == "/buddyrotation")
    assert(env.SLASH_NRFROTATIONQUIET2 == "/brq")
    local opened = false
    env.PlayerSpellsUtil = { ToggleSpellBook = function() opened = true end }
    env.SlashCmdList.NORUSHFLOW("rotation")
    assert(opened)
    opened = false
    env.PlayerSpellsUtil = { OpenToSpellBookTab = function() opened = true end }
    env.SlashCmdList.NORUSHFLOW("rotation")
    assert(opened, "current Blizzard spellbook function must be used")
    local opens = 0
    env.PlayerSpellsUtil = { OpenToSpellBookTab = function() opens = opens + 1 end }
    env.SlashCmdList.NORUSHFLOW("rota")
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(opens == 2, "every call must open the spellbook again")
    env.PlayerSpellsUtil = { ToggleSpellBook = function() opened = true end }
    opened = false
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(opened, "/nrf rota must open the rotation editor")
    local frame = env.UIErrorsFrame
    frame.handler(frame, "UI_ERROR_MESSAGE", 1, "Nicht genug Energie")
    env.SlashCmdList.NRFROTATIONQUIET()
    frame.handler(frame, "UI_ERROR_MESSAGE", 1, "Nicht genug Energie")
    frame.handler(frame, "UI_INFO_MESSAGE", 2, "Info")
    now = now + .3
    frame.handler(frame, "UI_ERROR_MESSAGE", 1, "Außerhalb der Rotation")
    assert(#displayed == 3 and displayed[1] == "Nicht genug Energie"
        and displayed[2] == "Info" and displayed[3] == "Außerhalb der Rotation")
end

do
    local env, namespaces = run(120105)
    local addon = namespaces.NRF
    local assistantID = 1229376
    local assistantName = "Einzeltasten-Assistent"
    env.C_AssistedCombat = {
        IsAvailable = function() return true end,
        GetActionSpell = function() return assistantID end,
    }
    local totemID, totemName, rainID, rainName = 444995, "Wogendes Totem", 73920, "Heilender Regen"
    env.FindBaseSpellByID = function(id) return id == totemID and rainID or id end
    env.C_Spell = { GetSpellInfo = function(id)
        if id == totemID or id == totemName then return { name = totemName, iconID = 7, spellID = totemID } end
        if id == rainID then return { name = rainName, iconID = 8, spellID = rainID } end
        if id == "Gedankenschinden" or id == 15407 then return { name = "Gedankenschinden", iconID = 9, spellID = 15407 } end
        if id == assistantID then return { name = assistantName, iconID = 42 } end
    end }
    local assistant = addon.GetRotationSpells()[1]
    assert(assistant.name == assistantName and assistant.icon == 42 and assistant.assistant == assistantID)
    env.C_AssistedCombat.IsAvailable = function() return false end
    assert(#addon.GetRotationSpells() == 0)

    local macros, secureButtons = {}, {}
    addon.Bars.MacroLookup = function(key)
        return macros[key] and key or nil, macros[key] and "character" or "missing"
    end
    env.CreateMacro = function(key, icon, body, character)
        assert(character)
        macros[key] = { icon = icon, body = body }
    end
    env.GetMacroInfo = function(key) return key, macros[key].icon, macros[key].body end
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name, ...)
        local frame = create(kind, name, ...)
        if kind == "Button" then
            secureButtons[name] = frame
            frame.RegisterForClicks = function() end
            function frame:SetAttribute(key, value) self[key] = value end
            function frame:GetAttribute(key) return self[key] end
        end
        return frame
    end
    env.SecureHandlerWrapScript = function() end
    addon.char.rotations = {
        { key = "NRFRot1", label = "Assistant", resetMode = "target", steps = { assistant } },
        { key = "NRFRot2", label = "Mixed", resetMode = "none", steps = { {name = "Zorn"}, assistant } },
        { key = "NRFRot3", label = "Mixed target reset", resetMode = "target", steps = { assistant, {name = "Zorn"} } },
        { key = "NRFRot4", label = "Totem", resetMode = "none", combatPriority = true, priority = { totemID },
            steps = { {name = "Zorn"}, {name = totemName} } },
        { key = "NRFRot5", label = "Totem step", resetMode = "none", steps = { {name = totemName}, {name = "Zorn"} } },
        { key = "NRFRot8", label = "Blocks", resetMode = "none",
            steps = { {name = "A", macro = "/cast A\n/cast B", repeats = 2}, {name = "C", macro = "/cast C"} } },
        { key = "NRFRot6", label = "Channel", resetMode = "none", steps = { {name = "Zorn"}, {name = "Gedankenschinden"} } },
        { key = "NRFRot7", label = "Channel target reset", resetMode = "target", priority = { totemID },
            steps = { {name = "Zorn"}, {name = "Gedankenschinden", repeats = 2} } },
    }
    addon.InitializeRotation()
    assert(macros.NRFRot1.body:find("/cast " .. assistantName, 1, true))
    assert(macros.NRFRot2.body:find("/click NRFSequenceNRFRot2", 1, true))
    assert(secureButtons.NRFSequenceNRFRot2.step2 == assistantID)
    assert(not macros.NRFRot3)
    -- Ground spells (Retail totems) go to the target or the player, never to the placement cursor.
    -- Ground spells get an own macro line: healing at the player's feet, via the base spell (the
    -- replacement's own name shows the placement cursor). The sequence button skips them.
    local body = macros.NRFRot4.body
    assert(body:find("/castsequence [combat,@player] reset=target/combat " .. rainName .. ", null", 1, true),
        "a healing ground cooldown goes to the player, once per target or fight")
    assert(select(2, body:gsub(rainName, "")) == 1, "a spell both cooldown and step gets one line")
    assert(macros.NRFRot5.body:find("/castsequence [@player] reset=target/combat " .. rainName .. ", null", 1, true),
        "a ground step gets its own line")
    -- Macro block steps: the button runs the block as macrotext and the visible macro only clicks it.
    local blockRunner = secureButtons.NRFSequenceNRFRot8
    assert(macros.NRFRot8.body == "/nq\n/click NRFSequenceNRFRot8", macros.NRFRot8.body)
    assert(blockRunner.count == 3 and blockRunner.type == "macro" and blockRunner.macrotext == "/cast A\n/cast B")
    assert(blockRunner.block2 == "/cast A\n/cast B" and blockRunner.block3 == "/cast C" and blockRunner.spell == nil)
    -- The key of the slot holding a block macro is bound straight to the sequence button; others are not.
    do
        local bound, cleared = {}, 0
        env.MultiBarBottomLeftButton1, env.MultiBarBottomLeftButton2 = {action = 61}, {action = 62}
        env.GetActionText = function(slot) return slot == 61 and "NRFRot8" or "NRFRot5" end
        env.GetBindingKey = function(command) if command:find("MULTIACTIONBAR1BUTTON", 1, true) then return command:sub(-1) == "1" and "F" or "G" end end
        env.RegisterStateDriver = function() end
        env.ClearOverrideBindings = function() cleared = cleared + 1; bound = {} end
        env.SetOverrideBindingClick = function(_, _, key, button) bound[key] = button end
        local previous = env.CreateFrame
        env.CreateFrame = function(...)
            local frame = previous(...)
            frame.SetAttribute = function(self, key, value) rawset(self, key, value) end
            return frame
        end
        addon.BindBlockKeys()
        assert(bound.F == "NRFSequenceNRFRot8" and bound.G == nil, "block key")
        addon.BindBlockKeys()
        assert(cleared == 1, "unchanged bindings are left alone")
        -- Bar add-ons name their own binding; a macro without any key is reported once.
        env.MultiBarBottomLeftButton1, env.MultiBarBottomLeftButton2 = nil, nil
        env.ElvUI_Bar2Button3 = {_state_action = 61, keyBoundTarget = "ELVUIBAR2BUTTON3"}
        env.BT4Button5 = {action = 61}
        env.GetBindingKey = function(command)
            if command == "ELVUIBAR2BUTTON3" then return "SHIFT-F" end
            if command == "CLICK BT4Button5:Keybind" then return "BUTTON4" end
        end
        addon.BindBlockKeys()
        assert(bound["SHIFT-F"] == "NRFSequenceNRFRot8" and bound.BUTTON4 == "NRFSequenceNRFRot8", "bar add-on keys")
        local notes, previousPrint = 0, env.print
        env.print = function() notes = notes + 1 end
        env.GetBindingKey = function() end
        addon.BindBlockKeys()
        addon.BindBlockKeys()
        assert(notes == 1, "missing key reported once: " .. notes)
        env.print = previousPrint
        env.GetActionText = function() return nil end
        addon.BindBlockKeys()
        assert(bound.F == nil and bound["SHIFT-F"] == nil, "binding released")
    end
    -- A channeled spell keeps its channel: every other line waits for it with [nochanneling].
    assert(macros.NRFRot6.body:find("/click [nochanneling] NRFSequenceNRFRot6", 1, true), macros.NRFRot6.body)
    assert(secureButtons.NRFSequenceNRFRot6.rotationBody == macros.NRFRot6.body)
    local channel = macros.NRFRot7.body
    assert(channel:find("[nochanneling] reset=target Zorn, Gedankenschinden, Gedankenschinden", 1, true), channel)
    assert(channel:find("/castsequence [nochanneling,@player] reset=target/combat " .. rainName, 1, true), channel)
    assert(not macros.NRFRot5.body:find("nochanneling", 1, true), "plain sequences stay unguarded")
    for _, key in ipairs({"NRFRot4", "NRFRot5"}) do
        local runner = secureButtons["NRFSequence" .. key]
        assert(runner.count == 1 and runner.step1 == "Zorn", "the sequence button skips ground steps")
    end
end

-- Outdated macros: a sequence saved before the current macro format gets its own macro rewritten once,
-- in place. A current one keeps a hand-edited text. Macros of the user are never touched, whatever
-- their name or text resembles.
do
    local env, namespaces = run(120105, {})
    env.UnitClass = function() return "MAGE", "MAGE" end
    env.GetSpecializationInfo = function() return 62 end
    local addon = namespaces.NRF
    local macros, edits = {}, {}
    local function user(key, body) macros[key] = {icon = 1, body = body} end
    user("NRFRot1", "/stale old text")
    user("NRFRot2", "/hand edited")
    for key, body in pairs({NRFRotation1 = "/click NRFSequenceNRFRot1", MyNRFRot1 = "/nq", NRFRot = "/brq",
        NRFRot1x = "/click NRFSequenceNRFRot1", BuddyRot = "/nq", Buddy1 = "/click NRFSequenceNRFRot1",
        ["nrfrot1"] = "/nq"}) do user(key, body) end
    local untouched = {}
    for key, entry in pairs(macros) do untouched[key] = entry.body end
    addon.Bars.MacroLookup = function(key) return macros[key] and key or nil, macros[key] and "character" or "missing" end
    env.CreateMacro = function(key, icon, body) macros[key] = {icon = icon, body = body} end
    env.GetMacroInfo = function(key) return key, macros[key].icon, macros[key].body end
    env.EditMacro = function(key, name, icon, body)
        edits[#edits + 1] = key
        assert(key == name and macros[key], "only the sequence's own macro is rewritten")
        macros[key].icon, macros[key].body = icon, body
    end
    env.DeleteMacro = function() error("macros are never deleted on load") end
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name, ...)
        local frame = create(kind, name, ...)
        if kind == "Button" then
            frame.RegisterForClicks = function() end
            function frame:SetAttribute(key, value) self[key] = value end
            function frame:GetAttribute(key) return self[key] end
        end
        return frame
    end
    env.SecureHandlerWrapScript = function() end
    addon.char.rotations = {
        {key = "NRFRot1", label = "Alt", resetMode = "none", steps = {{name = "Zorn"}}, body = "/older still"},
        {key = "NRFRot2", label = "Neu", resetMode = "none", steps = {{name = "Zorn"}}, macroFormat = 2, body = "/something"},
    }
    addon.char.rotationSerial = 2
    addon.InitializeRotation()
    assert(macros.NRFRot1.body == "/nq\n/click NRFSequenceNRFRot1", macros.NRFRot1.body)
    assert(macros.NRFRot2.body == "/hand edited", "a current sequence keeps a hand-edited macro")
    assert(#edits == 1 and edits[1] == "NRFRot1", table.concat(edits, ","))
    for key, body in pairs(untouched) do
        if key ~= "NRFRot1" then assert(macros[key].body == body, key .. " must stay as it is") end
    end
    local records = addon.db.rotationStore.MAGE.specs[62]
    assert(records[1].macroFormat == addon.RotationCompiler.MACRO_FORMAT)
    local IsAddonMacro = addon.RotationCompiler.IsAddonMacro
    for _, key in ipairs({"NRFRot1", "NRFRot12", "BuddyRot7"}) do assert(IsAddonMacro(key), key) end
    for _, key in ipairs({"NRFRotation1", "MyNRFRot1", "NRFRot", "NRFRot1x", "BuddyRot", "nrfrot1", ""}) do
        assert(not IsAddonMacro(key), tostring(key))
    end
end

-- Aurora Kompakt takes the Aurora Gold colours; the saved colour variant itself is never rewritten.
do
    local function variantOf(ui)
        local env, namespaces, _, _, project = run(120105, { storage = { NoRushFlowDB = { Retail = { ui = ui } }, NoRushFlowCharDB = {} } })
        return project.auroraVariant, env.NoRushFlowDB.Retail.ui.auroraVariant
    end
    local active, saved = variantOf({ auroraVariant = "dark", kompakt = { enabled = true } })
    assert(active == "gold" and saved == "dark", "preset on: gold colours, saved variant untouched")
    active, saved = variantOf({ auroraVariant = "dark", kompakt = { enabled = false } })
    assert(active == "gold" and saved == "dark", "an old saved off switch changes nothing: gold, saved variant untouched")
    assert(variantOf({ kompakt = { enabled = true } }) == "gold")
    assert(variantOf({}) == "gold", "the compact UI is always on")
    -- The compact font goes to every NoRushFlow font setting only while the preset is on.
    local function fontOf(ui)
        local _, _, _, _, project = run(120105, { storage = { NoRushFlowDB = { Retail = { ui = ui } }, NoRushFlowCharDB = {} } })
        return project.PresetFontFile
    end
    local file = fontOf({ kompakt = { enabled = true } })
    assert(file and file:find("FiraSansCondensed", 1, true), "preset on: Fira")
    assert(fontOf({ kompakt = { enabled = false } }) ~= nil and fontOf({}) ~= nil, "always on: Fira")
end

-- Rotations belong to class and specialization: a second character of the same class and spec
-- sees them, another spec starts empty and the old per-character list is migrated, not deleted.
do
    local specID = 62
    local function login(account, character, class)
        local env, namespaces, fire = run(120105, { storage = { NoRushFlowDB = account, NoRushFlowCharDB = character } })
        env.UnitClass = function() return class, class end
        env.GetSpecializationInfo = function() return specID end
        local macros = {}
        local addon = namespaces.NRF
        addon.Bars.MacroLookup = function(key) return macros[key] and key or nil, macros[key] and "character" or "missing" end
        env.CreateMacro = function(key, icon, body) macros[key] = { icon = icon, body = body } end
        env.GetMacroInfo = function(key) return key, macros[key].icon, macros[key].body end
        local create = env.CreateFrame
        env.CreateFrame = function(kind, name, ...)
            local frame = create(kind, name, ...)
            if kind == "Button" then
                frame.RegisterForClicks = function() end
                function frame:SetAttribute(key, value) self[key] = value end
                function frame:GetAttribute(key) return self[key] end
            end
            return frame
        end
        env.SecureHandlerWrapScript = function() end
        return env, addon, macros, fire
    end
    local envA, addonA, macrosA = login(nil, nil, "MAGE")
    local oldList = {{ key = "NRFRot1", label = "Alt", resetMode = "none", steps = {{name = "Zorn"}} }}
    addonA.char.rotations, addonA.char.rotationSerial = oldList, 1
    addonA.InitializeRotation()
    local store = addonA.db.rotationStore.MAGE
    assert(#store.specs[62] == 1 and store.specs[62][1].key == "NRFRot1" and store.serial >= 1)
    assert(macrosA.NRFRot1 and #addonA.char.rotations == 1 and addonA.char.rotationsMigrated)
    local accountA = envA.NoRushFlowDB

    -- Character B of the same class and spec uses A's sequence and recreates the macro.
    local envB, addonB, macrosB = login(accountA, nil, "MAGE")
    addonB.InitializeRotation()
    assert(addonB.db.rotationStore.MAGE.specs[62][1].label == "Alt" and macrosB.NRFRot1)
    assert(#addonB.db.rotationStore.MAGE.specs[62] == 1)

    -- A specialization switch swaps the list without errors and leaves the stored lists intact.
    local envS, addonS, _, fireS = login(accountA, nil, "MAGE")
    addonS.InitializeRotation()
    specID = 63
    fireS("PLAYER_SPECIALIZATION_CHANGED")
    assert(#addonS.db.rotationStore.MAGE.specs[62] == 1 and addonS.db.rotationStore.MAGE.specs[63])
    specID = 62

    -- A different class does not see it.
    local _, addonC = login(accountA, nil, "WARRIOR")
    addonC.InitializeRotation()
    assert(not addonC.db.rotationStore.WARRIOR.specs[62] or #addonC.db.rotationStore.WARRIOR.specs[62] == 0)

    -- Another character brings a conflicting macro name: its sequence is kept under a new key.
    local _, addonD = login(accountA, nil, "MAGE")
    addonD.char.rotations = {{ key = "NRFRot1", label = "Anders", resetMode = "none", steps = {{name = "Frost"}} }}
    addonD.InitializeRotation()
    local list = addonD.db.rotationStore.MAGE.specs[62]
    assert(#list == 2 and list[2].label == "Anders" and list[2].key ~= "NRFRot1")
end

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
assert(not skipped.NRF and not skipped.UI)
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

-- NoRushFlow keeps priority over BuddyRotation: the rotation module runs and copies the
-- standalone sequences once per macro key without touching the standalone data.
for _, client in ipairs({ 16001, 120105 }) do
    local flavor = client == 16001 and "Forever" or "Retail"
    local standaloneData = { rotations = { { key = "BuddyRot5" } }, rotationSerial = 5 }
    local rotated, namespaces, fire, _, project = run(client, {
        active = { BuddyRotation = true },
        storage = {
            NoRushFlowDB = { [flavor] = { ui = { enabled = false } } },
            NoRushFlowCharDB = {},
            BuddyRotationCharDB = standaloneData,
        },
    })
    local addon = namespaces.NRF
    local mine = rotated.NoRushFlowCharDB[flavor].buddy
    assert(#mine.rotations == 1 and mine.rotations[1].key == "BuddyRot5" and mine.rotationSerial == 5)
    assert(mine.rotations[1] ~= standaloneData.rotations[1] and #standaloneData.rotations == 1)
    assert(addon.rotationClaim and rotated.SlashCmdList.NRFROTATION == addon.rotationClaim,
        "NoRushFlow must claim the rotation before BuddyRotation's login handler runs")
    local disabled
    rotated.C_AddOns.DisableAddOn = function(name) disabled = name end
    assert(addon.DisableOlderBuddy() and disabled == "BuddyRotation",
        "an older BuddyRotation that took the rotation must be switched off")
    -- Setup switches an active BuddyRotation off; without it nothing is touched.
    disabled = nil
    assert(project.DisableBuddyRotation() and disabled == "BuddyRotation")
    local touched
    local idleEnv, _, _, _, idleProject = run(client, { storage = { NoRushFlowDB = { [flavor] = { ui = { enabled = false } } }, NoRushFlowCharDB = {} } })
    idleEnv.C_AddOns.DisableAddOn = function() touched = true end
    assert(not idleProject.DisableBuddyRotation() and not touched)
    local started = 0
    addon.InitializeRotation = function() started = started + 1 end
    addon.InitializeGatherHighlight = nil
    addon.CreateMinimap = function() end
    addon.StartLayout = function() end
    fire("PLAYER_LOGIN")
    assert(started == 1, "NoRushFlow must start its rotation next to BuddyRotation")
end

local standaloneData = { rotations = { { key = "BuddyRot5" } }, rotationSerial = 5 }
local rotated = run(16001, {
    active = { BuddyRotation = true },
    storage = {
        NoRushFlowDB = { Forever = { ui = { enabled = false } } },
        NoRushFlowCharDB = char,
        BuddyRotationCharDB = standaloneData,
    },
})
assert(#char.Forever.buddy.rotations == 2 and char.Forever.buddy.rotations[2].key == "BuddyRot5")
assert(rotated.NoRushFlowDB.Forever.ui.enabled == false)
rotated.SlashCmdList.NRFUI("off")

-- Open the whole /nrf menu through the real TOC load order. Locales load after
-- the shared files, so anything captured at load time would still be missing.
local function checkMenu(interface, enabled)
    local flavor = interface == 16001 and "Forever" or "Retail"
    local env, namespaces = run(interface, {storage={
        NoRushFlowDB={[flavor]={buddy={enabled={bars=enabled,characters=false,delves=false,omnium=false,
            transmog=false,meters=false,mail=false,consumables=false,rings=false}}}}
    }})
    local created = {}
    env.CreateFrame = function(kind, _, parent)
        local frame = widget(kind)
        frame.parent = parent
        created[#created + 1] = frame
        return frame
    end
    env.CreateFont = function() return widget("Font") end
    env.UIParent, env.UISpecialFrames = widget("Frame"), {}
    namespaces.NRF.Toggle()
    local addon, labels, buttons, content = namespaces.NRF, {}, {}, {}
    for _, frame in ipairs(created) do
        local label = rawget(frame, "label")
        if label then labels[label] = true end
        if label and frame.kind=="Button" then
            local group = frame.parent==addon.panel and buttons or content
            group[label]=frame
        end
    end
    for _, label in ipairs({ "5", "10", "20", "-", "+", "Off", "Open rotation", "Reload interface" }) do
        assert(labels[label], interface .. " menu is missing " .. label)
    end
    assert(interface ~= 16001 or labels["Herbs / Ore: Off"])
    local modules = content["Action bar templates"].parent
    local bars = enabled and addon.Bars.menuButton.parent or content.Modules.parent
    local ui = content["20"].parent.parent
    assert(modules.shown and not bars.shown and not ui.shown)
    buttons["UI options"].scripts.OnClick()
    assert(ui.shown and not modules.shown and not bars.shown)
    buttons["Action bars"].scripts.OnClick()
    assert(bars.shown and not modules.shown and not ui.shown)
    assert(buttons["Open rotation"].shown and buttons["Reload interface"].shown)
    buttons.Modules.scripts.OnClick()
    assert(modules.shown and not bars.shown and not ui.shown)
    env.SlashCmdList.NRFMENU("bars")
    assert(bars.shown and addon.panel.shown)
    if enabled then
        assert(addon.db.bars.automatic)
        addon.Bars.menuButton.scripts.OnClick()
        assert(not addon.db.bars.automatic)
        addon.Toggle()
        env.SlashCmdList.NRFBARS("")
        assert(bars.shown and addon.panel.shown and not addon.db.bars.automatic)
    else
        content.Modules.scripts.OnClick()
        assert(modules.shown and not bars.shown)
    end
    local setup = buttons["Open setup"]
    env.InCombatLockdown = function() return true end
    setup.scripts.OnClick()
    assert(addon.panel.shown and not namespaces.UI.welcome)
    env.InCombatLockdown = function() return false end
    env.GetPhysicalScreenSize = function() return 2560, 1440 end
    namespaces.UI.RunSetup = function() error("opening setup must not apply it") end
    setup.scripts.OnClick()
    local welcome = namespaces.UI.welcome
    assert(not addon.panel.shown and welcome.shown and welcome.setupButton.shown)
    welcome:Hide()
    addon.Toggle()
    setup.scripts.OnClick()
    assert(welcome.shown and not addon.panel.shown)
end
for _, interface in ipairs({ 120105, 16001 }) do
    checkMenu(interface, true)
    checkMenu(interface, false)
end

-- Start the whole HUD through the real TOC load order, with the group frames on
-- and off. A nil upvalue anywhere on this path leaves the player without frames.
for _, interface in ipairs({ 120105, 16001 }) do
    for _, groupFrames in ipairs({ true, false }) do
        local profile = interface == 16001 and "Forever" or "Retail"
        local env, namespaces = run(interface, {
            storage = { NoRushFlowDB = { [profile] = { ui = { groupFrames = groupFrames, positions = {} } } } },
        })
        local ui = namespaces.UI
        env.CreateFrame = function(kind) return widget(kind) end
        env.CreateFont = function() return widget("Font") end
        for _, name in ipairs({ "UIParent", "Minimap", "MinimapCluster", "GameTooltip", "PlayerFrame",
            "TargetFrame", "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" }) do
            env[name] = widget(name)
        end
        env.RegisterStateDriver, env.RegisterUnitWatch, env.hooksecurefunc = function() end, function() end,
            function() end
        env.C_Timer = { After = function() end, NewTicker = function() return widget("Ticker") end }
        env.UnitHealth, env.UnitHealthMax = function() return 1 end, function() return 1 end
        env.UnitPower, env.UnitPowerMax = function() return 1 end, function() return 1 end
        env.UnitPowerType = function() return 0, "MANA" end
        env.UnitClass = function() return "Druid", "DRUID" end
        env.UnitName = function() return "Test" end
        env.UnitLevel = function() return 80 end
        env.UnitExists, env.UnitIsPlayer = function() return false end, function() return false end
        env.UnitGroupRolesAssigned = function() return "NONE" end
        env.GetNumGroupMembers, env.IsInRaid = function() return 0 end, function() return false end
        env.GetGameTime = function() return 12, 0 end
        env.C_SpecializationInfo = { GetSpecialization = function() return 1 end }
        env.Enum = { PowerType = {} }
        env.UnitCastingInfo, env.UnitChannelInfo = function() end, function() end
        env.GetZoneText, env.GetSubZoneText = function() return "Zone" end, function() return "" end
        env.PowerBarColor, env.RAID_CLASS_COLORS = {}, {}
        local toast="1"
        if profile=="Forever" then
            env.C_CVar={GetCVar=function(name) if name=="showToastWindow" then return toast end end,
                SetCVar=function(name,value) if name=="showToastWindow" then toast=value end end}
        end
        ui.Start()
        assert(ui.started and ui.player and ui.target, profile .. " HUD did not start")
        assert((ui.group ~= nil) == groupFrames and (ui.raid ~= nil) == groupFrames)
        ui.ApplyLayout()
        env.SlashCmdList.NORUSHFLOW("ui raidtest 20")
        assert((ui.raidPreview ~= nil) == groupFrames, profile .. " raid preview")
        env.SlashCmdList.NORUSHFLOW("ui raidtest off")
        ui.ShowWelcome(true)
        assert(ui.welcome, profile .. " setup window")
        local options = namespaces.NRF.BuildUIOptions(widget("Frame"))
        if profile == "Forever" then
            local settings = env.NoRushFlowDB.Forever.ui
            assert(toast=="0" and options.toasts)
            for _, enabled in ipairs({true,false}) do
                options.toasts.GetChecked=function() return enabled end
                options.toasts.scripts.OnClick(options.toasts)
                assert(settings.blizzardToasts==enabled and toast==(enabled and "1" or "0"))
            end
            ui.welcome.framePicker.buttons.class.scripts.OnClick()
            assert(settings.unitFrameStyle == "class")
            options.framePicker.buttons.dark.scripts.OnClick()
            assert(settings.unitFrameStyle == "dark")
            ui.welcome.framePicker.buttons.flow.scripts.OnClick()
            assert(settings.unitFrameStyle == "flow")
            ui.welcome.cooldownPicker.buttons.auto.scripts.OnClick()
            assert(ui.GetCharacterSettings().cooldownMode == "auto")
            options.cooldownPicker.buttons.fill.scripts.OnClick()
            assert(ui.GetCharacterSettings().cooldownMode == "own")
            env.SlashCmdList.NORUSHFLOW("ui cdm off")
            assert(not ui.GetCharacterSettings().cooldownMode and settings.unitFrameStyle == "flow")
        else
            assert(not options.toasts)
            assert(not options.framePicker and not ui.welcome.framePicker)
            assert(not options.cooldownPicker and not ui.welcome.cooldownPicker)
        end
    end
end

-- The editor previews only what the edited default sequence still gets: a healing
-- sequence must not list damage spells.
do
    local env, namespaces = run(16001)
    namespaces.NRF.char = namespaces.NRF.char or {}
    namespaces.NRF.Bars = namespaces.NRF.Bars or {}
    namespaces.NRF.Bars.Number = function(value) return type(value) == "number" end
    namespaces.NRF.Bars.Text = function(value) return type(value) == "string" and value ~= "" end
    namespaces.NRF.Bars.Call = function(fn, ...) if fn then return fn(...) end end
    namespaces.NRF.RotationPresets = { Forever = { DRUID = {
        heal = 3, start = { once = { 1 }, cycle = { 2 } },
        { cycle = { 3 } }, { cycle = { 4 } },
        { cycle = { 5 }, heal = { cd = { 6 }, cycle = { 7 } } },
    } } }
    env.UnitClass = function() return "Druid", "DRUID" end
    env.UnitLevel = function() return 1 end
    env.GetSpellLevelLearned = function() return 20 end
    env.C_Spell = { GetSpellInfo = function(id) return { name = "S" .. id, iconID = id } end }
    env.GetTalentTabInfo = function(tree) return "Tree", "icon", tree == 1 and 5 or 0 end
    local function names(kind)
        local found = {}
        for _, spell in ipairs(namespaces.NRF.UpcomingRotationSpells({}, kind)) do found[#found + 1] = spell.name end
        return table.concat(found, " ")
    end
    assert(names("damage") == "S1 S2 S3", names("damage"))
    assert(names("heal") == "S6 S7", names("heal"))
    assert(names(nil) == "")
end

-- Extra action bar hints: only learned spells of the class, in list order.
do
    local env, namespaces = run(16001)
    namespaces.NRF.Bars = namespaces.NRF.Bars or {}
    namespaces.NRF.Bars.Text = function(value) return type(value) == "string" and value ~= "" end
    namespaces.NRF.RotationExtras = { Forever = { ROGUE = { { 1, "kick" }, { 2, "def" }, { 3, "move" } } } }
    env.UnitClass = function() return "Rogue", "ROGUE" end
    env.C_Spell = { GetSpellInfo = function(id) return { name = "S" .. id } end }
    local found = namespaces.NRF.ExtraRotationSpells({ { name = "S3", icon = 3 }, { name = "S1", icon = 1 }, { name = "X" } })
    assert(#found == 2 and found[1].name == "S1" and found[1].group == "kick" and found[2].name == "S3")
end

-- Tooltip font objects have no "Font" in their name and must still get the bundled font.
do
    local function font(path)
        local object = { path = path }
        function object:GetObjectType() return "Font" end
        function object:GetFont() return self.path, 12, "" end
        function object:SetFont(file) self.path = file return true end
        return object
    end
    for _, interface in ipairs({ 120105, 16001 }) do
        local chunk = assert(loadfile("Shared/Modules/Fonts.lua"))
        local env = setmetatable({ GetLocale = function() return "deDE" end, SlashCmdList = {},
            CreateFont = function() return font("probe") end,
            CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
            GameTooltipText = font("Fonts\\SomethingNew.ttf"), GameTooltipHeaderText = font("Fonts\\FRIZQT__.TTF"),
        }, { __index = _G })
        env._G = env
        if setfenv then setfenv(chunk, env) end
        local loader
        chunk("NoRushFlow", { Register = function(_, _, fn) loader = fn end })
        loader("NoRushFlow", {}, { account = { ui = {} } })
        assert(env.GameTooltipText.path:find("Inter-SemiBold", 1, true), interface .. " tooltip text font")
        assert(env.GameTooltipHeaderText.path:find("Inter-SemiBold", 1, true), interface .. " tooltip header font")
    end
end

-- After a specialization switch the NoRushFlow layout is selected again, but only for characters
-- that used it, outside combat, and while the option is on.
do
    local activated, popups, reloads, combat, active, handler, timers = {}, 0, 0, false, 3, nil, {}
    local messages = {}
    local character, ui = {}, {}
    local env = setmetatable({
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function(_, _, fn) handler = fn end } end,
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        InCombatLockdown = function() return combat end,
        Enum = { EditModePresetLayoutsMeta = { NumValues = 2 } },
        C_EditMode = {
            GetLayouts = function() return { activeLayout = active, layouts = { { layoutName = "AzerothBuddyUI" }, { layoutName = "Other" } } } end,
            SetActiveLayout = function(index) activated[#activated + 1] = index; active = index end,
        },
        StaticPopupDialogs = {}, StaticPopup_Show = function() popups = popups + 1 end,
        ReloadUI = function() reloads = reloads + 1 end,
    }, { __index = _G })
    local chunk = assert(loadfile("Retail/Modules/Setup/EditLayout.lua"))
    if setfenv then setfenv(chunk, env) end
    local loader
    chunk("NoRushFlow", { Register = function(_, _, fn) loader = fn end })
    local UI = { started = true, L = setmetatable({}, { __index = function(_, key) return key end }),
        GetCharacterSettings = function() return character end, Message = function(text) messages[#messages + 1] = text end }
    loader("NoRushFlow", UI, { account = { ui = ui } })
    local function switch()
        handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "player")
        active = 4
        handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
        while #timers > 0 do table.remove(timers, 1)() end
    end
    active = 4; switch()
    assert(#activated == 0, "a character that never used the layout stays untouched")
    active = 3; handler(nil, "PLAYER_ENTERING_WORLD")
    assert(character.usesLayout)
    -- The layout switch taints the action bars: it only happens together with the reload.
    local function accept()
        env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    end
    switch()
    assert(#activated == 0 and popups == 1, "the popup asks before switching")
    accept()
    assert(#activated == 1 and activated[1] == 3 and reloads == 1, "accepting switches and reloads at once")
    active = 4
    combat = true; switch(); assert(popups == 1)
    combat = false; handler(nil, "PLAYER_REGEN_ENABLED"); assert(popups == 2)
    accept(); assert(#activated == 2 and reloads == 2)
    active = 4
    ui.keepLayout = false; switch(); assert(popups == 2)
    ui.keepLayout = nil; handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "party1"); assert(#timers == 0)
    -- Late layout data (instance entry): the game applies the other layout only after the first look. One question.
    active = 3
    popups = 0
    handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "player")
    table.remove(timers, 1)()            -- 1.5 s later the old layout still reads as active: nothing to ask
    assert(popups == 0)
    active = 4                           -- the game's switch arrives
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
    assert(popups == 1, "asked as soon as the layout data changes")
    while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 1, "one question per switch")
    -- Combat: a chat hint at once, the question only after the fight.
    messages = {}
    active = 3
    handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "player")
    active = 4; combat = true
    while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 1 and #messages == 1, "hint in combat, no question")
    combat = false; handler(nil, "PLAYER_REGEN_ENABLED")
    assert(popups == 2, "the question follows after combat")
end

-- Aurora Kompakt on: a character whose active layout is another one (login, specialization) is offered
-- the layout "Aurora Kompakt", even if it never used a NoRushFlow layout. One question, reload only on the click.
-- The HUD moves the minimap only when the active Edit Mode layout does not flag it "default position" (Blizzard then
-- measures the free space for the right bars from the minimap: a first login on the "Modern" preset raised
-- "MultiBarRight:SetScale(): Scale must be > 0" once the HUD had put the minimap at the bottom).
do
    local active, systems, preset = 3, {}, nil
    local env = setmetatable({
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
        C_Timer = { After = function() end },
        Enum = { EditModePresetLayoutsMeta = { NumValues = 2 } },
        C_EditMode = { GetLayouts = function() return { activeLayout = active, layouts = { { layoutName = "Mine", systems = systems } } } end },
        EditModeManagerFrame = { layoutInfo = { layouts = { preset or { layoutName = "Modern", systems = { { system = 2, systemIndex = nil, isInDefaultPosition = true } } } } } },
    }, { __index = _G })
    local chunk = assert(loadfile("Retail/Modules/Setup/EditLayout.lua"))
    if setfenv then setfenv(chunk, env) end
    local loader
    chunk("NoRushFlow", { Register = function(_, _, fn) loader = fn end })
    local UI = { L = setmetatable({}, { __index = function(_, key) return key end }),
        GetCharacterSettings = function() return {} end, Message = function() end }
    loader("NoRushFlow", UI, { account = { ui = {} } })
    systems = { { system = 2, isInDefaultPosition = false }, { system = 13, isInDefaultPosition = true } }
    assert(UI.MinimapMayMove() == true, "own layout, minimap not default: the HUD may move it")
    systems[1].isInDefaultPosition = true
    assert(UI.MinimapMayMove() == false, "minimap flagged default: the HUD leaves it")
    active = 1
    assert(UI.MinimapMayMove() == false, "Blizzard preset (Modern): default flags, minimap stays")
    active = 9
    assert(UI.MinimapMayMove() == false, "unknown layout: nothing is moved")
end

do
    local rebuilt
    local activated, popups, reloads, combat, active, handler, timers = {}, 0, 0, false, 3, nil, {}
    local character, ui = {}, {}
    local env = setmetatable({
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function(_, _, fn) handler = fn end } end,
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        InCombatLockdown = function() return combat end,
        Enum = { EditModePresetLayoutsMeta = { NumValues = 2 } },
        C_EditMode = {
            GetLayouts = function() return { activeLayout = active, layouts = {
                { layoutName = "NoRushFlow", systems = { stale = rebuilt ~= true } }, { layoutName = "Aurora Kompakt", systems = {} } } } end,
            SetActiveLayout = function(index) activated[#activated + 1] = index; active = index end,
        },
        StaticPopupDialogs = {}, StaticPopup_Show = function() popups = popups + 1 end,
        ReloadUI = function() reloads = reloads + 1 end,
    }, { __index = _G })
    local chunk = assert(loadfile("Retail/Modules/Setup/EditLayout.lua"))
    if setfenv then setfenv(chunk, env) end
    local loader
    -- "NoRushFlow" is the old Aurora setup layout (flagged default) until the compact layout replaces it;
    -- an "Aurora Kompakt" layout of an earlier version stays the target meanwhile.
    local addon = { Register = function(_, _, fn) loader = fn end, KompaktModel = {
        LAYOUT_NAME = "NoRushFlow", IsLegacyLayout = function(name) return name == "Aurora Kompakt" end,
        StaleDefaults = function(systems) return systems and systems.stale and { "0/4" } or {} end } }
    chunk("NoRushFlow", addon)
    local UI = { started = true, L = setmetatable({}, { __index = function(_, key) return key end }),
        GetCharacterSettings = function() return character end, Message = function() end,
        Kompakt = { active = false } }
    loader("NoRushFlow", UI, { account = { ui = ui } })
    local function login()
        handler(nil, "PLAYER_ENTERING_WORLD")
        while #timers > 0 do table.remove(timers, 1)() end
    end
    -- Preset off: nothing happens for a character that never used the layout.
    login()
    assert(popups == 0 and not UI.KompaktLayoutOffered())
    -- Preset on, other layout active (never used one): the question comes, nothing is switched yet.
    UI.Kompakt.active = true
    assert(UI.KompaktLayoutOffered())
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
    login()
    assert(popups == 1 and #activated == 0 and reloads == 0, "asks first, no switch without a click")
    -- In combat: no question and no switch.
    combat = true
    UI.RestoreEditLayout()
    assert(popups == 1 and #activated == 0)
    combat = false
    env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    assert(#activated == 1 and activated[1] == 4 and reloads == 1, "the click selects Aurora Kompakt and reloads")
    assert(not UI.KompaktLayoutOffered(), "already active: nothing offered")
    -- Already on the right layout: no question.
    popups = 0
    login(); UI.RestoreEditLayout()
    assert(popups == 0)
    -- Dungeon entry / specialization: the game puts the other layout back, a loading screen follows: asked again.
    active = 3
    login()
    assert(popups == 1, "after a loading screen the wrong layout is offered again")
    login()
    assert(popups == 1, "one question while it stays unanswered")
    active = 4; login(); active = 3; handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
    while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 2, "a layout update alone also triggers the check")
    -- The old Aurora setup layout "NoRushFlow" (default flags) is never taken for the compact layout; once the
    -- compact layout was built under that name, characters on the legacy "Aurora Kompakt" are moved over.
    popups, activated = 0, {}
    active = 3                               -- the old stale "NoRushFlow": target is the legacy layout (index 4)
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end
    env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    assert(activated[1] == 4, "stale NoRushFlow is not the target")
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end -- (the reload resets the state)
    rebuilt, activated, popups = true, {}, 0 -- the compact layout now carries the name "NoRushFlow"
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 1, "a character on the legacy Aurora Kompakt is offered the new layout")
    env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    assert(activated[1] == 3, "moved to NoRushFlow")
end

local _, unsupported = run(11508)
assert(not unsupported.UI and not unsupported.NRF)
print("NoRushFlow: Retail / Forever, UI off, legacy and standalone ownership, SavedVariables pass.")
