local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
-- Blizzard_SwingTimer is load-on-demand. Restyle its frames like the cast bars:
-- reduced to a slim yellow line. Only cosmetics, nothing secure is touched.
local names = {"SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame"}
-- Line centres in UIParent units, above the 38-unit clock footer.
local heights = {84, 67, 50}
local skins = setmetatable({}, {__mode = "k"})
local YELLOW = {1, .7, 0}

-- Blizzard re-applies border/background art when the timer becomes active.
-- Keep every art region and child frame (except our bar) at alpha 0 for good.
local silenced = setmetatable({}, {__mode = "k"})
local function silence(obj, keep)
    if not obj or obj == keep or not obj.SetAlpha then return end
    obj:SetAlpha(0)
    if silenced[obj] then return end
    silenced[obj] = true
    local busy
    local function mute() if busy then return end busy = true; obj:SetAlpha(0); busy = false end
    for _, method in ipairs({"SetAlpha", "Show", "SetAtlas", "SetTexture", "SetVertexColor", "SetShown"}) do
        if obj[method] then hooksecurefunc(obj, method, mute) end
    end
end

local function silenceArt(owner, keep, skipTrack)
    for _, region in ipairs({owner:GetRegions()}) do
        if region ~= skipTrack then silence(region, keep) end
    end
    for _, child in ipairs({owner:GetChildren()}) do
        if child ~= keep then silence(child, keep); silenceArt(child, keep, skipTrack) end
    end
end

local function anchor(frame, bar, height)
    local editing = EditModeManagerFrame and EditModeManagerFrame:IsShown()
    local custom = frame.systemInfo and frame.systemInfo.isInDefaultPosition == false
    local width = frame:GetWidth()
    local y = height * UIParent:GetEffectiveScale() / bar:GetEffectiveScale()
    bar:ClearAllPoints()
    if editing or custom or width <= 0 then
        bar:SetPoint("LEFT", frame, "LEFT", 0, 0)
        bar:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    else
        -- Blizzard stacks the native frames above its cooldown viewers.
        -- Anchor only the artwork so that stack can still move independently.
        bar:SetWidth(width)
        bar:SetPoint("CENTER", UIParent, "BOTTOM", 0, y)
    end
end

local function skin(frame, height)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local bar = frame.StatusBar
    if bar then anchor(frame, bar, height) end
    if not skins[frame] then
        skins[frame] = true
        if bar then
            -- Slim line: 3 px, flat fill, no frame, no text.
            bar:SetStatusBarTexture(Style.WHITE)
            bar:SetStatusBarColor(unpack(YELLOW))
            hooksecurefunc(bar, "SetStatusBarColor", function(self, r, g, b)
                if r ~= YELLOW[1] or g ~= YELLOW[2] or b ~= YELLOW[3] then self:SetStatusBarColor(unpack(YELLOW)) end
            end)
            bar:SetHeight(3)
            local track = bar:CreateTexture(nil, "BACKGROUND")
            track:SetAllPoints(bar)
            track:SetColorTexture(0, 0, 0, .45)
            frame.track = track
        end
    end
    silenceArt(frame, bar, frame.track)
    if bar then
        for _, region in ipairs({bar:GetRegions()}) do
            if region ~= frame.track and region ~= bar:GetStatusBarTexture() then silence(region) end
        end
        for _, child in ipairs({bar:GetChildren()}) do silence(child); silenceArt(child, nil, frame.track) end
    end
end

function UI.InstallSwingTimers()
    if InCombatLockdown() then return end
    for i, name in ipairs(names) do pcall(skin, _G[name], heights[i]) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
events:SetScript("OnEvent", function(_, event, addon)
    if event == "ADDON_LOADED" and addon ~= "Blizzard_SwingTimer" then return end
    if UI.started then UI.InstallSwingTimers() end
end)
end)
