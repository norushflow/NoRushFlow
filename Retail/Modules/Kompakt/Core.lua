local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
local uiDB = config.account.ui
local Style = UI.Style
local Model = NRF.KompaktModel
-- NoRushFlow UI (formerly "Aurora Kompakt"): the only Retail UI, always on. K.active stays as a constant
-- so the files that ask it keep working; the dead "off" branches are removed step by step.
local K = {}
UI.Kompakt = K
K.active = true

local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or NRF.Inline(german, english) end

-- One place for the colours: the preset always uses the Aurora Gold palette (independent of the saved
-- colour variant, which stays as saved and is used again with the preset off).
K.pal = Model.Palette(NRF.AuroraColors and NRF.AuroraColors("gold") or nil)
function K.Pal() return K.pal end

-- Size of a kind of text ("name", "value", "cast", "key" ...), derived from the base size.
function K.Size(kind)
    return Model.Size(uiDB, kind)
end

local FIRA = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\FiraSansCondensed-Medium.ttf"
local firaChecked, firaOK
-- A missing font file must leave every text as it is.
local function firaAvailable()
    if firaChecked then return firaOK end
    firaChecked = true
    local ok, loaded = pcall(function()
        local probe = CreateFont("NoRushFlowKompaktProbe")
        return probe:SetFont(FIRA, 12, "")
    end)
    firaOK = ok and loaded ~= false
    return firaOK
end

