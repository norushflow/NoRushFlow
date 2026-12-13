-- Drive the Forever HUD with simulated native events. No saved game data.
local frames, combat, target, grouped, casting, focus, power, health = {}, false, false, false, false, false, 100, 100
local harmful, restricted, cursor, keyboard, external, secret = false, false, nil, nil, false, {}
local targetingSelf, maxPower = false, 100
local retry
local function frame()
    local f = {alpha = 1, shown = true, events = {}}
    function f:SetScript(name, callback) self[name] = callback end
    function f:RegisterEvent(event)
        if event == "UPDATE_VEHICLE_ACTIONBAR" or event == "UNIT_SPELLCAST_EMPOWER_START" then
            error("optional event not available")
        end
        self.events[event] = true
    end
    function f:RegisterUnitEvent(event, unit) assert(unit == "player"); self:RegisterEvent(event) end
    function f:SetAllPoints(other) self.anchor = other end
    function f:IsVisible() return self.shown end
    function f:IsShown() return self.shown end
    function f:IsMouseOver(top, bottom, left, right)
        assert(top >= 16 and bottom == -top and left == -top and right == top)
        return self.inside
    end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a)
        assert(a >= 0 and a <= 1)
        self.alpha = a
    end
    return f
end
local UI = {player = frame(), target = frame(), targettarget = frame(), combatAnchor = frame(), Public = function(v) return v ~= secret end}
UI.target.shown, UI.targettarget.shown = false, false
function UI.Foreign(f, action)
    if not f or f.forbidden then return false end
    return pcall(action, f)
