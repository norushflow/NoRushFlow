-- Retail nameplate skin: flat fills, Aurora colours, hooks survive Blizzard's relayout.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local env = setmetatable({}, {__index = _G})
env.hooksecurefunc = function(target, name, post)
    if type(target) == "string" then target, name, post = env, target, name end
    local original = target[name]
    target[name] = function(...) original(...); post(...) end
end
local function texture()
    local t = {alpha = 1, color = {}, shown = true}
    function t:SetAllPoints() end
    function t:SetPoint() end
    function t:SetHeight() end
    function t:SetWidth() end
    function t:SetColorTexture(r, g, b, a) self.color = {r, g, b, a} end
    function t:SetTexture(path) self.path = path end
    function t:SetVertexColor(r, g, b) self.vertex = {r, g, b} end
    function t:GetVertexColor() return unpack(self.vertex or {1, 1, 1}) end
    function t:SetAlpha(a) self.alpha = a end
    function t:IsShown() return self.shown end
    return t
end
local function statusBar()
    local bar = {fill = texture(), color = {1, 0, 0}, made = {}}
    function bar:CreateTexture() local t = texture(); self.made[#self.made + 1] = t; return t end
    function bar:SetStatusBarColor(r, g, b) self.color = {r, g, b}; self.fill.vertex = {r, g, b} end
    function bar:GetStatusBarColor() return unpack(self.color) end
    function bar:SetStatusBarTexture(asset) self.fill.path = asset end
    function bar:GetStatusBarTexture() return self.fill end
    return bar
end
local health, cast = statusBar(), statusBar()
health.barTexture, health.bgTexture, health.deselectedOverlay, health.selectedBorder = health.fill, texture(), texture(), texture()
health.selectedBorder.shown = false
function health:UpdateSelectionBorder() end
cast.Background = texture()
local unit = {healthBar = health, HealthBarsContainer = {healthBar = health}, CastBarsContainer = {castBar = cast}}
function unit:IsForbidden() return false end
function unit:UpdateAnchors() health.barTexture:SetTexture("atlas") end
env.NamePlateDriverFrame = {OnNamePlateAdded = function() end}
env.C_NamePlate = {GetNamePlateForUnit = function(token)
    assert(token:match("^nameplate%d+$"), "Player/pet name are not valid arguments")
    return {UnitFrame = unit}
end, GetNamePlates = function() return {} end}
env.CompactUnitFrame_UpdateHealthColor = function() end

local loader
local nrf = {Register = function(target, component, load) assert(target == "Retail" and component == "UI") loader = load end}
local chunk = setfenv and setfenv(assert(loadfile("Retail/Modules/Nameplates.lua")), env)
    or assert(loadfile("Retail/Modules/Nameplates.lua", "t", env))
chunk("NoRushFlow", nrf)
local pal = {hostile = {.86, .34, .32}, accent = {1, .7, 0}, pet = {.3, .7, .4}, muted = {.7, .7, .6},
    channel = {.8, .8, .5}, track = {0, 0, 0, .8}}
local UI = {Public = function() return true end, Kompakt = {pal = pal},
    Foreign = function(frame, action) action(frame) end,
    Style = {Border = function(frame) return {frame:CreateTexture()} end}}
loader("NoRushFlow", UI)
UI.CreateNameplates()
env.NamePlateDriverFrame:OnNamePlateAdded("Crennhildur") -- options preview
env.NamePlateDriverFrame:OnNamePlateAdded("nameplate1")

assert(health.fill.path == WHITE and health.bgTexture.alpha == 0 and health.selectedBorder.alpha == 0)
assert(health.color[1] == pal.hostile[1], "hostile red in the Aurora tone")
unit:UpdateAnchors()
assert(health.fill.path == WHITE, "flat again after Blizzard's relayout")
health:SetStatusBarColor(.2, .4, .9)
env.CompactUnitFrame_UpdateHealthColor(unit)
assert(health.color[3] == .9, "class colours stay")
health.selectedBorder.shown = true
health:UpdateSelectionBorder()
local rim = health.made[2]
assert(rim.color[1] == 1, "target rim")
cast:SetStatusBarTexture("ui-castingbar-filling-channel")
cast:SetStatusBarColor(1, 1, 1)
assert(cast.fill.path == WHITE and cast.fill.vertex[1] == pal.channel[1])
cast:SetStatusBarTexture("ui-castingbar-uninterruptable")
assert(cast.fill.vertex[1] == pal.muted[1])
assert(cast.Background.alpha == 0)
print("test_nameplates: ok")
