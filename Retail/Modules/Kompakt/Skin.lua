local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
local K = UI.Kompakt
-- Aurora Kompakt, part two: the look of Blizzard's own frames (action buttons, player auras, chat,
-- quest tracker) and of the NoRushFlow strip and minimap. Everything here only changes how things are
-- drawn: no frame is moved, resized, hidden or re-parented, no setting or binding is written. All work
-- on foreign frames runs through UI.Foreign (pcall), so a changed template in a new patch skips that
-- piece instead of raising an error. Our own bookkeeping lives in weak tables, never on Blizzard frames.
-- The compact UI is always on (K.active is a constant true).
local Style = UI.Style
local pal = K.pal
local unpack = unpack or table.unpack
local weak = function() return setmetatable({}, {__mode = "k"}) end

local function fade(region)
    if not region or type(region) == "function" then return end
    if region.SetAlpha then region:SetAlpha(0) end
    if region.SetVertexColor then region:SetVertexColor(0, 0, 0, 0) end
end

-- One element of the skin must never stop the rest: every step runs under pcall, the first error of a
-- step is kept in K.skinErrors (for /nrf ui kompakt status and tests), the others carry on.
K.skinErrors = K.skinErrors or {}
local function try(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and #K.skinErrors < 20 then
        local line = label .. ": " .. tostring(err)
        for _, known in ipairs(K.skinErrors) do if known == line then return ok end end
        K.skinErrors[#K.skinErrors + 1] = line
    end
    return ok
end
-- A plate is built once per frame: the slot is claimed (false) before the build, so a failing build is
-- not retried at every skin pass (no half plates piling up) and a second pass never adds a duplicate.
local function plateOnce(store, key, label, build)
    if store[key] ~= nil then return store[key] or nil end
    store[key] = false
    local ok, plate = pcall(build)
    if ok then store[key] = plate
    elseif #K.skinErrors < 20 then K.skinErrors[#K.skinErrors + 1] = label .. ": " .. tostring(plate) end
    return ok and plate or nil
end
-- Plain SetFont (colour, shadow and flags stay) for Blizzard texts; only where Fira has the glyphs.
local function plainFont(region, size, flags)
    local file = K.FontFile()
    if not file or not region or type(region) == "function" or not region.SetFont then return end
    local _, current, currentFlags = region:GetFont()
    if not UI.Public(current) or type(current) ~= "number" then return end
    region:SetFont(file, size or current, flags or currentFlags or "")
end

---------------------------------------------------------------------------------------------------
-- Action buttons: dark square slot, thin rim, real icon cropped to the edge, readable key,
-- count and cooldown numbers. Size and position stay whatever the layout (Edit Mode) says.
---------------------------------------------------------------------------------------------------
local buttons = {
    {"ActionButton", 12}, {"MultiBarBottomLeftButton", 12}, {"MultiBarBottomRightButton", 12},
    {"MultiBarRightButton", 12}, {"MultiBarLeftButton", 12}, {"MultiBar5Button", 12},
    {"MultiBar6Button", 12}, {"MultiBar7Button", 12},
    {"StanceButton", NUM_STANCE_SLOTS or 10}, {"PetActionButton", NUM_PET_ACTION_SLOTS or 10},
}
local slotStyled = weak()
local SLOT_EDGE = {0, 0, 0, .62}
local WHITE = "Interface\\Buttons\\WHITE8X8"
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- A state picture of the slot (selection, mouse over, pressed, attack flash) as a flat colour over exactly the
-- slot: Blizzard's pictures are frames with their own, larger size and left gaps. Only textures; never in combat
-- (a texture of a secure button is anchored there), only while Blizzard's atlas is still on it.
local function flat(texture, slot, color, blend)
    if type(texture) ~= "table" or not texture.SetColorTexture then return end
    if texture.GetAtlas and not texture:GetAtlas() and texture.nrfFlat then return end
    texture.nrfFlat = true
    if texture.SetAllPoints then texture:SetAllPoints(slot) end
    -- The alpha belongs to the colour itself: the pet bar calls SetAlpha(1) on its checked texture,
    -- which would turn a white picture with a faint vertex alpha into a solid white square.
    if texture.SetTexCoord then texture:SetTexCoord(0, 1, 0, 1) end
    if texture.SetVertexColor then texture:SetVertexColor(1, 1, 1, 1) end
    texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    if blend and texture.SetBlendMode then texture:SetBlendMode(blend) end
end
local COOLDOWN_KEYS = {"cooldown", "Cooldown", "chargeCooldown"}
-- Icon, state pictures and cooldowns on exactly the slot area (no gaps between icon and rim).
local function fitSlot(slot)
    if inCombat() then return end
    local icon = slot.icon or slot.Icon
    if type(icon) == "table" and icon.SetAllPoints then icon:SetAllPoints(slot) end
    -- Selected / active slot: only a quiet neutral lightening inside the slot, no line and no gold.
    flat(slot.GetCheckedTexture and slot:GetCheckedTexture(), slot, {1, 1, 1, .14})
    flat(slot.GetHighlightTexture and slot:GetHighlightTexture(), slot, {1, 1, 1, .16}, "ADD")
    flat(slot.GetPushedTexture and slot:GetPushedTexture(), slot, {0, 0, 0, .40})
    flat(slot.Flash, slot, {.85, .15, .12, .38})
    for _, key in ipairs({"SpellHighlightTexture", "NewActionTexture"}) do
        local texture = slot[key]
        if type(texture) == "table" and texture.SetAllPoints then texture:SetAllPoints(slot) end
    end
    for _, key in ipairs(COOLDOWN_KEYS) do
        local cooldown = slot[key]
        if type(cooldown) == "table" and cooldown.SetAllPoints then cooldown:SetAllPoints(slot) end
    end
end
-- A picture of the game that stays invisible: alpha 0, and 0 again right after any later SetAlpha of the game.
local heldHidden = weak()
local function holdHidden(region)
    if type(region) ~= "table" or not region.SetAlpha then return end
    fade(region)
    if heldHidden[region] then return end
    heldHidden[region] = true
    if hooksecurefunc then
        local busy
        pcall(hooksecurefunc, region, "SetAlpha", function(self, alpha)
            if busy or alpha == 0 then return end
            busy = true
            self:SetAlpha(0)
            busy = false
        end)
    end
end

local function styleSlotBody(slot)
        if not slotStyled[slot] then
            slotStyled[slot] = true
            local back = slot:CreateTexture(nil, "BACKGROUND", nil, -7)
            back:SetAllPoints(slot)
            back:SetColorTexture(unpack(pal.track))
            -- Hairline in a neutral dark tone (no gold: the gold rim of the palette is for panels, not for slots).
            K.Rim(slot, SLOT_EDGE, "OVERLAY", 6)
            -- Square icon: take the rounded mask off once.
            local icon = slot.icon or slot.Icon
            if icon and slot.IconMask and icon.RemoveMaskTexture then pcall(icon.RemoveMaskTexture, icon, slot.IconMask) end
            -- Blizzard re-applies its pictures when the state changes: put ours back (never in combat).
            if hooksecurefunc then
                for _, method in ipairs({"UpdateState", "SetChecked"}) do
                    if type(slot[method]) == "function" then
                        pcall(hooksecurefunc, slot, method, function(self)
                            if not inCombat() then fitSlot(self) end
                        end)
                    end
                end
            end
        end
        fade(slot.SlotArt)
        fade(slot.SlotBackground)
        -- Extra action / zone ability buttons: the riveted frame and banner picture.
        holdHidden(slot.style)
        holdHidden(slot.Style)
        fade(slot.NormalTexture)
        if slot.GetNormalTexture then fade(slot:GetNormalTexture()) end
        local icon = slot.icon or slot.Icon
        if icon and icon.SetTexCoord then icon:SetTexCoord(.07, .93, .07, .93) end
        if slot.HotKey then K.Font(slot.HotKey, K.Size("key"), "OUTLINE") end
        if slot.Count then K.Font(slot.Count, K.Size("count"), "OUTLINE") end
        if slot.Name then K.Font(slot.Name, K.Size("small"), "OUTLINE") end
        for _, key in ipairs(COOLDOWN_KEYS) do
            local cooldown = slot[key]
            if type(cooldown) == "table" then
                if cooldown.SetUseCircularEdge then cooldown:SetUseCircularEdge(false) end
                if key ~= "chargeCooldown" then
                    local name = K.FontName(K.Size("cooldown"), "OUTLINE")
                    if name and cooldown.SetCountdownFont then cooldown:SetCountdownFont(name) end
                    -- Square swipe over the whole slot (the game's swipe picture is the rounded icon shape).
                    if cooldown.SetSwipeTexture then cooldown:SetSwipeTexture(WHITE) end
                    if cooldown.SetSwipeColor then cooldown:SetSwipeColor(0, 0, 0, .72) end
                end
            end
        end
        fitSlot(slot)
end
local function styleSlot(button)
    UI.Foreign(button, function(slot)
        local name = slot.GetName and slot:GetName()
        try("slot " .. tostring(UI.Public(name) and name or "?"), styleSlotBody, slot)
    end)
end

-- Extra action button and the zone ability buttons (the pool of ZoneAbilityFrame's container) get the same look.
-- Only textures; changed outside combat, afterwards when the game re-sets them.
local zoneHooked
-- Textures of the game that belong to the riveted frame / banner of these buttons (the file name tells).
local FRAME_PICTURES = {"extrabutton", "spellpush", "unitpoweralt", "quickslot"}
local function holdFramePictures(slot)
    if type(slot) ~= "table" or not slot.GetRegions then return end
    for _, region in ipairs({slot:GetRegions()}) do
        if type(region) == "table" and region.GetObjectType and region:GetObjectType() == "Texture" and region.GetTexture then
            local file = region:GetTexture()
            if type(file) == "string" then
                file = file:lower()
                for _, word in ipairs(FRAME_PICTURES) do
                    if file:find(word, 1, true) then holdHidden(region) break end
                end
            end
        end
    end
end
local function styleSpecialButtons()
    if inCombat() then return end
    try("extra button", function()
        local extra = _G.ExtraActionButton1
        styleSlot(extra)
        UI.Foreign(extra, holdFramePictures)
    end)
    try("zone ability", function()
        UI.Foreign(_G.ZoneAbilityFrame, function(frame)
            -- The banner / riveted frame of the whole frame (not of a button): Blizzard sets it again at each update.
            holdHidden(frame.Style)
            local container = frame.SpellButtonContainer
            if type(container) == "table" and container.EnumerateActive then
                for spell in container:EnumerateActive() do
                    styleSlot(spell)
                    UI.Foreign(spell, holdFramePictures)
                end
            end
            if not zoneHooked and hooksecurefunc and type(frame.UpdateDisplayedZoneAbilities) == "function" then
                zoneHooked = true
                pcall(hooksecurefunc, frame, "UpdateDisplayedZoneAbilities", function()
                    if not inCombat() then try("zone ability update", styleSpecialButtons) end
                end)
            end
        end)
    end)
end

local function styleActionButtons()
    for _, entry in ipairs(buttons) do
        try("bar " .. entry[1], function()
            for index = 1, entry[2] do styleSlot(_G[entry[1] .. index]) end
        end)
    end
    try("special buttons", styleSpecialButtons)
end

---------------------------------------------------------------------------------------------------
-- Player buffs and debuffs (Blizzard's own frames, kept where they are).
---------------------------------------------------------------------------------------------------
local function styleAura(button, harmful)
    UI.Foreign(button, function(aura)
        local icon = aura.Icon
        if icon and icon.SetTexCoord then icon:SetTexCoord(.07, .93, .07, .93) end
        if aura.Duration then K.Font(aura.Duration, K.Size("aura"), "OUTLINE") end
        if aura.Count then K.Font(aura.Count, K.Size("aura"), "OUTLINE") end
        -- Buffs: just the icon with the time under it, no frame. Debuffs keep Blizzard's own border,
        -- it carries the dispel colour.
        if not harmful then
            if aura.Border and type(aura.Border) ~= "function" then fade(aura.Border) end
            if aura.Duration and aura.Duration.SetShadowOffset then
                aura.Duration:SetShadowColor(0, 0, 0, .9)
                aura.Duration:SetShadowOffset(1, -1)
            end
        end
    end)
end

local function styleAuras()
    for _, entry in ipairs({{"BuffFrame", false}, {"DebuffFrame", true}}) do
        UI.Foreign(_G[entry[1]], function(frame)
            local list = frame.auraFrames
            if type(list) ~= "table" then return end
            for _, button in ipairs(list) do styleAura(button, entry[2]) end
        end)
    end
end

---------------------------------------------------------------------------------------------------
-- Chat: Fira text, flat input line. The chat settings of the game (size, colours, tabs) stay.
---------------------------------------------------------------------------------------------------
-- The small chat buttons (menu, channels, voice, social, scroll): a dark plate with cut corners and a thin rim,
-- the icon tinted in the accent colour. The two main buttons (chat menu, channels) get a drawn glyph instead
-- of Blizzard's pictures (a bubble and a hash), made of lines in the shape language of the preset.
-- Textures only; clicks, positions and secure behaviour stay.
local Shape = NRF.KompaktShape
local chatButtons = weak()
local function dim(color, alpha) return {color[1], color[2], color[3], alpha} end
-- Every chat button gets a drawn glyph, all on the same 24 px plate (the clickable area stays as the game made it).
local BUTTON_GLYPH = {ChatFrameMenuButton = "bubble", ChatFrameChannelButton = "channels",
    QuickJoinToastButton = "contacts", FriendsMicroButton = "contacts",
    ChatFrameToggleVoiceDeafenButton = "headset", ChatFrameToggleVoiceMuteButton = "mic",
    ChatFrame1ButtonFrameUpButton = "up", ChatFrame1ButtonFrameDownButton = "down",
    ChatFrame1ButtonFrameBottomButton = "bottom"}
local BUTTON_SIZE = 24
local function styleChatButton(name)
    UI.Foreign(_G[name], function(button)
        local glyphKind = BUTTON_GLYPH[name]
        if chatButtons[button] == nil then
            local state = {}
            chatButtons[button] = state
            -- Same plate size on every glyph button: grow or shrink the game's button box to 24 px.
            local insetX, insetY = 0, 0
            if glyphKind then
                local width, height = button.GetWidth and button:GetWidth(), button.GetHeight and button:GetHeight()
                if UI.Public(width) and type(width) == "number" and width > 0 then insetX = (width - BUTTON_SIZE) / 2 end
                if UI.Public(height) and type(height) == "number" and height > 0 then insetY = (height - BUTTON_SIZE) / 2 end
            end
            try(name .. " plate", function()
                state.plate = Shape.Plate(button, {cut = 4, corners = "tl,br", fill = pal.plate, border = dim(pal.rim, .8),
                    outset = {-insetX, -insetY, -insetX, -insetY}})
            end)
            if glyphKind then
                try(name .. " glyph", function() state.glyph = Shape.Glyph(button, glyphKind, pal.accent, 1.5) end)
                if button.HookScript then
                    local function over(on)
                        if state.plate then state.plate:SetBorder(on and pal.accent or dim(pal.rim, .8)) end
                        if state.glyph then state.glyph:SetColor(on and pal.ink or pal.accent) end
                    end
                    pcall(button.HookScript, button, "OnEnter", function() over(true) end)
                    pcall(button.HookScript, button, "OnLeave", function() over(false) end)
                end
            end
        end
        for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture"}) do
            local texture = button[getter] and button[getter](button)
            if texture and texture.SetVertexColor then
                if glyphKind then fade(texture) else texture:SetVertexColor(pal.accent[1], pal.accent[2], pal.accent[3]) end
            end
        end
        if glyphKind then
            local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
            if highlight then fade(highlight) end
            -- Pictures of the social button (friends / queue icon) and any other texture of the button.
            for _, key in ipairs({"FriendsButton", "QueueButton", "Icon", "icon"}) do
                local part = button[key]
                if type(part) == "table" then
                    if part.IsObjectType and part:IsObjectType("Texture") then fade(part)
                    elseif part.GetNormalTexture then
                        for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
                            fade(part[getter](part))
                        end
                    end
                end
            end
        end
        for _, key in ipairs({"FriendCount", "Count", "Text"}) do
            if type(button[key]) == "table" then plainFont(button[key]) end
        end
        -- The friend count: a small number on the lower right of the glyph, readable on the dark plate.
        local count = button.FriendCount
        if glyphKind and type(count) == "table" and count.SetPoint and count.ClearAllPoints then
            count:ClearAllPoints()
            count:SetPoint("CENTER", button, "CENTER", 8, -6)
            plainFont(count, 13, "OUTLINE")
            if count.SetTextColor then count:SetTextColor(pal.ink[1], pal.ink[2], pal.ink[3], 1) end
            if count.SetShadowOffset then count:SetShadowColor(0, 0, 0, 1); count:SetShadowOffset(1, -1) end
            if count.SetDrawLayer then count:SetDrawLayer("OVERLAY", 7) end
        end
    end)
end
local chatButtonNames = {"ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "FriendsMicroButton", "ChatFrame1ButtonFrameUpButton",
    "ChatFrame1ButtonFrameDownButton", "ChatFrame1ButtonFrameBottomButton"}
local chatPlate, chatLine, chatUnderline, chatBlizzard, tabPlate = weak(), weak(), weak(), weak(), weak()
local MAX_CHAT = NUM_CHAT_WINDOWS or 10

-- Blizzard's green surface behind the text stays invisible: whatever the game sets (colour, opacity of
-- the chat window), the picture is held at alpha 0 again right after. The setting itself is not touched.
local function hideChatSurface(region)
    if not region or type(region) == "function" or not region.SetAlpha or chatBlizzard[region] then return end
    chatBlizzard[region] = true
    local busy
    region:SetAlpha(0)
    if hooksecurefunc then
        pcall(hooksecurefunc, region, "SetAlpha", function(self, alpha)
            if busy or alpha == 0 then return end
            busy = true
            self:SetAlpha(0)
            busy = false
        end)
    end
end

-- All old Blizzard textures of a chat element (window, tab, input line, button column) stay invisible:
-- every Texture region except the whisper glow (it flashes on a new whisper, the game drives its alpha)
-- (and the conversation icon) and the ones given in `keep` is faded and held at alpha 0 against later SetAlpha calls of the game.
local function hideOldTextures(frame, keep)
    if not frame or type(frame) == "function" or not frame.GetRegions then return end
    for _, region in ipairs({frame:GetRegions()}) do
        if type(region) == "table" and region.IsObjectType and region:IsObjectType("Texture") and not (keep and keep[region]) then
            local name = region.GetName and region:GetName()
            local keepName = type(name) == "string" and (name:find("Glow", 1, true) or name:find("Icon", 1, true))
            if not keepName then
                fade(region)
                hideChatSurface(region)
            end
        end
    end
end

-- Own surface: dark, flat, with two cut corners and a thin rim (no Blizzard box, nothing opaque).
local CHAT_SIDE, CHAT_BELOW = 6, 4 -- the window plate reaches 6 px left and right and 4 px up and down
local tabHooked
local CHAT_CUT = 10 -- size of its cut corner; the first tab starts where the slant ends
local function paintChatPlate(frame)
    plateOnce(chatPlate, frame, "chat window plate", function()
        return Shape.Plate(frame, {cut = CHAT_CUT, corners = "tl,br", fill = {.028, .032, .040, .66},
            border = dim(pal.rim, .55), outset = {CHAT_SIDE, CHAT_BELOW, CHAT_SIDE, CHAT_BELOW}})
    end)
end

-- The first tab starts where the slanted corner of the window plate ends. Blizzard's first tab does not sit exactly at
-- the chat frame's left edge, so the offset is measured: our own plate holder is anchored to the tab at
-- (distance of the frame's left edge to the tab's) + (corner cut - overhang), in the tab's own units. Only our holder moves.
local function alignFirstTab(tab, frame)
    local plate = tabPlate[tab]
    local holder = plate and plate.holder
    if not (holder and holder.SetPoint and holder.ClearAllPoints) then return end
    local dx = CHAT_CUT - CHAT_SIDE
    local frameLeft, tabLeft = frame.GetLeft and frame:GetLeft(), tab.GetLeft and tab:GetLeft()
    local frameScale, tabScale = frame.GetEffectiveScale and frame:GetEffectiveScale(), tab.GetEffectiveScale and tab:GetEffectiveScale()
    if type(frameLeft) == "number" and type(tabLeft) == "number" and type(frameScale) == "number" and type(tabScale) == "number"
        and tabScale > 0 and UI.Public(frameLeft) and UI.Public(tabLeft) then
        dx = dx + (frameLeft * frameScale - tabLeft * tabScale) / tabScale
    end
    if plate.nrfDx and math.abs(plate.nrfDx - dx) < .01 then return end
    plate.nrfDx = dx
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", tab, "TOPLEFT", dx, -3)
    holder:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
end
local function alignTabs()
    local tab, frame = _G.ChatFrame1Tab, _G.ChatFrame1
    if tab and frame then UI.Foreign(tab, function(t) UI.Foreign(frame, function(f) try("first tab alignment", alignFirstTab, t, f) end) end) end
end

-- Active tab: a thin accent line under its text. The tab's own alpha (the game dims inactive tabs and
-- flashes whisper tabs) and text colours stay as they are.
local function updateChatTabs()
    alignTabs()
    for index = 1, MAX_CHAT do
        local line = chatUnderline[_G["ChatFrame" .. index .. "Tab"]]
        local frame = _G["ChatFrame" .. index]
        if line and frame then
            local selected = _G.SELECTED_CHAT_FRAME
            if selected == nil then selected = frame:IsShown() and frame or nil end
            line:SetShown(selected == frame)
            local plate = tabPlate[_G["ChatFrame" .. index .. "Tab"]]
            if plate then
                if selected == frame then
                    plate:SetFill({.075, .082, .098, .92}):SetBorder(dim(pal.accent, .85))
                else
                    plate:SetFill({.028, .032, .040, .62}):SetBorder(dim(pal.rim, .5))
                end
            end
        end
    end
end

local function styleChatTab(name, index)
    UI.Foreign(_G[name .. "Tab"], function(tab)
        try(name .. " tab text", plainFont, tab.Text or _G[name .. "TabText"])
        -- No Blizzard artwork on the tabs, only the text (the whisper glow is left alone).
        try(name .. " tab textures", function()
            for _, part in ipairs({"Left", "Middle", "Right", "SelectedLeft", "SelectedMiddle", "SelectedRight",
                "HighlightLeft", "HighlightMiddle", "HighlightRight", "ActiveLeft", "ActiveMiddle", "ActiveRight"}) do
                local texture = _G[name .. "Tab" .. part]
                fade(texture)
                hideChatSurface(texture)
            end
            hideOldTextures(tab, {[chatUnderline[tab] or tab] = true})
        end)
        -- Tab shape: top corners cut, flat bottom; colours follow the selection (updateChatTabs).
        plateOnce(tabPlate, tab, name .. " tab plate", function()
            -- The first tab starts where the slanted corner of the window plate ends (the plate reaches CHAT_SIDE
            -- beyond the chat frame, its cut is CHAT_CUT wide), so tab and window run into each other without a step.
            return Shape.Plate(tab, {cut = 6, corners = "tl,tr", fill = {.028, .032, .040, .62},
                border = dim(pal.rim, .5), outset = {index == 1 and (CHAT_SIDE - CHAT_CUT) or 0, -3, 0, 0}})
        end)
        if index == 1 then
            try(name .. " tab alignment", alignFirstTab, tab, _G[name])
            if hooksecurefunc and not tabHooked then
                tabHooked = true
                -- Whenever the game moves the tab or the window, the offset is measured again (a timer lets the layout settle).
                local function again()
                    if C_Timer and C_Timer.After then C_Timer.After(0, alignTabs) else alignTabs() end
                end
                pcall(hooksecurefunc, tab, "SetPoint", again)
                if _G[name] then pcall(hooksecurefunc, _G[name], "SetPoint", again) end
            end
        end
        if chatUnderline[tab] == nil then
            chatUnderline[tab] = false
            try(name .. " tab line", function()
                local line = tab:CreateTexture(nil, "OVERLAY")
                line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 8, 3)
                line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -8, 3)
                line:SetHeight(2)
                line:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], .95)
                line:Hide()
                chatUnderline[tab] = line
                if tab.HookScript then pcall(tab.HookScript, tab, "OnClick", updateChatTabs) end
            end)
        end
    end)
