local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
-- Blizzard_SwingTimer is load-on-demand. Restyle its frames like the cast bars:
-- reduced to a slim yellow line. Only cosmetics, nothing secure is touched.
local names = {"SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame"}
local skins = setmetatable({}, {__mode = "k"})
local YELLOW = {1, .7, 0}

local function hideRegions(owner)
    for _, region in ipairs({owner:GetRegions()}) do
        if region.SetAlpha then region:SetAlpha(0) end
    end
end

local function skin(frame)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local bar = frame.StatusBar
    if not skins[frame] then
        skins[frame] = true
        if bar then
            -- Slim line: 3 px, flat fill, no frame, no text.
            bar:SetStatusBarTexture(Style.WHITE)
            bar:SetStatusBarColor(unpack(YELLOW))
            hooksecurefunc(bar, "SetStatusBarColor", function(self, r, g, b)
                if r ~= YELLOW[1] or g ~= YELLOW[2] or b ~= YELLOW[3] then self:SetStatusBarColor(unpack(YELLOW)) end
            end)
            bar:ClearAllPoints()
            bar:SetPoint("LEFT", frame, "LEFT", 0, 0)
            bar:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
            bar:SetHeight(3)
            local track = bar:CreateTexture(nil, "BACKGROUND")
            track:SetAllPoints(bar)
            track:SetColorTexture(0, 0, 0, .45)
        end
    end
    if frame.Background then frame.Background:SetAlpha(0) end
    if frame.Border then frame.Border:SetAlpha(0) end
    hideRegions(frame)
    if bar then
        -- Keep our own track texture; hide only Blizzard's text and art.
        for _, region in ipairs({bar:GetRegions()}) do
            if region.GetObjectType and region:GetObjectType() == "FontString" then region:SetAlpha(0) end
        end
    end
end

function UI.InstallSwingTimers()
    for _, name in ipairs(names) do pcall(skin, _G[name]) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    if UI.started then UI.InstallSwingTimers() end
end)
end)
