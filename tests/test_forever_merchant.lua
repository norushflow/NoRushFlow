-- Forever vendor: 20 items per page, panel docked right, normal layout with few items and on the buyback tab.
local function mock(name, props)
    local o = props or {}
    o.name = name
    return setmetatable(o, {__index = function(t, k)
        local fns = {
            GetPoint = function() return "TOPLEFT", nil, "BOTTOMLEFT", 0, -8 end,
            GetLeft = function() return 10 end, GetRight = function() return 170 end,
            SetPoint = function(self) self.points = (self.points or 0) + 1 end,
            ClearAllPoints = function() end, Hide = function(self) self.hidden = true end,
            Show = function(self) self.hidden = false end, IsShown = function() return true end,
            GetFrameLevel = function() return 5 end, SetScript = function(self, n, f) self.scripts = self.scripts or {}; self.scripts[n] = f end,
            RegisterEvent = function() end, GetNumPoints = function() return 1 end,
            CreateTexture = function() return mock("tex") end, CreateFontString = function() return mock("fs") end, HookScript = function() end, EnableMouse = function() end, CreateMaskTexture = function() return mock("mask") end, AddMaskTexture = function() end, SetShown = function() end, SetDrawLayer = function() end, SetColorTexture = function() end, GetAlpha = function() return 1 end,
        }
        if fns[k] then return fns[k] end
        if type(k) == "string" and (k:match("^Set") or k:match("^Get")) then return function() end end
    end})
end
local env = setmetatable({}, {__index = _G}); env._G = env
env.InCombatLockdown = function() return false end
local frames = {}
env.CreateFrame = function(_, name, parent)
    local f = mock(name); if name then env[name] = f end; frames[#frames + 1] = f; return f
end
env.hooksecurefunc = function(n, fn) env["hook_" .. n] = fn end
env.UIParent = mock("UIParent"); env.HideUIPanel = function() end; env.UnitName = function() return "Aldia" end; env.MERCHANT_ITEMS_PER_PAGE = 10; env.SlashCmdList = {}; env.print = function() end
local count = 18
env.GetMerchantNumItems = function() return count end
env.MerchantFrame = mock("MerchantFrame", {selectedTab = 1, width = 336, height = 444})
local art = {IsObjectType = function() return true end, GetName = function() return "MerchantFrameTopLeft" end,
    GetDrawLayer = function() return "BACKGROUND" end, GetAtlas = function() return nil end,
    GetTexture = function() return "Interface\\Foo" end, GetTexCoord = function() return 0, 1, 0, 1 end,
    GetNumPoints = function() return 1 end, GetPoint = function() return "TOPLEFT", env.MerchantFrame, "TOPLEFT", 0, 0 end,
    GetWidth = function() return 256 end, GetHeight = function() return 256 end}
env.MerchantFrame.GetRegions = function() return art end
for i = 1, 12 do env["MerchantItem" .. i] = mock("MerchantItem" .. i) end
env.MerchantFrame_Update = function() end
local loader
local NRF = {Register = function(_, _, fn) loader = fn end}
local chunk = loadfile("Forever/Modules/Skin/Merchant.lua"); setfenv(chunk, env); chunk("NoRushFlow", NRF)
loader("NoRushFlow", {}, {account = {ui = {}}})
local handler
local ok_ = true
for _, f in ipairs(frames) do if f.scripts and f.scripts.OnEvent then handler = f.scripts.OnEvent end end
handler()
assert(env.MERCHANT_ITEMS_PER_PAGE == 20 and env.MerchantItem20, "page size")
env.hook_MerchantFrame_Update()
assert(env.MerchantItem11.points > 0, "second block placed")
count = 8
env.hook_MerchantFrame_Update()
env.MerchantFrame.selectedTab = 2
env.hook_MerchantFrame_Update()
assert(env.MerchantItem20.hidden, "buyback hides extra items")
assert(env.NoRushFlowMerchantWindow, "own window")
env.SlashCmdList.NRFMERCHANT()
print("forever merchant test pass")
