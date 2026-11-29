local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
-- Blizzard_SwingTimer is load-on-demand. Restyle its frames like the cast bars:
-- black well, gold frame, yellow fill. Only cosmetics, nothing secure is touched.
local names = {"SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame"}
local skins = setmetatable({}, {__mode = "k"})
local YELLOW = {1, .7, 0}

local function skin(frame)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local s = skins[frame]
    if not s then
        s = CreateFrame("Frame", nil, frame)
        s:SetAllPoints(frame)
        s:SetFrameLevel(math.max(0, frame:GetFrameLevel()))
        Style.Panel(s)
        s.background:SetColorTexture(0, 0, 0, .78)
        s:SetBackdropBorderColor(unpack(Style.Color.gold))
        skins[frame] = s
        local bar = frame.StatusBar
        if bar then
            Style.Bar(bar)
            bar:SetStatusBarColor(unpack(YELLOW))
            -- Blizzard recolors the bar (e.g. green while swinging): keep it yellow.
            hooksecurefunc(bar, "SetStatusBarColor", function(self, r, g, b)
                if r ~= YELLOW[1] or g ~= YELLOW[2] or b ~= YELLOW[3] then self:SetStatusBarColor(unpack(YELLOW)) end
            end)
            bar:SetFrameLevel(s:GetFrameLevel() + 1)
        end
        for _, region in ipairs({frame:GetRegions()}) do
            if region.GetObjectType and region:GetObjectType() == "FontString" then
                Style.Font(region, "small", "OUTLINE", {1, 1, 1, 1})
            end
        end
        if bar then
            for _, region in ipairs({bar:GetRegions()}) do
                if region.GetObjectType and region:GetObjectType() == "FontString" then
                    Style.Font(region, "small", "OUTLINE", {1, 1, 1, 1})
                end
            end
        end
    end
    if frame.Background then frame.Background:SetAlpha(0) end
    if frame.Border then frame.Border:SetAlpha(0) end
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