end

local chatHooked
local function hookChat()
    if chatHooked or not hooksecurefunc then return end
    chatHooked = true
    for _, fn in ipairs({"FCF_SelectDockFrame", "FCFDock_SelectWindow", "FCF_Tab_OnClick", "FCF_DockFrame",
        "FCF_UnDockFrame", "FCF_OpenNewWindow"}) do
        if type(_G[fn]) == "function" then pcall(hooksecurefunc, _G, fn, updateChatTabs) end
    end
    for _, fn in ipairs({"FCF_SetWindowColor", "FCF_SetWindowAlpha"}) do
        if type(_G[fn]) == "function" then
            pcall(hooksecurefunc, _G, fn, function()
                for index = 1, MAX_CHAT do hideChatSurface(_G["ChatFrame" .. index .. "Background"]) end
            end)
        end
    end
end

-- The contacts button sits at the bottom of the chat window's button column (under the scroll buttons, beside
-- the input line) instead of floating above the window. Only an anchor, never in combat; the game's own
-- placement (it re-anchors when windows dock or move) is put back right after, the click is untouched.
local contactsHooked, contactsBusy
local function placeContacts()
    local button = _G.QuickJoinToastButton or _G.FriendsMicroButton
    local strip = _G.ChatFrame1ButtonFrame
    if not button or not strip or InCombatLockdown() then return end
    UI.Foreign(button, function()
        contactsBusy = true
        local ok, err = pcall(function()
            button:ClearAllPoints()
            button:SetPoint("TOP", strip, "BOTTOM", 0, -2)
        end)
        contactsBusy = false
        if not ok then error(err, 0) end
    end)
