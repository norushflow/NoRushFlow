local _, NRF = ...
NRF.Register("Both", "UI", function(...)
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
-- Tooltip font objects carry no "Font" in their name. They are replaced whatever file they use.
local tooltipFonts = {"GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall",
    "Tooltip_Med", "Tooltip_Small"}
local applied, lastError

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
        if type(name) == "string" and type(object) == "table" and not done[object] and name:find("Font", 1, true) then
            -- One protected call reads everything: other tables with "Font" in their name must not
            -- abort the loop.
            local fine, kind, path, size, flags = pcall(function()
                if object:GetObjectType() ~= "Font" then return end
                local filePath, fontSize, fontFlags = object:GetFont()
                return "Font", filePath, fontSize, fontFlags
            end)
            if fine and kind == "Font" and replaceable(path) and type(size) == "number" then
                done[object] = true
                if pcall(object.SetFont, object, fontFile, size, flags or "") then count = count + 1 end
            end
        end
    end
    for _, name in ipairs(tooltipFonts) do
        local object = _G[name]
        if object and not done[object] then
            local fine, path, size, flags = pcall(function() return object:GetFont() end)
            if fine and type(path) == "string" and path:lower() ~= fontFile:lower() and type(size) == "number" then
                done[object] = true
                if pcall(object.SetFont, object, fontFile, size, flags or "") then count = count + 1 end
            end
        end
    end
    for _, global in ipairs({"STANDARD_TEXT_FONT", "UNIT_NAME_FONT", "NAMEPLATE_FONT"}) do
        if replaceable(_G[global]) then _G[global] = fontFile end
    end
    applied = (applied or 0) + count
end

-- /nrffont reports what happened: loaded or not, how many font objects were replaced, current font.
SLASH_NRFFONT1 = "/nrffont"
SlashCmdList.NRFFONT = function()
    local probe = CreateFont("NoRushFlowFontProbe2")
    local ok, loaded = pcall(probe.SetFont, probe, fontFile, 12, "")
    print("NoRushFlow Font: file " .. ((ok and loaded ~= false) and "loads" or "MISSING or not loadable")
        .. ", " .. (applied or 0) .. " font objects replaced, GameFontNormal = "
        .. tostring((GameFontNormal and GameFontNormal:GetFont()) or "?")
        .. (lastError and (", error: " .. tostring(lastError)) or ""))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event)
    local ran, err = pcall(apply)
    if not ran then lastError = err end
    if event == "PLAYER_ENTERING_WORLD" then self:UnregisterEvent(event) end
end)
local ran, err = pcall(apply)
if not ran then lastError = err end
end)