-- One font family per size and flags: Latin and Cyrillic use Fira Sans Condensed, Korean and Chinese
-- glyphs keep the game font of their alphabet (the member for it is copied from GameFontNormal).
local families = {}
local function family(size, flags)
    local key = size .. "|" .. flags
    local cached = families[key]
    if cached ~= nil then return cached or nil end
    families[key] = false
    if not (CreateFontFamily and GameFontNormal and GameFontNormal.GetFontObjectForAlphabet and firaAvailable()) then
        return nil
    end
    local members = {}
    for _, alphabet in ipairs(Model.ALPHABETS) do
        local file
        if Model.UsesFira(alphabet) then
            file = FIRA
        else
            local base = GameFontNormal:GetFontObjectForAlphabet(alphabet)
            file = base and (base:GetFont())
        end
        if not file then return nil end
        members[#members + 1] = {alphabet = alphabet, file = file, height = size, flags = flags}
    end
    local name = "NoRushFlowKompakt" .. size .. (flags:gsub("%W", ""))
    local ok, object = pcall(CreateFontFamily, name, members)
    if ok and object then
        families[key] = name
        return name
    end
end

-- Name of the font object for countdown text and the like (nil when only the plain fallback works).
function K.FontName(size, flags)
    return family(size, flags or "")
end

-- Puts the compact font on a FontString or Font object. Falls back to the central HUD font.
function K.Font(region, size, flags, color)
    if not region then return end
    flags = flags or ""
    local name = family(size, flags)
    if name and region.SetFontObject and pcall(region.SetFontObject, region, name) then
        if color then region:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
        return region
    end
    if firaAvailable() and (Model.UsesFira(Model.AlphabetFor(GetLocale())) and region.SetFont)
        and pcall(region.SetFont, region, FIRA, size, flags) then
        if color then region:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
        return region
    end
    return Style.Font(region, size, flags, color)
end

-- Path of the font file for texts that keep their colour and flags (chat, tracker); nil where the
-- alphabet of the client needs the game font.
function K.FontFile()
    if firaAvailable() and Model.UsesFira(Model.AlphabetFor(GetLocale())) then return FIRA end
end

-- A plain text with the compact font and the usual soft shadow.
function K.Text(parent, kind, point, relative, x, y, color, flags)
    local text = parent:CreateFontString(nil, "OVERLAY")
    K.Font(text, K.Size(kind), flags or "", color or K.pal.ink)
    text:SetShadowColor(0, 0, 0, .9)
    text:SetShadowOffset(1, -1)
    if point then text:SetPoint(point, relative or parent, point, x or 0, y or 0) end
    return text
end

-- A thin flat frame around a frame or button (four textures, no child frame).
function K.Rim(frame, color, layer, subLevel)
    return Style.Border(frame, color or K.pal.rim, layer or "OVERLAY", subLevel or 6)
end

-- The whole HUD (bag window, meters, setup, XP bar ...) draws through the central Style: give it the
-- compact font where it has the glyphs, and the dark, quiet surfaces. Tables are changed in place
-- before the first panel exists; nothing is saved, so /reload with the preset off brings the old look back.
if K.active then
    local file = K.FontFile()
    if file then Style.SetFontFile(file) end
    local function paint(key, color, alpha)
        local target = Style.Color[key]
        if type(target) == "table" then
            target[1], target[2], target[3], target[4] = color[1], color[2], color[3], alpha or color[4] or 1
        end
    end
    paint("background", {.030, .034, .043}, .92)
    paint("header", {.052, .058, .072}, .96)
    paint("inset", {.016, .018, .024}, .92)
    paint("button", {.075, .083, .100}, .96)
    paint("pushed", {.040, .045, .056}, .96)
    paint("border", K.pal.rim)
    paint("bronze", K.pal.rim)
    paint("selected", K.pal.accent)
    paint("info", K.pal.channel)
    paint("text", K.pal.ink)
    paint("muted", K.pal.muted)
end

local function message(text)
    UI.Message(text)
end

K.layoutName = Model.LAYOUT_NAME

-- The Edit Mode layout of the preset. Created from the shipped layout of this screen; other layouts are
-- never touched, an existing "NoRushFlow" layout (also the old Aurora setup layout of that name) is the only one that gets replaced.
-- Space between the minimap's right edge and the right edge of its column (the cluster with the zone text and
-- buttons), read from the game so the tracker's edge lines up with the minimap's, not with the column's.
local function minimapInset()
    local inset = 0
    UI.Foreign(_G.MinimapCluster, function(cluster)
        local map = _G.Minimap
        if not map then return end
        local clusterRight, mapRight = cluster:GetRight(), map:GetRight()
        local clusterScale, mapScale, parentScale = cluster:GetEffectiveScale(), map:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not (UI.Public(clusterRight) and UI.Public(mapRight) and type(clusterRight) == "number" and type(mapRight) == "number"
            and type(clusterScale) == "number" and type(mapScale) == "number" and type(parentScale) == "number" and parentScale > 0) then return end
        local value = (clusterRight * clusterScale - mapRight * mapScale) / parentScale
        if value >= 0 and value <= 80 then inset = math.floor(value * 10 + .5) / 10 end
    end)
    return inset
end

local function layoutSpec()
    return {
        name = Model.LAYOUT_NAME,
        match = function(name) return name == Model.LAYOUT_NAME end,
        template = function()
            local base = UI.GetEditLayoutTemplate and UI.GetEditLayoutTemplate()
            local kind = UI.GetEditLayoutKind and UI.GetEditLayoutKind()
            return base and (Model.KompaktLayout(base, kind, {minimapInset = minimapInset()}))
        end,
    }
end

local function reload()
    if ReloadUI then ReloadUI() end
end

-- ReloadUI needs a click: the layout is selected from a timer (after the import), and a reload from
-- there would be blocked. So the last step is a button of its own.
local function askReload()
    StaticPopupDialogs.NORUSHFLOW_KOMPAKT_RELOAD = {
        text = tr("Das Layout „NoRushFlow“ ist bereit. Zum Anwenden die UI neu laden.",
            "The layout \"NoRushFlow\" is ready. Reload the UI to apply it."),
        button1 = tr("UI neu laden", "Reload UI"),
        button2 = tr("Später", "Later"),
        OnAccept = function()
            if InCombatLockdown() then return end
            reload()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = false,
    }
    StaticPopup_Show("NORUSHFLOW_KOMPAKT_RELOAD")