end
local function hookContacts()
    if contactsHooked or not hooksecurefunc then return end
    local button = _G.QuickJoinToastButton or _G.FriendsMicroButton
    if not button then return end
    contactsHooked = true
    pcall(hooksecurefunc, button, "SetPoint", function() if not contactsBusy then placeContacts() end end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function() try("contacts anchor", placeContacts) end)
end

local function styleChat()
    try("chat hooks", hookChat)
    try("contacts hook", hookContacts)
    for _, name in ipairs(chatButtonNames) do try(name, styleChatButton, name) end
    local file = K.FontFile()
    for index = 1, MAX_CHAT do
        local name = "ChatFrame" .. index
        UI.Foreign(_G[name], function(frame)
            try(name .. " surface", function()
                hideChatSurface(_G[name .. "Background"])
                hideOldTextures(frame)
            end)
            try(name .. " plate", paintChatPlate, frame)
            if file then
                try(name .. " font", function()
                    plainFont(frame)
                    if frame.SetShadowOffset then
                        -- Shadow on the text lines instead of a box behind them, a little air between lines.
                        frame:SetShadowColor(0, 0, 0, .95)
                        frame:SetShadowOffset(1, -1)
                    end
                    if frame.SetSpacing then frame:SetSpacing(3) end
                end)
            end
            -- Button column of the window: no Blizzard picture behind the buttons.
            try(name .. " button column", function()
                UI.Foreign(_G[name .. "ButtonFrame"], function(strip)
                    hideOldTextures(strip)
                    fade(strip.Background)
                    hideChatSurface(strip.Background)
                end)
            end)
            try(name .. " tab", styleChatTab, name, index)
            try(name .. " input line", function()
                UI.Foreign(_G[name .. "EditBox"], function(box)
                    for _, part in ipairs({"Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight"}) do
                        local texture = _G[name .. "EditBox" .. part]
                        fade(texture)
                        hideChatSurface(texture)
                    end
                    hideOldTextures(box)
                    plainFont(box)
                    plainFont(_G[name .. "EditBoxHeader"])
                    -- Input line: cut corners and an accent rim, flat dark surface.
                    -- Same left and right edge as the window plate (6 px beyond the chat frame), 4 px below it.
                    plateOnce(chatLine, box, name .. " input plate", function()
                        local tall = box.GetHeight and box:GetHeight()
                        if not (UI.Public(tall) and type(tall) == "number" and tall >= 16 and tall <= 60) then tall = 24 end
                        return Shape.Plate(box, {cut = 6, corners = "tl,br", fill = pal.plate, border = dim(pal.accent, .55),
                            follow = {frame = frame, outset = CHAT_SIDE, drop = CHAT_BELOW * 2, height = tall}})
                    end)
                end)
            end)
        end)
    end
    -- The combat log's quick filter bar above its window: the same shape as the window, no Blizzard texture.
    try("combat log bar", function()
        UI.Foreign(_G.CombatLogQuickButtonFrame_Custom, function(bar)
            hideOldTextures(bar)
            plateOnce(chatPlate, bar, "combat log plate", function()
                return Shape.Plate(bar, {cut = 8, corners = "tl", fill = {.028, .032, .040, .66},
                    border = dim(pal.rim, .55), outset = {6, 0, 6, 0}})
            end)
        end)
    end)
    try("contacts anchor", placeContacts)
    try("chat tabs", updateChatTabs)