end
local env = setmetatable({
    CreateFrame = function() local f = frame(); frames[#frames + 1] = f; return f end,
    RegisterStateDriver = function(f, name, condition)
        assert(not combat, "state driver changed in combat")
        assert(name == "visibility" and condition:find("petbattle"))
        f.driver = condition
        if f == UI.pet then
            f.shown = not condition:find(",combat",1,true)
        elseif f == UI.player then
            assert(condition:find("vehicleui"))
            f.shown = not condition:find("%[combat%]") or (condition:find("@target") and target) or grouped
        else
            assert(f == UI.target or f == UI.targettarget)
            assert(condition:find(f == UI.target and "@target,exists" or "@targettarget,exists", 1, true))
            f.shown = target and not condition:find(",combat", 1, true)
        end
    end,
    InCombatLockdown = function() return combat end,
    IsInGroup = function() return grouped end,
    UnitExists = function(unit) if unit == "target" then return target end return focus end,
    UnitIsUnit = function(a,b) assert(a == "target" and b == "player"); return targetingSelf end,
    UnitAffectingCombat = function() return combat end,
    UnitIsDeadOrGhost = function() return false end,
    UnitCastingInfo = function() if casting then return "Cast" end end,
    UnitChannelInfo = function() return nil end,
    UnitHealth = function() return health end, UnitHealthMax = function() return 100 end,
    UnitPowerType = function() return 0 end,
    UnitPower = function() return power end, UnitPowerMax = function() return maxPower end,
    C_Secrets = {ShouldAurasBeSecret = function() return restricted end},
    C_UnitAuras = {GetAuraDataByIndex = function(unit, index, filter)
        assert(not restricted and not combat and unit == "player" and index == 1 and filter == "HARMFUL")
        return harmful
    end},
    C_AddOns = {IsAddOnLoaded = function(name) return external and name == "Dominos" end},
    C_Timer = {After = function(delay, fn) assert(delay == .25); retry = fn end},
    GetCursorInfo = function() return cursor end, GetCurrentKeyBoardFocus = function() return keyboard end,
    MainActionBar = frame(), MultiBarBottomLeft = frame(), MultiBarBottomRight = frame(),
    StanceBar = frame(), StanceBarFrame = frame(),
    MultiCastActionBarFrame=frame(), TotemFrame=frame(), MultiCastFlyoutFrame=frame(),
    PetActionBar=frame(), MultiBarRight = frame(), BagsBar = frame(), EditModeManagerFrame = frame(),
    ChatFrame1 = frame(), ChatFrame1Background = frame(),
}, {__index = _G})
env._G = env
env.EditModeManagerFrame.shown = false
env.MultiCastFlyoutFrame.shown=false
local food, moved = frame(), frame()
food.defaultAnchor, food.handle, moved.handle = true, frame(), frame()
food.handle.shown, moved.handle.shown = false, false
local project = {foreverConsumableBars = {food, moved}}
local db = {}
function project.Register(client, name, init)
    assert(client == "Forever" and name == "UI")
    init("NoRushFlow", UI, {account = {ui = db}})
end
local path = "Forever/Modules/HUD/Visibility.lua"
local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
chunk("NoRushFlow", project)
UI.StartVisibility()
UI.StartVisibility()
local watcher, hover = frames[1], frames[2]
assert(#frames == 2 and hover.anchor == UI.player)
local function send(event, name)
    assert(watcher.events[event], event)
    watcher:OnEvent(event, name)
end
local function wait(t)
    if watcher.OnUpdate then watcher:OnUpdate(t) end
end
local function awake()
    assert(UI.player.shown and UI.player.alpha == 1 and env.MainActionBar.alpha == 1 and food.alpha == 1 and moved.alpha == 1)
    if not combat and UI.player.driver then
        assert(UI.player.driver == "[petbattle] hide; [vehicleui] hide; show")
    end
end
local function barsOnly()
    wait(5)
    assert(UI.player.shown and UI.player.alpha == 1 and env.MainActionBar.alpha == 0 and food.alpha == 0)
    assert(env.StanceBar.alpha == 0 and env.StanceBarFrame.alpha == 0)
end
local function rest()
    wait(2.95)
    awake()
    wait(.13)
    assert(UI.player.shown and env.MainActionBar.alpha > .30 and env.MainActionBar.alpha < 1)
    wait(.1)
    assert(not UI.player.shown)
    assert(env.StanceBar.alpha == 0 and env.StanceBarFrame.alpha == 0, "aura and stealth bars must rest")
    for _, row in ipairs({env.MainActionBar, env.MultiBarBottomLeft, env.MultiBarBottomRight, env.MultiBarRight, env.BagsBar, env.PetActionBar, env.MultiCastActionBarFrame, env.TotemFrame, food, moved}) do
        assert(row.alpha == 0)
    end
    assert(env.ChatFrame1.alpha == 1 and env.ChatFrame1Background.alpha == 1)
end
UI.combatAnchor.inside = true -- Edit Mode moved the actual bars away from this spot.
rest()
moved.inside = true; wait(.005); awake()
assert(env.ChatFrame1Background.alpha == 1)
moved.inside = false; rest()
UI.combatAnchor.inside = false
env.BagsBar.inside = true; wait(.005); awake()
assert(env.BagsBar.alpha == 1 and env.MultiBarRight.alpha == 1)
env.BagsBar.inside = false; rest()
env.StanceBar.inside = true; wait(.005); awake()
assert(env.StanceBar.alpha == 1 and env.StanceBarFrame.alpha == 1)
env.StanceBar.inside = false; rest()

-- A self-target may be selected while the player is already hidden. Only
-- secure state drivers can bring the unit buttons back on a surprise pull.
target, targetingSelf = true, true
send("PLAYER_TARGET_CHANGED")
assert(not UI.player.shown and not UI.target.shown and not UI.targettarget.shown)
assert(UI.target.driver:find(",combat") and UI.targettarget.driver:find(",combat"))
env.MainActionBar.inside = true; wait(.005); awake()
assert(not UI.target.shown and not UI.targettarget.shown)
env.MainActionBar.inside = false; rest()
combat = true
UI.player.shown, UI.target.shown, UI.targettarget.shown = true, true, true
send("PLAYER_REGEN_DISABLED"); awake()
targetingSelf = false
send("PLAYER_TARGET_CHANGED"); awake()
assert(UI.target.shown and UI.targettarget.shown)
combat = false; send("PLAYER_REGEN_ENABLED"); awake()
if retry then retry(); retry = nil end
assert(UI.target.driver == "[petbattle] hide; [@target,exists] show; hide")
assert(UI.targettarget.driver == "[petbattle] hide; [@targettarget,exists] show; hide")
targetingSelf = true; send("PLAYER_TARGET_CHANGED"); rest()
targetingSelf = false; send("PLAYER_TARGET_CHANGED"); awake()
assert(UI.target.shown and UI.targettarget.shown)
targetingSelf = secret; send("PLAYER_TARGET_CHANGED"); wait(4); awake()
targetingSelf = true; send("PLAYER_TARGET_CHANGED"); rest()
UI.SetQuietMode(false); awake()
assert(UI.target.shown and UI.targettarget.shown)
target, targetingSelf = false, false; UI.SetQuietMode(true); rest()
UI.partyPreview={IsShown=function() return true end}
UI.PartyPreviewChanged(); awake()
UI.partyPreview=nil
UI.PartyPreviewChanged(); rest()
target = true; send("PLAYER_TARGET_CHANGED"); awake()
wait(5); awake()
env.UnitIsFriend=function() return true end
env.UnitCanAttack=function() return false end
env.UnitIsPlayer=function() return false end
send("PLAYER_TARGET_CHANGED"); barsOnly()
env.UnitIsPlayer=function() return true end
send("PLAYER_TARGET_CHANGED"); awake()
target = false; send("PLAYER_TARGET_CHANGED"); wait(3.08)
assert(env.MainActionBar.alpha < 1 and UI.player.shown)
target = true; send("PLAYER_TARGET_CHANGED"); awake()
target = false; send("PLAYER_TARGET_CHANGED"); rest()
combat = true
assert(UI.player.driver:find("%[combat%]"))
UI.player.shown = true -- native combat driver
send("PLAYER_REGEN_DISABLED"); awake()
assert(env.MultiCastActionBarFrame.alpha==1 and env.TotemFrame.alpha==1)
assert(env.StanceBar.alpha==1 and env.StanceBarFrame.alpha==1)
assert(not watcher.OnUpdate)
health = secret; send("UNIT_HEALTH"); awake()
combat = false; health = 90; send("PLAYER_REGEN_ENABLED")
if retry then retry(); retry = nil end
barsOnly()
assert(env.MultiCastActionBarFrame.alpha==0 and env.TotemFrame.alpha==0)
env.MultiCastActionBarFrame.inside=true;wait(.01);awake()
assert(env.MultiCastActionBarFrame.alpha==1 and env.TotemFrame.alpha==1)
env.MultiCastActionBarFrame.inside=false
env.MultiCastFlyoutFrame.shown=true;wait(5);awake()
env.MultiCastFlyoutFrame.shown=false
health, power = 100, 70; send("UNIT_HEALTH")
barsOnly()
power = 100; send("UNIT_POWER_UPDATE"); rest()
power, maxPower = secret, 0; send("UNIT_MAXPOWER"); barsOnly()
power = 0; send("UNIT_POWER_UPDATE"); rest()
power, maxPower = 100, 100; send("UNIT_MAXPOWER")
casting = true; send("UNIT_SPELLCAST_START"); awake()
send("UNIT_SPELLCAST_STOP"); assert(retry and not watcher.OnUpdate)
casting = false; retry(); retry = nil; rest()
send("ADDON_LOADED", "Blizzard_StoreUI")
assert(not UI.player.shown, "loading unrelated tools must not restart the idle timer")
grouped = true; send("GROUP_ROSTER_UPDATE"); wait(5); awake()
grouped = false; send("GROUP_ROSTER_UPDATE"); rest()
focus = true; send("PLAYER_FOCUS_CHANGED"); awake()
focus = false; send("PLAYER_FOCUS_CHANGED"); rest()
harmful = true; send("UNIT_AURA"); barsOnly()
harmful, restricted = false, true; send("UNIT_AURA"); barsOnly()
restricted = false; send("UNIT_AURA"); rest()
env.C_Secrets = nil
harmful = true; send("UNIT_AURA"); barsOnly()
harmful = false; send("UNIT_AURA"); rest()
env.issecretvalue = function(value) return value == secret end
env.C_Secrets = {}
local auraReads = 0
env.C_UnitAuras.GetAuraDataByIndex = function() auraReads = auraReads + 1; error("no predicate") end
local icon = frame()
env.DebuffFrame = {auraFrames = {icon}}
send("UNIT_AURA"); barsOnly()
icon.shown = false; send("UNIT_AURA"); rest()
assert(auraReads == 0)
env.IsInGroup = nil
env.GetNumGroupMembers = function() return grouped and 2 or 0 end
grouped = true; send("GROUP_ROSTER_UPDATE"); wait(4); awake()
grouped = false; send("GROUP_ROSTER_UPDATE"); rest()
health = secret; send("UNIT_HEALTH"); barsOnly()
health = 100; send("UNIT_HEALTH"); rest()
hover.inside = true; wait(.06); awake()
hover.inside = false; rest()
env.MultiBarBottomRight.inside = true; wait(.06); awake()
env.MultiBarBottomRight.inside = false; rest()
env.EditModeManagerFrame.shown = true; wait(.06); awake()
env.EditModeManagerFrame.shown = false; rest()
cursor = "spell"; wait(.06); awake()
cursor, keyboard = nil, true; wait(4); awake()
env.ChatEdit_GetActiveWindow = function() return keyboard end
rest()
env.ChatEdit_GetActiveWindow = nil
keyboard = nil; hover.inside=true;wait(.01);hover.inside=false;rest()
food.handle.shown = true; wait(.06); awake()
food.handle.shown = false; rest()
env.HasOverrideActionBar = function() return true end
send("UPDATE_OVERRIDE_ACTIONBAR"); wait(5); awake()
env.HasOverrideActionBar = nil; send("UPDATE_OVERRIDE_ACTIONBAR"); rest()
env.MultiBarBottomRight.inside = secret; wait(.06); awake()
env.MultiBarBottomRight.inside = false; rest()
env.MultiBarBottomRight.alpha = .55
UI.SetQuietMode(false); wait(5); awake()
assert(db.quietMode == false and env.MultiBarBottomRight.alpha == .55 and not watcher.OnUpdate)
UI.SetQuietMode(true); wait(3.08)
assert(env.MultiBarBottomRight.alpha < .55)
env.MultiBarBottomRight.alpha = .69
wait(.2)
UI.SetQuietMode(false)
assert(env.MultiBarBottomRight.alpha == .69, "do not override an external change during the fade")
env.MultiBarBottomRight.alpha = .55
UI.SetQuietMode(true); rest()
UI.pet=frame()
env.UnitExists=function(unit) return unit=="pet" end
env.UnitHealth=function(unit) return unit=="pet" and 80 or 100 end
send("UNIT_HEALTH","pet"); barsOnly()
assert(UI.pet.shown)
env.UnitHealth=function() return 100 end
send("UNIT_HEALTH","pet"); rest()
assert(not UI.pet.shown and env.PetActionBar.alpha==0)
env.PetActionBar.inside=true;wait(.01);awake()
assert(UI.pet.shown and env.PetActionBar.alpha==1)
env.PetActionBar.inside=false;rest()
external = true; send("ADDON_LOADED", "Dominos"); awake()
assert(env.MultiBarBottomRight.alpha == .55)
UI.SetQuietMode(false)
assert(env.MultiBarBottomRight.alpha == .55, "restore exact incoming alpha")
external = true; UI.SetQuietMode(true); wait(4)
assert(not UI.player.shown and env.MainActionBar.alpha == 1 and env.MultiBarBottomRight.alpha == .55)
UI.SetQuietMode(false); awake()
-- A quiet fade is layered on top of the CDM dock's resting opacity.
external=false
UI.cooldownFrames={frame()}
UI.SetCooldownBarOpacity(true)
local function subdued()
    assert(env.MainActionBar.alpha==.25 and env.MultiBarBottomLeft.alpha==.25 and env.MultiBarBottomRight.alpha==.25)
    assert(env.MultiBarRight.alpha==1 and env.PetActionBar.alpha==1)
end
subdued()
UI.SetQuietMode(true);wait(4)
assert(env.MainActionBar.alpha==0 and UI.cooldownFrames[1].alpha==0)
assert(env.StanceBar.alpha==0)
combat=true
send("PLAYER_REGEN_DISABLED");subdued()
assert(env.StanceBar.alpha==1, "stance bar must not inherit the 25% action bar opacity")
assert(UI.cooldownFrames[1].alpha==1,"cooldowns must wake on a surprise pull")
env.MainActionBar.alpha=1
send("UPDATE_BONUS_ACTIONBAR");subdued()
combat=false
send("PLAYER_REGEN_ENABLED");subdued()
UI.SetQuietMode(false);subdued()
UI.SetCooldownBarOpacity(false)
UI.cooldownFrames=nil
assert(env.MainActionBar.alpha==1 and env.MultiBarBottomLeft.alpha==1 and env.MultiBarBottomRight.alpha==.55)
print("test_forever_visibility: ok")
