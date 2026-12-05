local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
-- Aurora for the Blizzard interface: every listed frame is skinned once when it is first shown.
-- All work on foreign frames runs inside pcall (UI.Foreign): a missing key or a changed template
-- in a new patch skips that piece and never raises an error.
local settings = config and config.account and config.account.ui or {}
if settings.blizzardSkin == false then return end

local Style = NRF.AuroraMenu(UI.Style)
local P = Style.Palette
local Skin = {}
UI.BlizzardSkin = Skin

local skinned = setmetatable({}, {__mode = "k"})
local hooked = setmetatable({}, {__mode = "k"})
local pages = setmetatable({}, {__mode = "k"})
local dialogs = setmetatable({}, {__mode = "k"})
local queue = {}

-- Window art that is hidden instead of hidden/shown, so Blizzard layout code stays untouched.
local artKeys = {"NineSlice", "Bg", "BG", "Background", "TitleBg", "TopTileStreaks", "PortraitContainer",
    "PortraitFrame", "Border", "BorderFrame", "TopBorderBar", "BotLeftCorner", "BotRightCorner",
    "TopLeftCorner", "TopRightCorner", "TopBorder", "BottomBorder", "LeftBorder", "RightBorder",
    "Shadows", "TitleContainerBg", "Parchment", "Stone"}
local artWords = {"ui%-frame", "framegeneral", "ui%-background", "dialogbox", "parchment", "marble",
    "paperdoll", "questframe", "ui%-panel%-", "ui%-frame%-", "metalborder", "uipanelbutton", "moneyframe", "merchant", "bankframe", "ui%-bag"}
local tabKeys = {"Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive",
    "LeftDisabled", "MiddleDisabled", "RightDisabled", "LeftHighlight", "MiddleHighlight", "RightHighlight"}

local function isTable(value)
    return type(value) == "table" and UI.Public(value)
end

local function fade(region)
    if isTable(region) and region.SetAlpha then pcall(region.SetAlpha, region, 0) end
end

local function nameOf(texture)
    local ok, atlas = pcall(texture.GetAtlas, texture)
    if ok and type(atlas) == "string" and atlas ~= "" then return atlas:lower() end
    local ok2, file = pcall(texture.GetTexture, texture)
    if ok2 and type(file) == "string" then return file:lower() end
    return ""
end

local function isArt(texture)
    local name = nameOf(texture)
    if name == "" or name:find("white8x8", 1, true) then return false end
    for _, word in ipairs(artWords) do
        if name:find(word) then return true end
    end
    return false
end

-- Art holders that also carry buttons (WorldMapFrame.BorderFrame holds the X and the maximize
-- button): only their textures fade, buttons and text stay. Plain art frames fade as a whole.
local function fadeArt(object, depth)
    if not isTable(object) then return end
    local children = object.GetChildren and {object:GetChildren()} or {}
    if depth > 3 or #children == 0 or not object.GetRegions then return fade(object) end
    for _, region in ipairs({object:GetRegions()}) do
        if UI.Public(region) and region.IsObjectType and region:IsObjectType("Texture") then fade(region) end
    end
    for _, child in ipairs(children) do
        if UI.Public(child) and not (child.IsObjectType and child:IsObjectType("Button")) then
            fadeArt(child, depth + 1)
        end
    end
end

local function stripArt(frame)
    for _, key in ipairs(artKeys) do fadeArt(frame[key], 1) end
    if frame.GetRegions then
        for _, region in ipairs({frame:GetRegions()}) do
            if UI.Public(region) and region.IsObjectType and region:IsObjectType("Texture") and isArt(region) then
                fade(region)
            end
        end
    end
end

local function tintThumb(bar)
    local thumb, track = bar.Thumb, bar.Track
    if isTable(thumb) then
        for _, key in ipairs({"Begin", "Middle", "End"}) do
            local piece = thumb[key]
            if isTable(piece) and piece.SetVertexColor then
                if piece.SetDesaturated then piece:SetDesaturated(true) end
                piece:SetVertexColor(P.frost[1], P.frost[2], P.frost[3], 1)
            end
        end
    end
    if isTable(track) then
        for _, key in ipairs({"Begin", "Middle", "End"}) do fade(track[key]) end
    end