end

---------------------------------------------------------------------------------------------------
-- Quest tracker: no header banners, Fira text, accent coloured headers.
---------------------------------------------------------------------------------------------------
local headerLine = weak()
-- Fold marks (the red button next to "All objectives", the minus of every section): the game's pictures stay
-- invisible, a smooth drawn minus / plus in the accent colour takes their place (brighter under the mouse).
-- The container's button also sits on a small cut-corner plate. Clicks and states stay the game's.
local toggleStyled = weak()
local function styleToggle(head, isContainer)
    UI.Foreign(head and head.MinimizeButton, function(button)
        if toggleStyled[button] then return end
        toggleStyled[button] = true
        local atlas
        local normal = button.GetNormalTexture and button:GetNormalTexture()
        if type(normal) == "table" and normal.GetAtlas then atlas = normal:GetAtlas() end
        for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture"}) do
            if button[getter] then holdHidden(button[getter](button)) end
        end
        if isContainer then
            Shape.Plate(button, {cut = 4, corners = "tl,br", fill = pal.plate, border = dim(pal.accent, .55)})
        end
        local collapsed = type(atlas) == "string" and atlas:find("expand", 1, true) ~= nil
        local glyph = Shape.Glyph(button, collapsed and "plus" or "minus", pal.accent, nil, isContainer and 16 or 13)
        if not glyph then return end
        local base, over = .85, 1
        glyph:SetColor(pal.accent, base)
        if button.HookScript then
            button:HookScript("OnEnter", function() glyph:SetColor(pal.ink, over) end)
            button:HookScript("OnLeave", function() glyph:SetColor(pal.accent, base) end)
            button:HookScript("OnMouseDown", function() glyph:SetColor(pal.accent, .6) end)
            button:HookScript("OnMouseUp", function() glyph:SetColor(pal.accent, base) end)
        end
        if hooksecurefunc and type(head.SetCollapsed) == "function" and glyph.texture then
            pcall(hooksecurefunc, head, "SetCollapsed", function(_, folded)
                glyph.texture:SetTexture(Shape.GlyphFile(folded and "plus" or "minus"))
            end)
        end
    end)