end

-- Builds (or rebuilds) the layout "NoRushFlow" from the shipped string and selects it; a button then
-- reloads the UI (ReloadUI needs a click). `failed` is called when nothing was changed (combat, unsupported
-- screen, import error). Used by the setup and by `/nrf ui kompakt on` ("rebuild the layout").
function K.Apply(_, failed)
    failed = failed or function() end
    if InCombatLockdown() then
        message(tr("Bitte nach dem Kampf erneut versuchen.", "Please try again after combat."))
        return failed()
    end
    local spec = layoutSpec()
    if not spec.template() then
        -- Unknown screen: the UI still works, only the Blizzard bars keep their current places.
        message(tr("Für diese Bildschirmauflösung gibt es kein Kompakt-Layout. Die UI wird ohne eigenes Layout geladen.",
            "There is no compact layout for this screen resolution. The UI loads without its own layout."))
        return askReload()
    end
    if not UI.EnableEditLayout(spec) then return failed() end
    UI.CompleteEditLayoutSetup(function() askReload() end)
end
K.LayoutSpec = layoutSpec

-- Preset on, but another Edit Mode layout is active (changed in Edit Mode, restored after a specialization
-- change ...): the HUD then stands in places the active layout does not know, and Blizzard's own bar placing
-- can complain. One quiet hint per login; nothing is changed.
if K.active then
    local hint = CreateFrame("Frame")
    hint:RegisterEvent("PLAYER_ENTERING_WORLD")
    hint:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        C_Timer.After(4, function()
            if InCombatLockdown() then return end
            local name = UI.ActiveEditLayoutName and UI.ActiveEditLayoutName()
            if type(name) == "string" and name ~= Model.LAYOUT_NAME and not Model.IsLegacyLayout(name) then
                -- The layout exists: the question about loading it (UI.RestoreEditLayout) already comes.
                if UI.KompaktLayoutOffered and UI.KompaktLayoutOffered() then return end
                message(string.format(tr("NoRushFlow ist an, aber das Layout „NoRushFlow“ ist nicht aktiv (aktiv: %s). Mit /nrf ui kompakt on wird es neu angelegt.",
                    "NoRushFlow is on, but the layout \"NoRushFlow\" is not active (active: %s). /nrf ui kompakt on creates it again."), name))
            elseif (name == Model.LAYOUT_NAME or Model.IsLegacyLayout(name)) and UI.ActiveEditLayout then
                -- An old copy of the layout can still flag the minimap or right bars as "default position": Blizzard
                -- then computes a scale from a space that is empty here ("Scale must be > 0").
                local layout = UI.ActiveEditLayout()
                if layout and #Model.StaleDefaults(layout.systems) > 0 then
                    message(tr("Das Layout „NoRushFlow“ ist veraltet (Minimap oder Leisten als Standard markiert, das löst „Scale must be > 0“ aus). Mit /nrf ui kompakt on wird es neu aufgebaut.",
                        "The layout \"NoRushFlow\" is outdated (minimap or bars flagged as default, which causes \"Scale must be > 0\"). /nrf ui kompakt on rebuilds it."))
                end
            end
        end)
    end)
end

-- Numbers of the group column for the hand fine-tuning (`/nrf ui kompakt gruppe`).
local function groupInfo()
    local x, y = Model.GroupOffset(uiDB)
    local line = string.format(tr("Gruppenspalte: Versatz x %+d, y %+d (rechts/oben positiv)", "Group column: offset x %+d, y %+d (right/up positive)"), x, y)
    local group = UI.group
    if group and group.GetLeft then
        local left, bottom, right = group:GetLeft(), group:GetBottom(), group:GetRight()
        if UI.Public(left) and type(left) == "number" and type(bottom) == "number" and type(right) == "number" then
            line = line .. string.format(tr(" · Lage: links %.0f, rechts %.0f, unten %.0f (Einheiten vom Rand)", " · position: left %.0f, right %.0f, bottom %.0f (units from the edge)"), left, right, bottom)
        end
    end
    message(line)