end

local function textureName(button, getter)
    local texture = button[getter] and button[getter](button)
    return isTable(texture) and nameOf(texture) or ""
end

local function kind(child, parentKey)
    if not child.IsObjectType then return end
    local name = child.GetName and child:GetName() or ""
    if child:IsObjectType("Button") then
        local label = child.GetText and child:GetText()
        -- A labelled "Close" button (SettingsPanel.CloseButton) is a normal button, not the X.
        -- Parent keys vary: CloseButton, TopCloseButton (SplashFrame), ClosePanelButton.
        local key = type(parentKey) == "string" and parentKey or ""
        if (label == nil or label == "") and (key:find("CloseButton$") or key == "ClosePanelButton"
            or type(name) == "string" and name:find("CloseButton$")) then return "close" end
        if child:IsObjectType("CheckButton") and child.GetCheckedTexture and child:GetCheckedTexture() then
            -- Side tabs and profession buttons are CheckButtons too: with an icon they are not check boxes.
            return (isTable(child.Icon) or isTable(child.IconTexture)) and "slot" or "check"
        end
        if (label == nil or label == "") and (parentKey and tostring(parentKey):find("[Mm]ax") or parentKey and
            tostring(parentKey):find("[Mm]in") or type(name) == "string" and name:find("[Mm]aximize")
            or type(name) == "string" and name:find("[Mm]inimize")) then
            return "arrow"
        end
        if child.Left and child.Middle and child.Right then
            return (type(name) == "string" and name:find("Tab")) and "tab" or "button"
        end
        local normal = textureName(child, "GetNormalTexture")
        if normal:find("panel%-button") or normal:find("uipanelbutton") or normal:find("redbutton") then
            return "button"
        end
        if normal:find("quickslot") then return "slot" end
        if type(name) == "string" and name:find("Tab") and isTable(child.Icon) then return "slot" end
        if isTable(child.Icon) and (isTable(child.IconBorder) or isTable(child.Border)) then return "slot" end
    elseif child:IsObjectType("EditBox") then
        if child.Left or child.Middle or (type(name) == "string" and name:find("Box$")) then return "edit" end
    elseif child.Thumb and child.Track then
        return "scroll"
    elseif parentKey == "Inset" and child.IsObjectType and child:IsObjectType("Frame") then
        return "inset"
    end
end

-- Deep mode (spell book, professions, guild, ...): large Blizzard art such as parchment and row
-- backgrounds is replaced by an Aurora tone, and dark text is lightened. It repeats twice a second
-- while the window is open, because pooled rows and pages are created and recoloured later.
local deep = setmetatable({}, {__mode = "k"})
local checked = setmetatable({}, {__mode = "k"})

local function backing(texture)
    local parent = texture:GetParent()
    if not isTable(parent) or not parent.CreateTexture then return end
    local ok, drawLayer, sub = pcall(texture.GetDrawLayer, texture)
    local fill = parent:CreateTexture(nil, ok and drawLayer or "BACKGROUND", nil, math.max(-8, (sub or 0) - 1))
    fill:SetAllPoints(texture)
    fill:SetColorTexture(P.inset[1], P.inset[2], P.inset[3], .55)
end

-- Pictures that are content, not window art (warband campsite previews): never faded.
local function isContent(region)
    local frame = region:GetParent()
    for _ = 1, 8 do
        if not isTable(frame) then return false end
        local name = frame.GetName and frame:GetName()
        if type(name) == "string" and (name:find("WarbandScene") or name:find("Campsite")) then return true end
        frame = frame.GetParent and frame:GetParent()
    end
    return false
end