end
local function styleTracker()
    local file = K.FontFile()
    if file then
        for _, name in ipairs({"ObjectiveTrackerLineFont", "ObjectiveTrackerHeaderFont", "ObjectiveFont"}) do
            local object = _G[name]
            if object and object.GetFont and object.SetFont then
                local _, size, flags = object:GetFont()
                if UI.Public(size) and type(size) == "number" then object:SetFont(file, size, flags or "") end
            end
        end
    end
    local function header(module, isContainer)
        UI.Foreign(module and module.Header, function(head)
            try("tracker toggle", styleToggle, head, isContainer)
            fade(head.Background)
            if head.Text and head.Text.SetTextColor then
                head.Text:SetTextColor(pal.accent[1], pal.accent[2], pal.accent[3])
            end
            -- A thin line under the title instead of the banner.
            if not headerLine[head] then
                headerLine[head] = true
                local line = head:CreateTexture(nil, "OVERLAY")
                line:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 1)
                line:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 1)
                line:SetHeight(1)
                line:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], .45)
            end
        end)
    end
    -- The scenario/dungeon block carries its own boxed banner: flat, text only.
    UI.Foreign(ScenarioObjectiveTracker, function(scenario)
        UI.Foreign(scenario.StageBlock, function(block)
            for _, key in ipairs({"NormalBG", "FinalBG", "GlowTexture"}) do fade(block[key]) end
        end)
    end)
    UI.Foreign(ObjectiveTrackerFrame, function(tracker)
        header(tracker, true)
        for _, module in pairs(tracker.modules or {}) do
            if type(module) == "table" then header(module) end
        end
    end)
