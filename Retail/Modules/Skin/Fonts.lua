local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
-- Replaces the default Latin UI fonts with the shipped Barlow Semi Condensed, so the whole interface
-- looks the same without changing the \Fonts folder of the game. Font objects are updated in place:
-- every frame that inherits them follows. Size and flags stay as Blizzard defined them.
local settings = config and config.account and config.account.ui or {}
if settings.globalFont == false then return end
local locale = GetLocale and GetLocale()
-- Barlow covers Latin scripts only; Asian clients and Russian keep their own fonts.
if locale == "koKR" or locale == "zhCN" or locale == "zhTW" or locale == "ruRU" then return end

local fontFile = "Interface\\AddOns\\NoRushFlow\\Shared\\Media\\BarlowSemiCondensed-SemiBold.ttf"
local replace = {"frizqt__", "arialn", "morpheus", "skurri", "2002"}
local done = setmetatable({}, {__mode = "k"})
local applied

local function replaceable(path)
    if type(path) ~= "string" then return false end
    path = path:lower()
    if path == fontFile:lower() then return false end
    for _, word in ipairs(replace) do
        if path:find(word, 1, true) then return true end
    end
    return false
end

local function apply()
    -- Probe once: a missing file must leave every default font as it is.
    local probe = CreateFont("NoRushFlowFontProbe")
    local ok, loaded = pcall(probe.SetFont, probe, fontFile, 12, "")
    if not ok or loaded == false then return end
    local count = 0
    for name, object in pairs(_G) do
        if type(name) == "string" and type(object) == "table" and not done[object] and object.GetObjectType
            and name:find("Font", 1, true) then
            local isFont = pcall(function() return object:GetObjectType() == "Font" and object:GetFont() end)
            if isFont then
                local path, size, flags = object:GetFont()
                if replaceable(path) and type(size) == "number" then
                    done[object] = true
                    if pcall(object.SetFont, object, fontFile, size, flags or "") then count = count + 1 end
                end
            end
        end
    end
    for _, global in ipairs({"STANDARD_TEXT_FONT", "UNIT_NAME_FONT", "NAMEPLATE_FONT"}) do
        if replaceable(_G[global]) then _G[global] = fontFile end
    end
    applied = (applied or 0) + count
end

function NRF.FontStatus()
    return applied or 0, fontFile
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event)
    pcall(apply)
    if event == "PLAYER_ENTERING_WORLD" then self:UnregisterEvent(event) end
end)
pcall(apply)
end)
