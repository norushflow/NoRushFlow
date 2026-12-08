local _, NRF = ...
NRF.Register("Both", "UI", function(...)
-- Blizzard alerts (loot, achievements, new mounts and toys, finished quests) start at the top
-- centre and stack downwards instead of rising from the bottom centre. Runs after Blizzard's own
-- anchoring, so the alert queues and timings stay Blizzard's; only positions change.
local TOP_OFFSET, GAP = -120, 10
local container = AlertFrame
if not container or not hooksecurefunc or type(container.UpdateAnchors) ~= "function" then return end
local autoAnchored = AlertFrameAutoAnchoredMixin and AlertFrameAutoAnchoredMixin.AdjustAnchors

-- Every alert is anchored to UIParent alone, at the height that follows from the alerts above it. Chaining
-- alerts to each other left anchors behind that Blizzard's next pass (it chains them in its own order,
-- which can differ between passes) then ran into: "Cannot anchor to a region dependent on it".
local function place(frame, offset)
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "TOP", 0, offset)
    local height = frame:GetHeight()
    if type(height) ~= "number" or (issecretvalue and issecretvalue(height)) then height = 0 end
    return offset - height - GAP
end

local function anchorFromTop(self)
    self:ClearAllPoints()
    self:SetPoint("TOP", UIParent, "TOP", 0, TOP_OFFSET)
    local offset = TOP_OFFSET
    for _, system in ipairs(self.alertFrameSubSystems or {}) do
        local pool = system.alertFramePool
        if pool and pool.EnumerateActive then
            for alert in pool:EnumerateActive() do
                offset = place(alert, offset)
            end
        elseif autoAnchored and system.AdjustAnchors == autoAnchored then
            local frame = system.anchorFrame
            -- Frames moved in Edit Mode keep their own place.
            local default = not frame or not frame.IsInDefaultPosition or frame:IsInDefaultPosition()
            if frame and frame:IsShown() and default then
                offset = place(frame, offset)
            end
        end
    end
end

hooksecurefunc(container, "UpdateAnchors", anchorFromTop)
anchorFromTop(container)
end)