local function deepRegion(region, root)
    if checked[region] or not region.IsObjectType then return end
    if region:IsObjectType("Texture") then
        checked[region] = true
        if isContent(region) then return end
        local width, height = region:GetWidth(), region:GetHeight()
        local name = nameOf(region)
        local calendar = name:find("calendar", 1, true) and not name:find("holiday", 1, true)
        if type(width) == "number" and type(height) == "number" and name ~= ""
            and not name:find("white8x8", 1, true)
            and ((width >= 200 and height >= 24) or (width >= 120 and height >= 60)
                or (calendar and width >= 60 and height >= 20)) then
            fade(region)
            -- The talent and spellbook window keeps art far beyond its visible area. A fill behind
            -- each piece showed as shaded boxes around it; the window's own backdrop is enough.
            if root ~= PlayerSpellsFrame then backing(region) end
        end
    elseif region:IsObjectType("FontString") and region.GetTextColor then
        local r, g, b = region:GetTextColor()
        if type(r) == "number" and type(g) == "number" and type(b) == "number"
            and (.299 * r + .587 * g + .114 * b) < .45 then
            region:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1)
        end
    end
end

-- Bars (reputation, professions, ...) take the Aurora mint instead of Blizzard's blue and green.
local function tintBar(bar)
    local texture = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
    if isTable(texture) and texture.SetVertexColor then
        if texture.SetDesaturated then texture:SetDesaturated(true) end
        texture:SetVertexColor(P.mint[1], P.mint[2], P.mint[3], .85)
    end
end

local function deepPass(root)
    local left = 800
    local function visit(frame, depth)
        if left <= 0 or depth > 9 then return end
        left = left - 1
        if frame.IsObjectType and frame:IsObjectType("StatusBar") then pcall(tintBar, frame) end
        for _, region in ipairs({frame:GetRegions()}) do
            if UI.Public(region) then pcall(deepRegion, region, root) end
        end
        for _, child in ipairs({frame:GetChildren()}) do
            if UI.Public(child) then pcall(visit, child, depth + 1) end
        end
    end
    visit(root, 1)
end

-- Runs only while a deep window is open: process() shows it, and it hides itself once none is.
-- Gossip and quest windows fill their scroll lists only after OnShow, and Blizzard writes the
-- text in its dark parchment colour: a short burst repaints every frame so it never shows dark.
local ticker, elapsed, burst = CreateFrame("Frame"), 0, 0
ticker:Hide()
ticker:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    burst = burst - dt
    if elapsed < .5 and burst <= 0 then return end
    elapsed = 0
    local open = false
    for frame in pairs(deep) do
        if frame:IsShown() then
            open = true
            UI.Foreign(frame, deepPass)
        end
    end
    if not open then self:Hide() end
end)

