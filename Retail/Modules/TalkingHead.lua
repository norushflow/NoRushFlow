local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
local Style = UI.Style
-- The talking head (Blizzard_TalkingHeadUI) becomes a quiet text line at the top centre: the text only, no
-- portrait or speaker name. Blizzard's frame keeps running (voice, timing, closing) but stays invisible and clickless.
-- Switch off with config.account.ui.talkingHead = false.
local uiDB = config and config.account and config.account.ui
local skinOn = not (uiDB and uiDB.blizzardSkin == false)
local Color = skinOn and NRF.AuroraMenu(Style).Color or Style.Color
local WIDTH, PAD = 560, 12

local line, installed, display, arm

-- Blizzard draws the speaker's 3D portrait in the top-centre widget container's model scenes. While a line
-- shows they stay at alpha 0, so only the text remains; the other widgets (bars, texts) are untouched.
local function portrait(alpha)
    local container = _G.UIWidgetTopCenterContainerFrame
    if not container or (uiDB and uiDB.talkingHead == false) then return end
    for _, key in ipairs({"BackModelScene", "FrontModelScene"}) do
        local scene = container[key]
        if scene then UI.Foreign(scene, function(native) native:SetAlpha(alpha) end) end
    end
end

local function create()
    if line then return line end
    line = UI.Panel(UIParent, WIDTH, 60)
    line:SetFrameStrata("MEDIUM")
    line:SetPoint("TOP", UIParent, "TOP", 0, -96)
    line:EnableMouse(false)
    -- Text only: neither a box nor a border, a shadow keeps it readable.
    line:SetBackdropColor(0, 0, 0, 0)
    line:SetBackdropBorderColor(0, 0, 0, 0)
    line.text = Style.Text(line, "body", Color.text)
    line.text:SetPoint("TOP", line, "TOP", 0, -PAD + 2)
    line.text:SetWidth(WIDTH - 2 * PAD)
    line.text:SetJustifyH("CENTER")
    line.text:SetWordWrap(true)
    line.text:SetShadowOffset(1, -1)
    line.text:SetShadowColor(0, 0, 0, 1)
    line.fade = line:CreateAnimationGroup()
    local fade = line.fade:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(.4)
    line:SetScript("OnShow", function(self) self.fade:Play() end)
    line:SetScript("OnHide", function() portrait(1) end)
    line:Hide()
    return line
end

local function readable(value) return UI.Public(value) and type(value) == "string" and value ~= "" end

local function show()
    local ok = pcall(function() return C_TalkingHead.GetCurrentLineInfo() end)
    if not ok then return end
    -- GetCurrentLineInfo: displayInfo, cameraID, vo, duration, lineNumber, numLines, name, text, ...
    local _, _, _, _, _, _, speaker, message = C_TalkingHead.GetCurrentLineInfo()
    display(speaker, message)
end

function display(_, message)
    if not readable(message) then return end
    create()
    line.text:SetText(message)
    line:SetHeight(PAD * 2 - 4 + line.text:GetStringHeight())
    line:Show()
    portrait(0)
    C_Timer.After(0.2, function() if line and line:IsShown() then portrait(0) end end)
    C_Timer.After(1, function() if line and line:IsShown() then portrait(0) end end)
    arm()
end

local function deaden(frame)
    UI.Foreign(frame, function(native)
        if native.EnableMouse then native:EnableMouse(false) end
        for _, child in ipairs({native:GetChildren()}) do deaden(child) end
    end)
end

local function install()
    local head = _G.TalkingHeadFrame
    if installed or not head or (uiDB and uiDB.talkingHead == false) then return end
    installed = true
    UI.Foreign(head, function(native)
        local busy
        hooksecurefunc(native, "SetAlpha", function(self)
            if busy then return end
            busy = true; self:SetAlpha(0); busy = false
        end)
        native:SetAlpha(0)
        deaden(native)
        if type(native.PlayCurrent) == "function" then hooksecurefunc(native, "PlayCurrent", show) end
        native:HookScript("OnShow", function() deaden(native); show() end)
        native:HookScript("OnHide", function() if line then line:Hide() end end)
        if native:IsShown() then show() end
    end)
end

-- /nrfkopf debug toggles a scan of portrait-like frames at the lower left (now and after each spoken line), to find which frame draws a portrait that is not Blizzard's talking head.
local function path(frame)
    local parts, current = {}, frame
    for _ = 1, 8 do
        if not current then break end
        local name = current.GetName and current:GetName()
        if not name and current.GetParent then
            local parent = current:GetParent()
            if parent then
                for key, value in pairs(parent) do
                    if value == current and type(key) == "string" then name = "." .. key break end
                end
            end
        end
        table.insert(parts, 1, tostring(name or "?"))
        current = current.GetParent and current:GetParent()
    end
    return table.concat(parts, "/")
end

local patterns = {"ortrait", "ead", "alking", "peaker", "inematic", "ialog", "cene", "ubtitle", "Model"}
local function interesting(frame, kind, name)
    if kind:find("Model", 1, true) then return true end
    if type(name) ~= "string" then return false end
    for _, pattern in ipairs(patterns) do if name:find(pattern, 1, true) then return true end end
    return false
end

local function scan(label)
    local found = 0
    local function out(text) print("|cffd4af37NRF Kopf|r " .. text) end
    local frame = EnumerateFrames()
    while frame do
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if ok and not forbidden and found < 25 then
            local okType, kind = pcall(frame.GetObjectType, frame)
            local name = frame.GetName and frame:GetName()
            if okType and type(kind) == "string" and frame:IsVisible() then
                local left, bottom, w, h = frame:GetRect()
                local near = left and left < 500 and bottom < 350 and w >= 60 and w <= 700 and h >= 60 and h <= 700
                if not (near or interesting(frame, kind, name)) then left = nil end
                if left and w < 1500 and not (name or ""):find("NRF", 1, true) and not (name or ""):find("UIWidget", 1, true) and not path(frame):find("UIWidgetTopCenter", 1, true) then
                    found = found + 1
                    out(string.format("%s %s %s alpha %.2f %dx%d @%d,%d", label, kind, path(frame),
                        frame:GetEffectiveAlpha(), w, h, left, bottom))
                end
            end
        end
        frame = EnumerateFrames(frame)
    end
    if found == 0 then out(label .. " keine Treffer") end
end

local debugOn
function arm()
    if not debugOn then return end
    C_Timer.After(0.2, function() scan("0,2 s") end)
    C_Timer.After(1, function() scan("1 s") end)
end

local debugEvents = CreateFrame("Frame")
for _, event in ipairs({"TALKINGHEAD_REQUESTED", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL",
    "CHAT_MSG_MONSTER_PARTY", "CHAT_MSG_RAID_BOSS_EMOTE"}) do
    pcall(debugEvents.RegisterEvent, debugEvents, event)
end
debugEvents:SetScript("OnEvent", arm)

-- /nrfkopf shows a sample line for a few seconds, to check the look without a quest.
SLASH_NRFKOPF1 = "/nrfkopf"
SlashCmdList.NRFKOPF = function(input)
    if type(input) == "string" and input:lower():find("debug", 1, true) then
        debugOn = not debugOn
        print("|cffd4af37NRF Kopf|r Debug " .. (debugOn and "an: scannt beim nächsten Sprechtext" or "aus"))
        if debugOn then scan("jetzt") end
        return
    end
    display("Testsprecher", "So sieht eine Ansage aus.")
    C_Timer.After(8, function() if line then line:Hide() end end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name ~= "Blizzard_TalkingHeadUI" then return end
    if UI.started then install() else C_Timer.After(1, install) end
end)
end)
