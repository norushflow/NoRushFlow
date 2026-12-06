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

-- Values from Blizzard APIs can be secret in 12.x: never compare or test them directly.
local function plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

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
        -- Blizzard's frame never opens (no portrait, no model): we take the line event ourselves, play the
        -- voice-over and show the text. Without the event Blizzard's frame has nothing to display.
        if native.UnregisterEvent then
            local ok = pcall(native.UnregisterEvent, native, "TALKINGHEAD_REQUESTED")
            if ok then
                local own = CreateFrame("Frame")
                local token = 0
                own:RegisterEvent("TALKINGHEAD_REQUESTED")
                own:RegisterEvent("TALKINGHEAD_CLOSE")
                own:RegisterEvent("LOADING_SCREEN_ENABLED")
                own:SetScript("OnEvent", function(_, event)
                    token = token + 1
                    if event ~= "TALKINGHEAD_REQUESTED" then
                        if line then line:Hide() end
                        return
                    end
                    local good, _, _, vo, duration, _, _, speaker, message = pcall(C_TalkingHead.GetCurrentLineInfo)
                    if not good then return end
                    vo, duration = plain(vo), plain(duration)
                    if type(vo) == "number" and vo > 0 then pcall(PlaySound, vo, "Talking Head", true, true) end
                    display(speaker, message)
                    local mine = token
                    C_Timer.After((type(duration) == "number" and duration or 6) + 1, function()
                        if mine == token and line then line:Hide() end
                    end)
                end)
            end
        end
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

local patterns = {"ortrait", "peaker", "ubtitle", "ialog", "alk", "hat", "ubble", "cene", "Model", "Head", "Cinematic"}
local function matches(text)
    if type(text) ~= "string" then return false end
    local lower = text:lower()
    for _, pattern in ipairs(patterns) do if lower:find(pattern:lower(), 1, true) then return true end end
    return false
end

local report, copyWindow = {}, nil
local function showReport()
    if not copyWindow then
        copyWindow = CreateFrame("Frame", "NRFKopfDebug", UIParent, "BasicFrameTemplateWithInset")
        copyWindow:SetSize(640, 420)
        copyWindow:SetPoint("CENTER")
        copyWindow:SetFrameStrata("DIALOG")
        copyWindow:SetMovable(true)
        copyWindow:EnableMouse(true)
        copyWindow:RegisterForDrag("LeftButton")
        copyWindow:SetScript("OnDragStart", copyWindow.StartMoving)
        copyWindow:SetScript("OnDragStop", copyWindow.StopMovingOrSizing)
        local scroll = CreateFrame("ScrollFrame", nil, copyWindow, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 10, -30)
        scroll:SetPoint("BOTTOMRIGHT", -30, 10)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(580)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() copyWindow:Hide() end)
        scroll:SetScrollChild(edit)
        copyWindow.edit = edit
    end
    copyWindow.edit:SetText(table.concat(report, "\n"))
    copyWindow:Show()
    copyWindow.edit:HighlightText()
    copyWindow.edit:SetFocus()
end

local function scan(label)
    report = {"NRF Kopf " .. label .. " (Strg+A, Strg+C zum Kopieren)"}
    local function out(text) report[#report + 1] = text end
    local count = 0
    local frame = EnumerateFrames()
    while frame do
        pcall(function()
            local ok, forbidden = pcall(frame.IsForbidden, frame)
            if ok and not forbidden and count < 80 then
                local okType, kind = pcall(frame.GetObjectType, frame)
                if okType and type(kind) == "string" and frame:IsVisible() and frame:GetEffectiveAlpha() > 0 then
                    local name = frame.GetName and frame:GetName()
                    local framePath = path(frame)
                    if (kind:find("Model", 1, true) or matches(framePath)) and not framePath:find("NRF", 1, true) then
                        count = count + 1
                        local _, _, w, h = frame:GetRect()
                        out(string.format("FRAME %s %s a=%.2f %sx%s", kind, framePath, frame:GetEffectiveAlpha(), tostring(w and math.floor(w)), tostring(h and math.floor(h))))
                    end
                    for _, region in ipairs({frame:GetRegions()}) do
                        if region:IsVisible() and count < 80 then
                            local regionType = region:GetObjectType()
                            if regionType == "Texture" then
                                local atlas = region.GetAtlas and region:GetAtlas()
                                local texture = region.GetTexture and region:GetTexture()
                                local id = type(atlas) == "string" and atlas or (type(texture) == "string" and texture) or nil
                                if id and (id:lower():find("portrait", 1, true) or id:lower():find("head", 1, true)) then
                                    count = count + 1
                                    out("TEXTURE " .. id .. " in " .. framePath)
                                end
                            elseif regionType == "FontString" then
                                local text = region:GetText()
                                if UI.Public(text) and type(text) == "string" and text ~= "" and (text:find("bereits", 1, true)
                                    or text:find("Fangzahn", 1, true)) then
                                    count = count + 1
                                    out("TEXT '" .. text:sub(1, 60) .. "' in " .. framePath .. " strata " .. frame:GetFrameStrata())
                                end
                            end
                        end
                    end
                end
            end
        end)
        frame = EnumerateFrames(frame)
    end
    if count == 0 then out("keine Treffer") end
    showReport()
end

local debugOn
function arm()
    if not debugOn then return end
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