end

---------------------------------------------------------------------------------------------------
-- NoRushFlow's own strip and minimap frame.
---------------------------------------------------------------------------------------------------
function K.StyleLayout()
    if UI.footer then
        UI.footer:SetBackdropColor(0, 0, 0, 0)
        UI.footer:SetBackdropBorderColor(0, 0, 0, 0)
    end
    if UI.clock then K.Font(UI.clock, K.Size("name"), "OUTLINE", pal.ink) end
    -- The clock moves from the bottom strip (where the action bars are now) onto the minimap.
    if UI.clockButton then
        pcall(function()
            if not Minimap or Minimap:IsForbidden() then return end
            UI.clockButton:SetFrameStrata("HIGH")
            UI.clockButton:SetSize(64, 22)
            UI.clockButton:ClearAllPoints()
            UI.clockButton:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 2)
        end)
    end
    if UI.info then K.Font(UI.info, K.Size("key"), "", pal.muted) end
    if UI.mapBorder and UI.mapBorder.borders then
        for _, edge in ipairs(UI.mapBorder.borders) do edge:SetColorTexture(unpack(pal.rim)) end
    end
end

---------------------------------------------------------------------------------------------------
-- Blizzard frames that the preset replaces: only kept invisible (alpha locked to 0 by a post-hook that
-- re-applies it whenever the game fades them in), never hidden, reparented or changed otherwise.
-- The player/target/focus cast bars are replaced by the NoRushFlow cast bars, the expansion landing page
-- button (the blue orb) by the Omnium button in the minimap button bar.
---------------------------------------------------------------------------------------------------
local locked = weak()
local function lockHidden(name, mouse)
    UI.Foreign(_G[name], function(frame)
        if not locked[frame] then
            locked[frame] = true
            if hooksecurefunc and frame.SetAlpha then
                local busy
                hooksecurefunc(frame, "SetAlpha", function(self, alpha)
                    if busy or alpha == 0 then return end
                    busy = true
                    pcall(self.SetAlpha, self, 0)
                    busy = false
                end)
            end
        end
        frame:SetAlpha(0)
        if mouse and frame.EnableMouse then frame:EnableMouse(false) end
        -- Parts that ignore their parent's alpha (flash, spark, border) would stay visible: make them follow it.
        local function follow(part)
            if part.SetIgnoreParentAlpha then pcall(part.SetIgnoreParentAlpha, part, false) end
        end
        if frame.GetRegions then for _, region in ipairs({frame:GetRegions()}) do follow(region) end end
        if frame.GetChildren then
            for _, child in ipairs({frame:GetChildren()}) do
                follow(child)
                if child.GetRegions then for _, region in ipairs({child:GetRegions()}) do follow(region) end end
            end
        end
    end)
end
local function replaceNative()
    for _, name in ipairs({"PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "TargetFrameSpellBar",
        "FocusFrameSpellBar"}) do
        lockHidden(name, false)
    end
    -- Only while the button bar (and with it the Omnium button) exists.
    local strip = UI.MinimapBar
    if strip and strip.IsEnabled and strip.IsEnabled() then lockHidden("ExpansionLandingPageMinimapButton", true) end
end

