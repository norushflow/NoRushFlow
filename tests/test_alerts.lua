-- Blizzard alerts stack from the top centre. Every alert is anchored to UIParent alone, so Blizzard's own
-- next anchoring pass (which chains alerts in an order of its own) never meets a leftover anchor that would
-- make a cycle: "Cannot anchor to a region dependent on it".
local path = arg and arg[1] or "Shared/Modules/Alerts.lua"
local function frame(name, height)
    local f = {name = name, height = height, anchors = {}, shown = true}
    function f:ClearAllPoints() self.anchors = {} end
    function f:GetHeight() return self.height end
    function f:IsShown() return self.shown end
    function f:SetPoint(point, relative, relativePoint, x, y)
        -- The client refuses an anchor to a frame that depends on this one.
        local seen = {}
        local function depends(candidate)
            if candidate == self then return true end
            if seen[candidate] then return false end
            seen[candidate] = true
            for _, anchor in ipairs(candidate.anchors) do
                if anchor.relative and depends(anchor.relative) then return true end
            end
            return false
        end
        if relative and depends(relative) then error("Cannot anchor to a region dependent on it", 2) end
        self.anchors[#self.anchors + 1] = {point = point, relative = relative, x = x, y = y}
    end
    return f
end

local UIParent = frame("UIParent", 1440)
local container = frame("AlertFrame", 0)
local alerts = {frame("A", 80), frame("B", 60), frame("C", 90)}
local order = {1, 2, 3}
local pool = {EnumerateActive = function()
    local index = 0
    return function()
        index = index + 1
        local slot = order[index]
        if slot then return alerts[slot] end
    end
end}
container.alertFrameSubSystems = {{alertFramePool = pool}}
local hooks = {}
function container:UpdateAnchors()
    -- Blizzard: each alert hangs under the one before it (alert chain starts at the container).
    local relative = self
    for alert in pool.EnumerateActive() do
        alert:SetPoint("BOTTOM", relative, "TOP")
        relative = alert
    end
    for _, hook in ipairs(hooks) do hook(self) end
end

local env = setmetatable({
    AlertFrame = container, UIParent = UIParent,
    hooksecurefunc = function(object, method, after)
        assert(object == container and method == "UpdateAnchors")
        hooks[#hooks + 1] = after
    end,
}, {__index = _G})
local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
local addon = {Register = function(_, _, fn) fn() end}
chunk("NoRushFlow", addon)
assert(#hooks == 1, "hooked once")

-- Every Blizzard pass runs in whatever order the pool enumerates; ours follows right after it.
for _, permutation in ipairs({{1, 2, 3}, {3, 2, 1}, {2, 3, 1}, {1, 3, 2}, {3, 1, 2}, {2, 1, 3}}) do
    order = permutation
    container:UpdateAnchors()
end

-- Result: all alerts on UIParent, stacked downwards in enumeration order with a 10 px gap, container at the top.
order = {1, 2, 3}
container:UpdateAnchors()
local expected = {-120, -120 - 80 - 10, -120 - 80 - 10 - 60 - 10}
for index, alert in ipairs(alerts) do
    local anchor = alert.anchors[1]
    assert(#alert.anchors == 1 and anchor.relative == UIParent and anchor.point == "TOP", alert.name .. " anchored to UIParent only")
    assert(anchor.y == expected[index], alert.name .. " offset " .. tostring(anchor.y))
end
assert(#container.anchors == 1 and container.anchors[1].relative == UIParent and container.anchors[1].y == -120)
print("test_alerts: ok")