end
local function status()
    message(tr("Aurora Kompakt", "Aurora Compact") .. ": "
        .. tr("ist an.", "is on.")
        .. " " .. string.format(tr("Schriftgröße: %d", "Font size: %d"), Model.FontSize(uiDB))
        .. " · Layout: " .. tostring(UI.ActiveEditLayoutName and UI.ActiveEditLayoutName() or "?"))
    groupInfo()
end

-- Offset of the group column: applied at once outside combat, right after combat otherwise.
local groupPending
local function applyGroupOffset()
    if InCombatLockdown and InCombatLockdown() then
        groupPending = true
        message(tr("Im Kampf: der Versatz wirkt nach dem Kampf.", "In combat: the offset applies after combat."))
        return
    end
    groupPending = nil
    if UI.ApplyLayout then UI.ApplyLayout() end
end
local groupEvents = CreateFrame("Frame")
groupEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
groupEvents:SetScript("OnEvent", function()
    if groupPending then
        groupPending = nil
        if UI.started and UI.ApplyLayout then UI.ApplyLayout() end
        groupInfo()
    end
end)
function K.GroupCommand(rest)
    local currentX, currentY = Model.GroupOffset(uiDB)
    local action = Model.ParseGroupCommand(rest, currentX, currentY)
    if not action then
        message(tr("Gruppenspalte: /nrf ui kompakt gruppe [<x> <y> | links|rechts|hoch|runter <n> | reset]. x positiv = rechts, y positiv = oben.",
            "Group column: /nrf ui kompakt group [<x> <y> | left|right|up|down <n> | reset]. x positive = right, y positive = up."))
        return
    end
    if action.show then groupInfo() return end
    Model.SetGroupOffset(uiDB, action.x, action.y)
    applyGroupOffset()
    groupInfo()
end

local HELP = "/nrf ui kompakt layout · status · test · debug buttons · gruppe · font 10–20"

-- Placeholder preview: player cast bar and a party of five cards, no group or target needed (10 s).
local previewRun = 0
local function preview()
    previewRun = previewRun + 1
    local mine = previewRun
    if UI.KompaktCastDemo then UI.KompaktCastDemo(true) end
    if UI.RaidTest then UI.RaidTest("5") end
    message(tr("Vorschau mit Platzhaltern für 10 Sekunden (Zauberleiste, Gruppenkarten).",
        "Placeholder preview for 10 seconds (cast bar, group cards)."))
    C_Timer.After(10, function()
        if mine ~= previewRun then return end
        if UI.KompaktCastDemo then UI.KompaktCastDemo(false) end
        if UI.RaidTest and not InCombatLockdown() then UI.RaidTest("off") end
    end)
end

-- /nrf ui kompakt on | off | status | schrift 10-20
function K.Command(argument)
    argument = (argument or ""):lower():match("^%s*(.-)%s*$")
    local word, rest = argument:match("^(%S*)%s*(.-)$")
    if word == "on" or word == "an" or word == "layout" then
        K.Apply(true)
    elseif word == "schrift" or word == "font" then
        if Model.SetFontSize(uiDB, rest) then
            message(tr("Schriftgröße gespeichert. Gilt nach /reload.", "Font size saved. Applies after /reload."))
        else
            message(HELP)
        end
    elseif word == "status" then
        status()
    elseif word == "test" or word == "vorschau" then
        preview()
    elseif word == "gruppe" or word == "group" then
        K.GroupCommand(rest)
    elseif word == "debug" and K.DebugButtons then
        K.DebugButtons(message)
    else
        message(HELP)
    end
end
end)