---------------------------------------------------------------------------------------------------
-- Damage and healing meters: bottom-aligned with the minimap, slightly indented to its left. Healing
-- (window 2) is the right one, next to the minimap; damage (window 1) stands left of it. The chain only
-- runs one way (damage -> healing -> minimap), so no anchor can depend on the frame it hangs from.
-- Plain frames, set at load (never in combat).
---------------------------------------------------------------------------------------------------
function K.PlaceMeters()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    if not damage or not healing or not Minimap or InCombatLockdown() then return end
    healing:ClearAllPoints()
    healing:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMLEFT", -14, 0)
    damage:ClearAllPoints()
    damage:SetPoint("BOTTOMRIGHT", healing, "BOTTOMLEFT", -8, 0)
end
-- The Meters module calls this when it creates its windows.
NRF.PlaceMeters = K.PlaceMeters

-- The bag window's BOTTOMRIGHT: with a meter window open it hangs 8 px above the right meter window (the
-- one next to the minimap, right edges flush; that also clears the left one, the bag grows leftwards).
-- With no meter window open it stands directly left of the minimap, bottom edges flush, 14 px apart.
-- Returns the frame, its point and the offsets, or nil without a minimap.
function K.BagAnchor()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    local open = (damage and damage:IsShown()) or (healing and healing:IsShown())
    if open and healing then return healing, "TOPRIGHT", 0, 8 end
    if open and damage then return damage, "TOPRIGHT", 0, 8 end
    if not Minimap then return nil end
    return Minimap, "BOTTOMLEFT", -14, 0
end
NRF.KompaktBagAnchor = K.BagAnchor

---------------------------------------------------------------------------------------------------
-- Dungeon Transmog badge: sits under the minimap (below the lowest XP bar), where the minimap button bar
-- used to hang, right-aligned with the map.
---------------------------------------------------------------------------------------------------
local badgeSkinned = weak()
-- The badge as a plate in the shape language: cut corners, thin rim, flat dark surface, Fira text centred; the
-- grey box of the shared module (its border strips and button pictures) is hidden.
local function skinTransmogBadge(badge)
    if badgeSkinned[badge] ~= nil then return end
    badgeSkinned[badge] = false
    try("transmog badge", function()
        for _, region in ipairs({badge:GetRegions()}) do
            if type(region) == "table" and region.IsObjectType and region:IsObjectType("Texture") then fade(region) end
        end
        local fonts = {}
        for state, color in pairs({normal = pal.ink, highlight = pal.accent, disabled = {pal.ink[1], pal.ink[2], pal.ink[3], .5}}) do
            local font = CreateFont("NoRushFlowTransmog" .. state)
            Style.Font(font, "button", "", color)
            font:SetShadowColor(0, 0, 0, .9)
            font:SetShadowOffset(1, -1)
            fonts[state] = font
        end
        Shape.Button(badge, {cut = 6, corners = "tl,br", fonts = fonts, colors = {fill = pal.plate,
            hover = {.075, .082, .098, .96}, down = {.016, .018, .024, .96}, border = dim(pal.rim, .8), hoverBorder = pal.accent}})
        local text = badge.GetFontString and badge:GetFontString()
        if text and text.SetJustifyH then text:SetJustifyH("CENTER") end
        badgeSkinned[badge] = true
    end)
end

function K.PlaceTransmog()
    local transmog = NRF.Transmog
    local badge = transmog and transmog.badge
    if not badge or not Minimap or InCombatLockdown() then return end
    UI.Foreign(Minimap, function(map)
        local anchor = map
        local manager = StatusTrackingBarManager
        if manager and manager.barContainers then
            for _, container in ipairs(manager.barContainers) do
                local shown = container:IsShown()
                if UI.Public(shown) and shown then anchor = container end
            end
        end
        skinTransmogBadge(badge)
        -- As wide as the minimap / the bars above it: left and right edges in line, the same gap as the strips.
        local mine, parent = anchor:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if UI.Public(mine) and UI.Public(parent) and type(mine) == "number" and type(parent) == "number" and mine > 0 and parent > 0 then
            badge:SetScale(mine / parent)
        end
        local gap = anchor == map and -5 or -4
        badge:SetHeight(26)
        badge:ClearAllPoints()
        badge:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, gap)
        badge:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, gap)
    end)
end
-- The shared Transmog module calls this when it creates the badge (addon table, not a component).
NRF.PlaceTransmogBadge = K.PlaceTransmog

---------------------------------------------------------------------------------------------------
-- Bar 4 and the micro menu only show while the mouse is over them (or while something is dragged,
-- or Edit Mode is open). Only the alpha of the frames changes; they stay clickable and keep their layout.
---------------------------------------------------------------------------------------------------
local hoverTargets = {"MultiBarRight", "MicroMenuContainer"}
local hoverAlpha = weak()
local hoverFrame = CreateFrame("Frame")
local hoverClock = 0
hoverFrame:SetScript("OnUpdate", function(_, elapsed)
    hoverClock = hoverClock + elapsed
    if hoverClock < .05 then return end
    hoverClock = 0
    local holding = GetCursorInfo and GetCursorInfo() ~= nil
    local editing = EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown()
    for _, name in ipairs(hoverTargets) do
        UI.Foreign(_G[name], function(frame)
            local over = frame:IsMouseOver(8, -8, -8, 8)
            local show = (UI.Public(over) and over) or holding or editing
            local current = hoverAlpha[frame] or frame:GetAlpha()
            if not UI.Public(current) or type(current) ~= "number" then current = 1 end
            local target = show and 1 or 0
            if current ~= target then
                current = show and math.min(1, current + .25) or math.max(0, current - .12)
                frame:SetAlpha(current)
            end
            hoverAlpha[frame] = current
        end)
    end
end)