local walk
local function arrowGlyph(button, parentKey)
    if button.auroraArrow then return end
    for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
        local texture = button[getter] and button[getter](button)
        if isTable(texture) then fade(texture) end
    end
    if button.SetHighlightTexture then
        pcall(button.SetHighlightTexture, button, "Interface\\Buttons\\WHITE8x8", "ADD")
        local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
        if isTable(highlight) and highlight.SetVertexColor then highlight:SetVertexColor(P.mint[1], P.mint[2], P.mint[3], .16) end
    end
    local name = button.GetName and button:GetName() or ""
    local key = tostring(parentKey or "") .. tostring(name)
    local grow = key:find("[Mm]ax") ~= nil
    -- Maximize points to the top right, minimize to the bottom left.
    local tip, tail, sx, sy = "TOPRIGHT", "BOTTOMLEFT", -1, -1
    if not grow then tip, tail, sx, sy = "BOTTOMLEFT", "TOPRIGHT", 1, 1 end
    local lines = {}
    local function line(a, ax, ay, b, bx, by)
        local l = button:CreateLine(nil, "OVERLAY", nil, 3)
        l:SetThickness(1.6)
        l:SetColorTexture(P.ink[1], P.ink[2], P.ink[3], 1)
        l:SetStartPoint(a, button, ax, ay)
        l:SetEndPoint(b, button, bx, by)
        lines[#lines + 1] = l
    end
    local ox = tip == "TOPRIGHT" and -6 or 6
    local oy = tip == "TOPRIGHT" and -6 or 6
    local tx = tail == "BOTTOMLEFT" and 6 or -6
    local ty = tail == "BOTTOMLEFT" and 6 or -6
    line(tail, tx, ty, tip, ox, oy)
    line(tip, ox, oy, tip, ox + sx * 6, oy)
    line(tip, ox, oy, tip, ox, oy + sy * 6)
    button.auroraArrow = lines
end

local function skinChild(child, parentKey)
    if skinned[child] then return end
    local what = kind(child, parentKey)
    if what == "button" or what == "tab" then
        if what == "tab" then for _, key in ipairs(tabKeys) do fade(child[key]) end end
        Style.Button(child)
    elseif what == "close" then
        Style.Close(child)
    elseif what == "check" then
        Style.Check(child)
    elseif what == "edit" then
        for _, key in ipairs({"Left", "Middle", "Right"}) do fade(child[key]) end
        Style.Inset(child)
        if child.SetTextColor then child:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1) end
    elseif what == "arrow" then
        -- The template art is a red plate with the glyph baked in: hide it and draw the arrow itself.
        for _, key in ipairs(tabKeys) do fade(child[key]) end
        Style.Icon(child)
        arrowGlyph(child, parentKey)
    elseif what == "slot" then
        fade(child.IconBorder); fade(child.Border); fade(child.Background); fade(child.IconOverlay)
        local normal = child.GetNormalTexture and child:GetNormalTexture()
        if isTable(normal) and nameOf(normal) ~= "" then fade(normal) end
        fade(child.SelectedTexture); fade(child.Selected); fade(child.TabBg)
        -- Side tabs carry their bevel as an unnamed, oversized texture behind the icon.
        if child.GetRegions then
            for _, region in ipairs({child:GetRegions()}) do
                if isTable(region) and nameOf(region):find("skilllinetab") then fade(region) end
            end
        end
        -- Native checked/highlight frames have their own size and do not fit the Aurora plate.
        for _, getter in ipairs({"GetPushedTexture", "GetCheckedTexture", "GetHighlightTexture"}) do
            local texture = child[getter] and child[getter](child)
            if isTable(texture) and nameOf(texture) ~= "" then
                fade(texture)
                if getter == "GetHighlightTexture" and child.SetHighlightTexture then
                    pcall(child.SetHighlightTexture, child, "Interface\\Buttons\\WHITE8x8", "ADD")
                    local own = child:GetHighlightTexture()
                    if isTable(own) and own.SetVertexColor then own:SetVertexColor(P.mint[1], P.mint[2], P.mint[3], .16) end
                end
            end
        end
        Style.Icon(child)
        if child.SetChecked and child.GetChecked and not hooked[child] then
            hooked[child] = true
            pcall(hooksecurefunc, child, "SetChecked", function(self, checked) pcall(Style.Select, self, checked and true) end)
            pcall(Style.Select, child, child:GetChecked() and true)
        end
    elseif what == "scroll" then
        tintThumb(child)
    elseif what == "inset" then
        fade(child.Bg); fade(child.NineSlice)
        Style.Inset(child)
    end
    if what then
        skinned[child] = true
    elseif child.IsObjectType and child:IsObjectType("Frame") and not child:IsObjectType("ItemButton") then
        stripArt(child)
    end
end

-- Direct children first; named keys give the template role (Inset, CloseButton).
function walk(frame, depth, budget)
    if depth > 4 or budget.left <= 0 then return end
    local named = {}
    for key, value in pairs(frame) do
        if type(key) == "string" and isTable(value) and value.GetObjectType then named[value] = key end
    end
    for _, child in ipairs({frame:GetChildren()}) do
        if UI.Public(child) and not skinned[child] then
            budget.left = budget.left - 1
            UI.Foreign(child, function(f) skinChild(f, named[f]) end)
        end
        if UI.Public(child) and budget.left > 0 then
            UI.Foreign(child, function(f)
                -- Item buttons and pooled rows carry no window art; their children are not walked.
                if not (f.IsObjectType and f:IsObjectType("ItemButton")) then walk(f, depth + 1, budget) end
            end)
        end
    end
end

