local _, NRF = ...
NRF.Register("Both", "UI", function(...)
-- Blizzard alerts (loot, achievements, new mounts and toys, finished quests) start at the top
-- centre and stack downwards instead of rising from the bottom centre. Runs after Blizzard's own
-- anchoring, so the alert queues and timings stay Blizzard's; only positions change.
local TOP_OFFSET, GAP = -120, 10
local container = AlertFrame
if not container or not hooksecurefunc or type(container.UpdateAnchors) ~= "function" then return end
local autoAnchored = AlertFrameAutoAnchoredMixin and AlertFrameAutoAnchoredMixin.AdjustAnchors

local function place(frame, relative, first)
    frame:ClearAllPoints()
    if first then
        frame:SetPoint("TOP", relative, "TOP", 0, 0)
    else
        frame:SetPoint("TOP", relative, "BOTTOM", 0, -GAP)
    end
end

local function anchorFromTop(self)
    self:ClearAllPoints()
    self:SetPoint("TOP", UIParent, "TOP", 0, TOP_OFFSET)
    local relative, first = self, true
    for _, system in ipairs(self.alertFrameSubSystems or {}) do
        local pool = system.alertFramePool
        if pool and pool.EnumerateActive then
            for alert in pool:EnumerateActive() do
                place(alert, relative, first)
                relative, first = alert, false
            end
        elseif autoAnchored and system.AdjustAnchors == autoAnchored then
            local frame = system.anchorFrame
            -- Frames moved in Edit Mode keep their own place.
            local default = not frame or not frame.IsInDefaultPosition or frame:IsInDefaultPosition()
            if frame and frame:IsShown() and default then
                place(frame, relative, first)
                relative, first = frame, false
            end
        end
    end
end

hooksecurefunc(container, "UpdateAnchors", anchorFromTop)
anchorFromTop(container)
end)
