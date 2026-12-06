local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
local Style = UI.Style
-- The talking head (Blizzard_TalkingHeadUI) becomes a quiet text line at the top centre: speaker and text, no
-- portrait. Blizzard's frame keeps running (voice, timing, closing) but stays invisible and clickless.
-- Switch off with config.account.ui.talkingHead = false.
local uiDB = config and config.account and config.account.ui
local skinOn = not (uiDB and uiDB.blizzardSkin == false)
local Color = skinOn and NRF.AuroraMenu(Style).Color or Style.Color
local WIDTH, PAD = 560, 12

local line, installed, display

local function create()
    if line then return line end
    line = UI.Panel(UIParent, WIDTH, 60)
    line:SetFrameStrata("MEDIUM")
    line:SetPoint("TOP", UIParent, "TOP", 0, -96)
    line:EnableMouse(false)
    -- Text only: neither a box nor a border, a shadow keeps it readable.
    line:SetBackdropColor(0, 0, 0, 0)
    line:SetBackdropBorderColor(0, 0, 0, 0)
    line.name = Style.Text(line, "heading", Color.gold)
    line.name:SetPoint("TOP", line, "TOP", 0, -PAD + 2)
    line.name:SetWidth(WIDTH - 2 * PAD)
    line.name:SetJustifyH("CENTER")
    line.text = Style.Text(line, "body", Color.text)
    line.text:SetPoint("TOP", line.name, "BOTTOM", 0, -4)
    line.text:SetWidth(WIDTH - 2 * PAD)
    line.text:SetJustifyH("CENTER")
    line.text:SetWordWrap(true)
    for _, text in ipairs({line.name, line.text}) do
        text:SetShadowOffset(1, -1)
        text:SetShadowColor(0, 0, 0, 1)
    end
    line.fade = line:CreateAnimationGroup()
    local fade = line.fade:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(.4)
    line:SetScript("OnShow", function(self) self.fade:Play() end)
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

function display(speaker, message)
    if not readable(message) then return end
    create()
    line.name:SetText(readable(speaker) and speaker or "")
    line.text:SetText(message)
    local nameHeight = readable(speaker) and (line.name:GetStringHeight() + 4) or 0
    line.name:SetShown(readable(speaker))
    line.text:ClearAllPoints()
    line.text:SetPoint("TOP", line, "TOP", 0, -PAD + 2 - nameHeight)
    line:SetHeight(PAD * 2 - 4 + nameHeight + line.text:GetStringHeight())
    line:Show()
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

-- /nrfkopf shows a sample line for a few seconds, to check the look without a quest.
SLASH_NRFKOPF1 = "/nrfkopf"
SlashCmdList.NRFKOPF = function()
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