-- The world map's events page has a plain yellow fill at the bottom (a colour, no file or atlas),
-- normally hidden under the parchment the skin fades. Only such unnamed BACKGROUND fills go.
local function fadeEventsFill()
    local events = isTable(QuestMapFrame) and QuestMapFrame.EventsFrame
    if not isTable(events) or not events.GetRegions then return end
    for _, region in ipairs({events:GetRegions()}) do
        if UI.Public(region) and region.IsObjectType and region:IsObjectType("Texture") and nameOf(region) == ""
            and region:GetDrawLayer() == "BACKGROUND" then
            fade(region)
        end
    end
end

local function skinWindow(frame)
    if skinned[frame] then return end
    skinned[frame] = true
    stripArt(frame)
    -- Dialogs (StaticPopup) have no title: a thin top strip instead of a header band over the text.
    Style.Window(frame, dialogs[frame] and 8 or 30)
    -- SettingsPanel has both: ClosePanelButton is the X, CloseButton the labelled button below.
    local close = frame.ClosePanelButton or frame.CloseButton
    if isTable(close) then skinChild(close, "CloseButton") end
end

-- The game menu builds its buttons from a pool after the frame is shown; they are plain buttons
-- with red template art, so they are skinned as panel buttons whenever the menu opens.
local function skinMenuButtons(frame)
    -- Pool buttons sit directly on the menu; dialog buttons may sit in a ButtonContainer.
    local children = {frame:GetChildren()}
    if dialogs[frame] then
        for _, container in ipairs(children) do
            if UI.Public(container) and container.GetChildren and not (container.IsObjectType and container:IsObjectType("Button")) then
                for _, child in ipairs({container:GetChildren()}) do children[#children + 1] = child end
            end
        end
    end
    for _, child in ipairs(children) do
        if UI.Public(child) and not skinned[child] then
            UI.Foreign(child, function(button)
                if button.IsObjectType and button:IsObjectType("Button") and button.GetText
                    and button:GetText() and button:GetText() ~= "" then
                    skinned[button] = true
                    for _, key in ipairs(tabKeys) do fade(button[key]) end
                    fade(button.Center); fade(button.Background); fade(button.BG)
                    Style.Button(button)
                end
            end)
        end
    end
end

local function process(frame)
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
        queue[frame] = true
        return
    end
    UI.Foreign(frame, function(f)
        if pages[f] then stripArt(f) else skinWindow(f) end
        if f == WorldMapFrame then fadeEventsFill() end
        walk(f, 1, {left = 400})
        if deep[f] then
            deepPass(f)
            burst = .6
            ticker:Show()
        end
        if f == GameMenuFrame or dialogs[f] then
            skinMenuButtons(f)
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() UI.Foreign(f, skinMenuButtons) end)
            end
        end
    end)
end

