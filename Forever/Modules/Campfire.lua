local addonName, Project = ...
-- Lagerfeuer: near a campfire Forever grants "Lagerfeuer in der Nähe". While it is active, the player stands and
-- does not have "Lagervorteile" yet, a round campfire button glows at the top centre; a click sits down.
-- Moving again brings the button back. Shift-drag moves it, /nrf lagerfeuer switches it.
local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end

Project.Register("Forever", "NRF", function(...)
local _, NRF = ...
local Campfire = {}
NRF.Campfire = Campfire

-- Lagerfeuer in der Nähe (campfire nearby), Lagervorteile (camp benefits, kept after leaving the fire).
local NEARBY, BENEFITS = 1283391, 1229741
local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Shared\\Media\\"
local FALLBACK_ICON = "Interface\\Icons\\Spell_Fire_Fire"
-- Forever look like the beacon: warm gold light, bronze rim, dark brown plate.
local GOLD, EMBER, RIM, NIGHT = {1, .82, .44}, {.93, .58, .34}, {.80, .60, .32}, {.048, .035, .024}

local db, button
local seated = false

local function public(value) return not (issecretvalue and issecretvalue(value)) end

local function settings()
    if db then return db end
    NRF.db.campfire = type(NRF.db.campfire) == "table" and NRF.db.campfire or {}
    db = NRF.db.campfire
    if db.enabled == nil then db.enabled = true end
    return db
end

local function playerAura(id)
    local auras = C_UnitAuras
    if auras and auras.GetPlayerAuraBySpellID then
        local aura = auras.GetPlayerAuraBySpellID(id)
        return type(aura) == "table" and aura or nil
    end
    if auras and auras.GetAuraDataByIndex then
        for index = 1, 40 do
            local aura = auras.GetAuraDataByIndex("player", index, "HELPFUL")
            if type(aura) ~= "table" then return end
            if public(aura.spellId) and aura.spellId == id then return aura end
        end
    end
end

-- Returns the icon while a campfire is nearby and its benefits are still missing.
function Campfire.Aura()
    if playerAura(BENEFITS) then return end
    local aura = playerAura(NEARBY)
    return aura and (aura.icon or FALLBACK_ICON) or nil
end

local function blocked()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        or (IsMounted and IsMounted()) or (UnitOnTaxi and UnitOnTaxi("player"))
        or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
end

local function savePosition(frame)
    local x, y = frame:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if not (x and cx) then return end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    settings().x, settings().y = math.floor(x * scale - cx + .5), math.floor(y * scale - cy + .5)
end

local function place(frame)
    frame:ClearAllPoints()
    local s = settings()
    if type(s.x) == "number" and type(s.y) == "number" then
        frame:SetPoint("CENTER", UIParent, "CENTER", s.x, s.y)
    else
        -- Top centre, clear of the action bars.
        frame:SetPoint("TOP", UIParent, "TOP", 0, -200)
    end
end

local function texture(parent, layer, file, size, color, alpha, blend)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(MEDIA .. file)
    t:SetSize(size, size)
    t:SetPoint("CENTER", parent, "CENTER", 0, 0)
    t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    if blend then t:SetBlendMode(blend) end
    return t
end

local function create()
    if button then return button end
    local b = CreateFrame("Button", "NoRushFlowCampfireButton", UIParent)
    button = b
    b:SetSize(64, 64)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:Hide()
    place(b)

    -- Warm glow and a slowly breathing halo behind the plate.
    b.glow = texture(b, "BACKGROUND", "BeaconGlow", 150, EMBER, .55, "ADD")
    b.halo = texture(b, "BACKGROUND", "BeaconRing", 92, GOLD, .35, "ADD")
    local plate = b:CreateTexture(nil, "BORDER")
    plate:SetSize(58, 58)
    plate:SetPoint("CENTER")
    plate:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    plate:SetVertexColor(NIGHT[1], NIGHT[2], NIGHT[3], .92)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(50, 50)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexture(FALLBACK_ICON)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    -- Round icon: a mask texture stays applied when the icon changes (SetMask does not).
    if b.CreateMaskTexture and b.icon.AddMaskTexture then
        local mask = b:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.icon)
        b.icon:AddMaskTexture(mask)
    elseif b.icon.SetMask then
        b.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
    b.rim = texture(b, "OVERLAY", "BeaconRing", 66, RIM, 1)
    texture(b, "HIGHLIGHT", "BeaconRing", 66, GOLD, .9, "ADD")

    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -6)
    b.label:SetText(tr("Hinsetzen", "Sit down"))
    b.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    b.label:SetShadowOffset(1, -1)
    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.sub:SetPoint("TOP", b.label, "BOTTOM", 0, -2)
    b.sub:SetText(tr("Lagerfeuer", "Campfire"))
    b.sub:SetTextColor(.78, .72, .60)

    -- Breathing light; the fade-in plays on every appearance.
    local breathe = b:CreateAnimationGroup()
    breathe:SetLooping("BOUNCE")
    local pulse = breathe:CreateAnimation("Alpha")
    pulse:SetTarget(b.glow)
    pulse:SetFromAlpha(.35)
    pulse:SetToAlpha(.75)
    pulse:SetDuration(1.6)
    pulse:SetSmoothing("IN_OUT")
    local halo = breathe:CreateAnimation("Scale")
    halo:SetTarget(b.halo)
    if halo.SetScaleFrom then halo:SetScaleFrom(.92, .92); halo:SetScaleTo(1.08, 1.08)
    else halo:SetScale(1.16, 1.16) end
    halo:SetDuration(1.6)
    halo:SetSmoothing("IN_OUT")
    b.breathe = breathe
    local appear = b:CreateAnimationGroup()
    local fade = appear:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(.35)
    b.appear = appear
    b:SetScript("OnShow", function(self) self.appear:Play(); self.breathe:Play() end)
    b:SetScript("OnHide", function(self) self.breathe:Stop() end)

    b:SetScript("OnClick", function()
        if blocked() then return end
        DoEmote("SIT")
        seated = true
        Campfire.Update()
    end)
    b:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
    b:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePosition(self) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tr("Am Lagerfeuer hinsetzen", "Sit down at the campfire"), GOLD[1], GOLD[2], GOLD[3])
        GameTooltip:AddLine(tr("Klicken: hinsetzen · Shift-Ziehen: verschieben", "Click: sit down · Shift-drag: move"),
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- Shows the button near a campfire while the player can sit down and still lacks the benefits.
function Campfire.Update()
    local icon = settings().enabled and Campfire.Aura()
    if not icon then seated = false end
    local show = icon and not seated and not blocked()
    if show then
        local b = create()
        b.icon:SetTexture(icon)
        b:Show()
    elseif button then
        button:Hide()
    end
    return show and true or false
end

function Campfire.Command(input)
    local option = type(input) == "string" and input:lower():match("^%s*(%S*)") or ""
    local s = settings()
    if option == "on" or option == "an" then
        s.enabled = true
    elseif option == "off" or option == "aus" then
        s.enabled = false
    elseif option == "reset" then
        s.x, s.y = nil, nil
        if button then place(button) end
    else
        NRF.Message(tr("Lagerfeuer: ", "Campfire: ") .. (s.enabled and tr("an", "on") or tr("aus", "off"))
            .. " · /nrf lagerfeuer on|off|reset")
        return
    end
    NRF.Message(tr("Lagerfeuer: ", "Campfire: ") .. (s.enabled and tr("an", "on") or tr("aus", "off")))
    Campfire.Update()
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_STARTED_MOVING", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_DEAD", "PLAYER_UNGHOST"}) do
    pcall(events.RegisterEvent, events, event)
end
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
events:SetScript("OnEvent", function(_, event)
    -- Standing up by moving brings the button back.
    if event == "PLAYER_STARTED_MOVING" then
        if not seated then return end
        seated = false
    end
    Campfire.Update()
end)

SLASH_NRFCAMPFIRE1 = "/nrflagerfeuer"
SlashCmdList.NRFCAMPFIRE = Campfire.Command
end)