---------------------------------------------------------------------------------------------------
-- Tooltip health bar: Blizzard hangs the unit health bar below the tooltip as a thick green strip. In the
-- preset it is a thin line inside the lower edge of the frame, and it is only visible while a unit
-- tooltip is shown (item, bag and spell tooltips and a hidden tooltip never leave it behind). Only the
-- drawing of the bar changes (anchor, height, alpha); health values and colours stay Blizzard's.
---------------------------------------------------------------------------------------------------
K.TOOLTIP_BAR_HEIGHT = 3
local tooltipHooked = weak()
local function tooltipBar(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    return tooltip.StatusBar or (type(name) == "string" and _G[name .. "StatusBar"]) or nil
end
local function showsUnit(tooltip)
    local shown = tooltip:IsShown()
    if not UI.Public(shown) or not shown then return false end
    local _, unit = tooltip:GetUnit()
    return UI.Public(unit) and type(unit) == "string" and unit ~= ""
end
local function styleTooltipBar(tooltip)
    UI.Foreign(tooltip, function(native)
        local bar = tooltipBar(native)
        if not bar or type(bar) == "function" then return end
        UI.Foreign(bar, function(strip)
            local visible = showsUnit(native)
            strip:SetAlpha(visible and 1 or 0)
            if not visible then return end
            strip:ClearAllPoints()
            strip:SetPoint("BOTTOMLEFT", native, "BOTTOMLEFT", 5, 4)
            strip:SetPoint("BOTTOMRIGHT", native, "BOTTOMRIGHT", -5, 4)
            strip:SetHeight(K.TOOLTIP_BAR_HEIGHT)
            strip:SetFrameLevel(native:GetFrameLevel() + 2)
            for _, key in ipairs({"Background", "BG", "bg", "TextString", "LeftText", "RightText", "Border"}) do fade(strip[key]) end
        end)
    end)
end
local function hookTooltipBars()
    for _, name in ipairs({"GameTooltip", "ItemRefTooltip", UI.TooltipName or "NoRushFlowUIDesignTooltip"}) do
        UI.Foreign(_G[name], function(tooltip)
            if tooltipHooked[tooltip] then return end
            tooltipHooked[tooltip] = true
            for _, script in ipairs({"OnShow", "OnHide", "OnTooltipCleared"}) do
                pcall(tooltip.HookScript, tooltip, script, styleTooltipBar)
            end
        end)
    end
    local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if not K.tooltipDataHooked and unitType and TooltipDataProcessor
        and type(TooltipDataProcessor.AddTooltipPostCall) == "function" then
        K.tooltipDataHooked = true
        TooltipDataProcessor.AddTooltipPostCall(unitType, styleTooltipBar)
    end
end

local function run(fn)
    local ok = pcall(fn)
    return ok
end

function K.ApplySkin()
    try("action buttons", styleActionButtons)
    try("auras", styleAuras)
    try("chat", styleChat)
    try("tracker", styleTracker)
    try("native frames", replaceNative)
    try("tooltip bars", hookTooltipBars)
end

-- Diagnosis for `/nrf ui kompakt debug buttons`: per bar how many buttons exist and carry our skin, then the
-- extra / zone buttons with every picture of the game that is still visible, and the errors the skin kept.
-- Reads only; `say` gets one line at a time.
local function visibleParts(slot)
    local list = {}
    if type(slot) ~= "table" or not slot.GetRegions then return list end
    for _, region in ipairs({slot:GetRegions()}) do
        if type(region) == "table" and region.GetObjectType and region:GetObjectType() == "Texture" then
            local alpha = region.GetAlpha and region:GetAlpha() or 1
            local shown = not region.IsShown or region:IsShown()
            if shown and type(alpha) == "number" and alpha > 0.01 then
                local file = region.GetAtlas and region:GetAtlas() or (region.GetTexture and region:GetTexture())
                list[#list + 1] = (region.GetParentKey and region:GetParentKey() or "?") .. "=" .. tostring(type(file) == "string" and file or "(farbe)")
            end
        end
    end
    return list
end
function K.DebugButtons(say)
    say = say or print
    for _, entry in ipairs(buttons) do
        local found, styled = 0, 0
        for index = 1, entry[2] do
            local slot = _G[entry[1] .. index]
            if type(slot) == "table" then
                found = found + 1
                if slotStyled[slot] then styled = styled + 1 end
            end
        end
        if found > 0 then say(entry[1] .. ": " .. found .. " gefunden, " .. styled .. " mit Skin") end
    end
    local function describe(label, slot)
        if type(slot) ~= "table" then say(label .. ": nicht vorhanden") return end
        local parts = visibleParts(slot)
        say(label .. ": Skin " .. (slotStyled[slot] and "ja" or "NEIN") .. ", sichtbar: " .. (#parts > 0 and table.concat(parts, ", ") or "nichts"))
    end
    describe("ExtraActionButton1", _G.ExtraActionButton1)
    describe("ActionButton1", _G.ActionButton1)
    local zone = _G.ZoneAbilityFrame
    if type(zone) == "table" and type(zone.SpellButtonContainer) == "table" and zone.SpellButtonContainer.EnumerateActive then
        local count = 0
        for spell in zone.SpellButtonContainer:EnumerateActive() do
            count = count + 1
            describe("Zonenfähigkeit " .. count, spell)
        end
        local style = zone.Style
        say("ZoneAbilityFrame.Style: Alpha " .. tostring(type(style) == "table" and style.GetAlpha and style:GetAlpha()))
    end
    say(#K.skinErrors == 0 and "Skin-Fehler: keine" or ("Skin-Fehler: " .. #K.skinErrors))
    for _, line in ipairs(K.skinErrors) do say("  " .. line) end
end

-- Bars change with stances, vehicles and specialisations; auras change all the time (one pass per
-- quarter second at most). Both only repaint.
local pending = {}
local function later(key, fn, delay)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(delay, function()
        pending[key] = nil
        if UI.started then run(fn) end
    end)
end
local events = CreateFrame("Frame")
for _, event in ipairs({"UPDATE_SHAPESHIFT_FORMS", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_EXTRA_ACTIONBAR", "PLAYER_SPECIALIZATION_CHANGED", "QUEST_LOG_UPDATE"}) do
    pcall(events.RegisterEvent, events, event)
end
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
events:SetScript("OnEvent", function(_, event)
    if event == "UNIT_AURA" then later("auras", styleAuras, .25)
    elseif event == "QUEST_LOG_UPDATE" then later("tracker", styleTracker, .5)
    else later("bars", styleActionButtons, .3) end
end)
-- Slots could not be fitted during combat: do it right after.
pcall(events.RegisterEvent, events, "PLAYER_REGEN_ENABLED")
end)
