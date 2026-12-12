-- With tutorials off, Blizzard's help boxes are invisible and clickless; with them on, untouched.
local env = setmetatable({}, {__index = _G})
env.hooksecurefunc = function(target, name, post)
    local original = target[name]
    target[name] = function(...) original(...); post(...) end
end
local value = "0"
env.GetCVar = function() return value end
local function part()
    local p = {alpha = 1, mouse = true}
    function p:SetAlpha(a) self.alpha = a end
    function p:EnableMouse(on) self.mouse = on end
    return p
end
local tip = part()
tip.CloseButton = part()
env.HelpTip = {Show = function() return true end, framePool = {EnumerateActive = function()
    local done
    return function() if not done then done = true return tip end end
end}}
local loader
local chunk = setfenv and setfenv(assert(loadfile("Retail/Modules/HelpTips.lua")), env)
    or assert(loadfile("Retail/Modules/HelpTips.lua", "t", env))
chunk("NoRushFlow", {Register = function(_, _, load) loader = load end})
local UI = {Public = function() return true end, Foreign = function(frame, action) action(frame) end}
loader("NoRushFlow", UI)
UI.CreateHelpTips()
env.HelpTip:Show()
assert(tip.alpha == 0 and tip.mouse == false and tip.CloseButton.mouse == false)
value = "1"
env.HelpTip:Show()
assert(tip.alpha == 1 and tip.mouse == true)
print("test_helptips: ok")
