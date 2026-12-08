local _, NRF = ...
NRF.Register("Both", "UI", function(...)
local _, UI, config = ...
-- Replaces the default Latin UI fonts with the shipped Inter SemiBold, so the whole interface
-- looks the same without changing the \Fonts folder of the game. Font objects are updated in place:
-- every frame that inherits them follows. Size and flags stay as Blizzard defined them.
local settings = config and config.account and config.account.ui or {}
if settings.globalFont == false then return end
local locale = GetLocale and GetLocale()
-- Inter covers Latin and Cyrillic; Asian clients keep their own fonts.
if locale == "koKR" or locale == "zhCN" or locale == "zhTW" then return end

local fontFile = NRF.PresetFontFile or "Interface\\AddOns\\NoRushFlow\\Shared\\Media\\Inter-SemiBold.ttf"
local replace = {"frizqt__", "arialn", "morpheus", "skurri", "2002"}
local done = setmetatable({}, {__mode = "k"})
-- Tooltip font objects carry no "Font" in their name. They are replaced whatever file they use.
local tooltipFonts = {"GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall",
    "Tooltip_Med", "Tooltip_Small"}
local fontKey = fontFile:lower()

local function replaceable(path)
    if type(path) ~= "string" then return false end
    path = path:lower()
    if path == fontKey then return false end
    for _, word in ipairs(replace) do
        if path:find(word, 1, true) then return true end
    end
    return false
end

-- Reads a global that may be any table: other tables with "Font" in their name must not abort
-- the loop, so this runs protected. Defined once instead of a closure per global.
local function readFont(object)
    if object:GetObjectType() ~= "Font" then return end
    return object:GetFont()
end

local function readTooltipFont(object)
    return object:GetFont()
end

local function swap(object, read, check)
    local fine, path, size, flags = pcall(read, object)
    if fine and check(path) and type(size) == "number" then
        done[object] = true
        pcall(object.SetFont, object, fontFile, size, flags or "")
    end
end

local function foreign(path)
    return type(path) == "string" and path:lower() ~= fontKey
end

local probe
local function apply()
    -- Probe once: a missing file must leave every default font as it is.
    probe = probe or CreateFont("NoRushFlowFontProbe")
    local ok, loaded = pcall(probe.SetFont, probe, fontFile, 12, "")
    if not ok or loaded == false then return end
    for name, object in pairs(_G) do
        if type(object) == "table" and not done[object] and type(name) == "string" and name:find("Font", 1, true) then
            swap(object, readFont, replaceable)
        end
    end
    for _, name in ipairs(tooltipFonts) do
        local object = _G[name]
        if object and not done[object] then swap(object, readTooltipFont, foreign) end
    end
    for _, global in ipairs({"STANDARD_TEXT_FONT", "UNIT_NAME_FONT", "NAMEPLATE_FONT"}) do
        if replaceable(_G[global]) then _G[global] = fontFile end
    end
end

-- Once at load and once when the world is ready (fonts created by Blizzard addons during login).
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event)
    self:UnregisterEvent(event)
    pcall(apply)
end)
pcall(apply)
end)