-- Frames that exist at login, and load-on-demand frames listed with their addon.
local frames = {
    {"CharacterFrame"}, {"ReputationFrame"}, {"CharacterFrame.ReputationFrame"}, {"ReputationDetailFrame"},
    {"ReputationFrame.ReputationDetailFrame"}, {"CharacterFrame.ReputationFrame.ReputationDetailFrame"},
    {"TokenFrame"}, {"CharacterFrame.TokenFrame"}, {"SpellBookFrame"}, {"PlayerSpellsFrame", "Blizzard_PlayerSpells"},
    {"GossipFrame"}, {"QuestFrame"}, {"MerchantFrame"}, {"MailFrame"}, {"OpenMailFrame"}, {"TradeFrame"},
    {"FriendsFrame"}, {"PVEFrame"}, {"ChannelFrame"}, {"HelpFrame"}, {"GameMenuFrame"}, {"DressUpFrame"},
    {"ItemTextFrame"}, {"PetStableFrame"}, {"TaxiFrame"}, {"BankFrame"}, {"ColorPickerFrame"},
    {"ChatConfigFrame"}, {"TimeManagerFrame"}, {"TokenFramePopup"}, {"QuestLogPopupDetailFrame"},
    {"LootFrame"}, {"ReadyCheckFrame"}, {"ContainerFrameCombinedBags"}, {"AddonList"}, {"SplashFrame"},
    {"StaticPopup1"}, {"StaticPopup2"}, {"StaticPopup3"}, {"StaticPopup4"},
    {"WorldMapFrame", "Blizzard_WorldMap"}, {"EncounterJournal", "Blizzard_EncounterJournal"},
    {"CollectionsJournal", "Blizzard_Collections"}, {"AchievementFrame", "Blizzard_AchievementUI"},
    {"AuctionHouseFrame", "Blizzard_AuctionHouseUI"}, {"ProfessionsFrame", "Blizzard_Professions"},
    {"ProfessionsCustomerOrdersFrame", "Blizzard_ProfessionsCustomerOrders"},
    {"CommunitiesFrame", "Blizzard_Communities"}, {"InspectFrame", "Blizzard_InspectUI"},
    {"CalendarFrame", "Blizzard_Calendar"}, {"MacroFrame", "Blizzard_MacroUI"},
    {"ItemUpgradeFrame", "Blizzard_ItemUpgradeUI"}, {"GuildBankFrame", "Blizzard_GuildBankUI"},
    {"ProfessionsBookFrame", "Blizzard_ProfessionsBook"}, {"GuildFrame"},
    {"ItemSocketingFrame", "Blizzard_ItemSocketingUI"}, {"ClassTrainerFrame", "Blizzard_TrainerUI"},
    {"SettingsPanel", "Blizzard_Settings"}, {"ScrappingMachineFrame", "Blizzard_ScrappingMachineUI"},
    {"ItemInteractionFrame", "Blizzard_ItemInteractionUI"}, {"VoidStorageFrame", "Blizzard_VoidStorageUI"},
    {"PlayerChoiceFrame", "Blizzard_PlayerChoice"}, {"WeeklyRewardsFrame", "Blizzard_WeeklyRewards"},
    {"GenericTraitFrame", "Blizzard_GenericTraitUI"}, {"HousingDashboardFrame", "Blizzard_HousingDashboard"},
    {"QuestMapFrame.DetailsFrame", "Blizzard_WorldMap"},
}
for index = 1, 13 do frames[#frames + 1] = {"ContainerFrame" .. index} end

local deepNames = {PlayerSpellsFrame = true, SpellBookFrame = true, ProfessionsFrame = true,
    ProfessionsBookFrame = true, CommunitiesFrame = true, CollectionsJournal = true, EncounterJournal = true,
    AchievementFrame = true, MerchantFrame = true, CalendarFrame = true, ProfessionsCustomerOrdersFrame = true, FriendsFrame = true,
    QuestFrame = true, GossipFrame = true, GuildFrame = true, ReputationFrame = true, TokenFrame = true,
    ["CharacterFrame.ReputationFrame"] = true, ["CharacterFrame.TokenFrame"] = true,
    ["ReputationFrame.ReputationDetailFrame"] = true, ReputationDetailFrame = true,
    ["CharacterFrame.ReputationFrame.ReputationDetailFrame"] = true,
    -- Quest details in the world map's quest log only: the map itself must keep its large tiles.
    ["QuestMapFrame.DetailsFrame"] = true}

-- Content pages of a window (no window frame of their own): only their art and controls are skinned.
local pageNames = {["ReputationFrame"] = true, ["CharacterFrame.ReputationFrame"] = true,
    ["QuestMapFrame.DetailsFrame"] = true,
    ["TokenFrame"] = true, ["CharacterFrame.TokenFrame"] = true}

local function resolve(name)
    local object = _G
    for part in name:gmatch("[^.]+") do
        if not isTable(object) then return end
        object = object[part]
    end
    return object
end

local function hookFrame(name)
    local frame = resolve(name)
    if not isTable(frame) or hooked[frame] or not frame.HookScript then return end
    hooked[frame] = true
    if deepNames[name] then deep[frame] = true end
    if pageNames[name] then pages[frame] = true end
    if name:find("^StaticPopup%d$") then dialogs[frame] = true end
    UI.Foreign(frame, function(f)
        f:HookScript("OnShow", process)
        if f:IsShown() then process(f) end
    end)
end

function Skin.Apply()
    for _, entry in ipairs(frames) do hookFrame(entry[1]) end
end

-- New page in an open gossip or quest window (no new OnShow): repaint right away.
local pageEvents = CreateFrame("Frame")
for _, event in ipairs({"GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE"}) do
    pcall(pageEvents.RegisterEvent, pageEvents, event)
end
local function repaintSoon()
    for frame in pairs(deep) do
        if frame:IsShown() then
            burst = .6
            ticker:Show()
            return
        end
    end
end
-- Another quest in an open quest log or popup fills the same frames anew.
if type(QuestInfo_Display) == "function" then hooksecurefunc("QuestInfo_Display", repaintSoon) end
pageEvents:SetScript("OnEvent", repaintSoon)

-- Dialog and menu buttons are created lazily by pools; skin them whenever the owner is shown again.
local function hookTabs()
    local function mark(tab, selected)
        if isTable(tab) and skinned[tab] and Style.Select then Style.Select(tab, selected) end
    end
    if type(PanelTemplates_SelectTab) == "function" then
        hooksecurefunc("PanelTemplates_SelectTab", function(tab) pcall(mark, tab, true) end)
    end
    if type(PanelTemplates_DeselectTab) == "function" then
        hooksecurefunc("PanelTemplates_DeselectTab", function(tab) pcall(mark, tab, false) end)
    end
end

----------------------------------------------------------------------------------------------
-- Merchant: two pages side by side (items 1-10 left, 11-20 right).
----------------------------------------------------------------------------------------------
local merchant = {ready = false}
local PER_PAGE, GAP = 20, 24

local function itemButton(index) return _G["MerchantItem" .. index] end

local function capture()
    if merchant.captured then return true end
    local frame = MerchantFrame
    if not isTable(frame) or not itemButton(1) or not itemButton(2) or not itemButton(3) then return false end
    merchant.width = frame:GetWidth()
    merchant.second = {itemButton(2):GetPoint()}
    merchant.third = {itemButton(3):GetPoint()}
    merchant.buyback = {}
    for index = 11, 12 do
        local button = itemButton(index)
        if button then merchant.buyback[index] = {button:GetPoint()} end
    end
    merchant.captured = true
    return true
end

local function createButtons()
    for index = 1, PER_PAGE do
        if not itemButton(index) then
            local ok = pcall(CreateFrame, "Frame", "MerchantItem" .. index, MerchantFrame, "MerchantItemTemplate")
            if not ok or not itemButton(index) then return false end
        end
    end
    return true
end

local function layoutMerchant()
    if not merchant.ready or InCombatLockdown() then return end
    local frame = MerchantFrame
    local items = GetMerchantNumItems and GetMerchantNumItems() or 0
    local wide = (frame.selectedTab == nil or frame.selectedTab == 1) and type(items) == "number" and items > 10
    if wide then
        local first, second = itemButton(1), itemButton(2)
        local blockWidth = (second:GetRight() and first:GetLeft()) and (second:GetRight() - first:GetLeft()) or 316
        merchant.extent = merchant.extent or blockWidth + GAP
        frame:SetWidth(merchant.width + merchant.extent)
        for index = 11, PER_PAGE do
            local button = itemButton(index)
            button:ClearAllPoints()
            if index <= items - ((frame.page or 1) - 1) * PER_PAGE then button:Show() end
            local slot = index - 10
            if slot == 1 then
                button:SetPoint("TOPLEFT", second, "TOPRIGHT", GAP, 0)
            elseif slot % 2 == 0 then
                local p = merchant.second
                button:SetPoint(p[1], itemButton(index - 1), p[3], p[4], p[5])
            else
                local p = merchant.third
                button:SetPoint(p[1], itemButton(index - 2), p[3], p[4], p[5])
            end
        end
    else
        frame:SetWidth(merchant.width)
        for index, p in pairs(merchant.buyback) do
            local button = itemButton(index)
            button:ClearAllPoints()
            button:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
        for index = (BUYBACK_ITEMS_PER_PAGE or 12) + 1, PER_PAGE do
            local button = itemButton(index)
            if button then button:Hide() end
        end
    end
end

function Skin.SetupMerchant()
    if merchant.ready or settings.merchantWide == false then return end
    if InCombatLockdown() or type(MerchantFrame_Update) ~= "function" then return end
    if not capture() or not createButtons() then return end
    -- Only now is it safe to change the page size: all 20 buttons exist.
    MERCHANT_ITEMS_PER_PAGE = PER_PAGE
    merchant.ready = true
    hooksecurefunc("MerchantFrame_Update", layoutMerchant)
    for _, name in ipairs({"MerchantRepairAllButton", "MerchantRepairItemButton", "MerchantGuildBankRepairButton",
        "MerchantSellAllJunkButton", "MerchantBuyBackItemItemButton"}) do
        local button = _G[name]
        if isTable(button) then UI.Foreign(button, function(f) skinChild(f, nil) end) end
    end
    if MerchantFrame:IsShown() then pcall(MerchantFrame_Update) end
end

----------------------------------------------------------------------------------------------
-- Baganator: registers an Aurora skin through its skin API when the addon is present.
----------------------------------------------------------------------------------------------
local function skinBaganatorRegion(details)
    if not isTable(details) or not isTable(details.region) then return end
    local region, regionType = details.region, details.regionType
    UI.Foreign(region, function(f)
        if regionType == "ButtonFrame" then
            stripArt(f)
            if not skinned[f] then skinned[f] = true; Style.Window(f, 24) end
            walk(f, 1, {left = 200})
            if not hooked[f] and f.HookScript then
                hooked[f] = true
                -- Baganator builds its toolbar buttons after the window; skin them on every show.
                f:HookScript("OnShow", function(self)
                    UI.Foreign(self, function(frame) walk(frame, 1, {left = 200}) end)
                end)
            end
        elseif type(regionType) == "string" and regionType:find("Button") and regionType ~= "ItemButton"
            and regionType ~= "ButtonFrame" then
            if not skinned[f] then
                skinned[f] = true
                for _, key in ipairs(tabKeys) do fade(f[key]) end
                Style.Button(f)
            end
        elseif regionType == "SearchBox" or regionType == "EditBox" then
            if not skinned[f] then
                skinned[f] = true
                for _, key in ipairs({"Left", "Middle", "Right"}) do fade(f[key]) end
                Style.Inset(f)
            end
        elseif regionType == "CheckBox" then
            if not skinned[f] then skinned[f] = true; Style.Check(f) end
        elseif regionType == "TrimScrollBar" or regionType == "ScrollBar" then
            tintThumb(f)
        end
    end)
end

function Skin.SetupBaganator()
    if settings.baganatorSkin == false or Skin.baganator then return end
    local skins = Baganator and Baganator.API and Baganator.API.Skins
    if not isTable(skins) then return end
    Skin.baganator = true
    local handler = function(details) pcall(skinBaganatorRegion, details) end
    if type(skins.RegisterSkin) == "function" then
        pcall(skins.RegisterSkin, "NoRushFlow Aurora", "norushflow", handler)
        -- Select it once; afterwards the player's own choice in the Baganator options stays.
        local baganator = Baganator
        if not settings.baganatorSkinSelected and isTable(baganator.Config) and baganator.Config.Set then
            settings.baganatorSkinSelected = true
            local option = isTable(baganator.Config.Options) and baganator.Config.Options.CURRENT_SKIN
                or "current_skin"
            pcall(baganator.Config.Set, option, "norushflow")
        end
    elseif type(skins.RegisterListener) == "function" then
        pcall(skins.RegisterListener, handler)
        if type(skins.GetAllFrames) == "function" then
            local ok, all = pcall(skins.GetAllFrames)
            if ok and type(all) == "table" then
                for _, details in ipairs(all) do handler(details) end
            end
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_ENABLED" then
        for frame in pairs(queue) do queue[frame] = nil; process(frame) end
        Skin.SetupMerchant()
    elseif event == "PLAYER_LOGIN" then
        hookTabs()
        Skin.Apply()
        Skin.SetupMerchant()
        Skin.SetupBaganator()
    elseif name == "Baganator" then
        Skin.SetupBaganator()
    elseif type(name) == "string" and name:find("^Blizzard_") then
        Skin.Apply()
    end
end)
end)
