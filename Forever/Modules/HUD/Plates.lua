local _, Project = ...
Project.Register("Forever","UI",function(_,UI)
-- Reuse a single face per Blizzard plate. Leave the hit box, auras, cast
-- widgets and unit selection under Blizzard's control.
local faces, units = {}, {}
local hooked = setmetatable({}, {__mode="k"})
local color = UI.Style.Color
-- Only expose render modes, never unit names or restricted values.
local lastAura,lastCast="-","-"
function UI.PlateStatus()
    return "  ·  Debuffs "..lastAura.."  ·  Cast "..lastCast
end
local function create(parent,bar)
    local face = CreateFrame("Frame",nil,parent)
    face:Hide()
    face:EnableMouse(false)
    face:SetPoint("BOTTOM",bar,"BOTTOM")
    face:SetSize(270,32)
    face.name = UI.Text(face,17,"TOPLEFT",nil,0,0,color.text)
    face.name:SetWidth(226)
    face.name:SetWordWrap(false)
    face.name:SetJustifyH("LEFT")
    face.level = UI.Text(face,14,"TOPRIGHT",nil,-6,-2,color.muted)
    local hp = CreateFrame("StatusBar",nil,face)
    hp:SetPoint("BOTTOM")
    hp:SetSize(270,8)
    hp:SetStatusBarTexture(UI.Style.WHITE)
    hp:EnableMouse(false)
    local bg = hp:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.03,.07,.08,.84)
    face.hp,face.arrow = hp,{}
    for i=1,6 do
        local stroke = face:CreateTexture(nil,"ARTWORK")
        stroke:SetPoint("TOP",face,"BOTTOM",0,-4-i)
        stroke:SetSize(14-i*2,1)
        stroke:SetColorTexture(unpack(color.gold))
        face.arrow[i] = stroke
    end
    return face
end

-- Mirror only the debuffs Forever chose to display. The client owns the
-- original grid, so its anchors and the protected children stay untouched.
local function clearIcons(face)
    if face.icons then
        face.icons:Hide()
        for _,slot in ipairs(face.icons.slots) do slot.countdown=nil end
    end
    if face.rowAlpha then
        pcall(face.debuffList.SetAlpha,face.debuffList,face.rowAlpha)
        face.rowAlpha=nil
    end
end

-- Forward the client's rendered countdown to a font string. Never
-- compare, format or calculate with restricted combat times.
local function copyTime(slot)
    local label=slot.countdown
    if label and label:IsShown() then
        slot.time:SetText(label:GetText())
    else
        slot.time:SetText("")
    end
end

local function tickIcons(row,dt)
    row.elapsed=row.elapsed+dt
    if row.elapsed<.1 then return end
    row.elapsed=0
    for i=1,row.count do
        local slot=row.slots[i]
        if not pcall(copyTime,slot) then slot.time:SetText("") end
    end
end

local function iconSlot(row,i)
    if row.slots[i] then return row.slots[i] end
    local slot=CreateFrame("Frame",nil,row)
    slot:SetSize(18,18)
    slot:SetPoint("BOTTOMLEFT",row,"BOTTOMLEFT",(i-1)*23,13)
    slot:EnableMouse(false)
    local rim=slot:CreateTexture(nil,"BACKGROUND")
    rim:SetAllPoints()
    rim:SetColorTexture(.025,.055,.065,.95)
    slot.icon=slot:CreateTexture(nil,"ARTWORK")
    slot.icon:SetPoint("TOPLEFT",1,-1)
    slot.icon:SetPoint("BOTTOMRIGHT",-1,1)
    slot.icon:SetTexCoord(.08,.92,.08,.92)
    slot.time=UI.Text(slot,10,"TOP",nil,0,-19,color.text,"OUTLINE")
    slot.stacks=UI.Text(slot,10,"BOTTOMRIGHT",nil,1,-1,color.gold,"OUTLINE")
    row.slots[i]=slot
    return slot
end

local function copyStacks(slot,item)
    local count=item.CountFrame and item.CountFrame.Count
    if count and count:IsShown() then slot.stacks:SetText(count:GetText()) else slot.stacks:SetText("") end
end

local function debuffs(face)
    local list=face.debuffList
    if not list or list:IsForbidden() or not list:IsShown() then return clearIcons(face) end
    local items={}
    local prior=lastAura
    lastAura="Blizzard (grid)"
    for _,item in ipairs({list:GetChildren()}) do
        if item.Icon and item:IsShown() then items[#items+1]=item end
    end
    if #items==0 then lastAura=prior; return clearIcons(face) end
    lastAura="Blizzard (layout)"
    table.sort(items,function(a,b) return (a.layoutIndex or 0)<(b.layoutIndex or 0) end)
    if not face.icons then
        local row=CreateFrame("Frame",nil,face)
        row:SetPoint("BOTTOMLEFT",face,"TOPLEFT",0,8)
        row:SetSize(271,31)
        row:EnableMouse(false)
        row.slots,row.count,row.elapsed={},0,0
        row:SetScript("OnUpdate",tickIcons)
        face.icons=row
    end
    local row=face.icons
    for i,item in ipairs(items) do
        local slot=iconSlot(row,i)
        lastAura="Blizzard (icon)"
        local texture=item.Icon:GetTexture()
        if UI.Public(texture) and not texture then return clearIcons(face) end
        slot.icon:SetTexture(texture)
        if not pcall(copyStacks,slot,item) then slot.stacks:SetText("") end
        slot.countdown=nil
        local cd=item.Cooldown
        if cd and cd.GetCountdownFontString then
            local ok,label=pcall(cd.GetCountdownFontString,cd)
            if ok and UI.Public(label) then slot.countdown=label end
        end
        slot:Show()
    end
    for i=#items+1,#row.slots do row.slots[i].countdown=nil; row.slots[i]:Hide() end
    row.count=#items
    tickIcons(row,1)
    lastAura="Blizzard (alpha)"
    local alpha=list:GetAlpha()
    if not UI.Public(alpha) then return clearIcons(face) end
    face.rowAlpha=face.rowAlpha or alpha
    list:SetAlpha(0)
    row:Show()
    lastAura="Flow"
end

-- The native aura pool may be rebuilt after NAME_PLATE_UNIT_ADDED.
-- Wait until layout finishes, including target scale and pooled aura updates.
local function queueRow(face)
    if not face.unit or face.pending then return end
    face.pending=true
    C_Timer.After(0,function()
        face.pending=nil
        if face.unit and not pcall(debuffs,face) then clearIcons(face) end
    end)
end

local function watchLayout(frame,face)
    if not hooksecurefunc then return end
    local function watch(owner,key)
        if not owner or hooked[owner] or type(owner[key])~="function" then return end
        hooksecurefunc(owner,key,function() queueRow(face) end)
        hooked[owner]=true
    end
    watch(frame,"UpdateAnchors")
    watch(frame.AurasFrame,"RefreshAuras")
    watch(face.debuffList,"Layout")
end

local function stopCast(face)
    if face.cast then
        face.cast:SetScript("OnUpdate",nil)
        face.cast:Hide()
        face.cast.duration=nil
    end
    if face.castAlpha then
        pcall(face.nativeCast.SetAlpha,face.nativeCast,face.castAlpha)
        face.castAlpha=nil
    end
end

-- Prefer the same duration widget used by the target HUD. A nameplate
-- can have restricted min/max values even when the target timer works.
local function setTimer(cast,unit)
    local duration=UnitCastingDuration(unit)
    local direction=Enum.StatusBarTimerDirection.ElapsedTime
    if UI.Public(duration) and not duration then
        duration=UnitChannelDuration(unit)
        direction=Enum.StatusBarTimerDirection.RemainingTime
    end
    if UI.Public(duration) and not duration then return false end
    cast.fill:SetTimerDuration(duration,Enum.StatusBarInterpolation.Immediate,direction)
    if UI.Public(duration) then cast.duration=duration end
    return true
end

local function progress(cast,source)
    local low,high=source:GetMinMaxValues()
    cast.fill:SetMinMaxValues(low,high)
    local value=source:GetValue()
    cast.fill:SetValue(value)
end

local function timeLabel(cast)
    cast.timeText:SetFormattedText("%.1f s",cast.duration:GetRemainingDuration())
end

local function updateTime(cast)
    if cast.duration then timeLabel(cast) else cast.timeText:SetText("") end
end

local function copyWarning(source,key,region)
    local indicator=source[key]
    if not indicator then region:Hide(); return false end
    local visible=indicator:IsShown()
    if not UI.Public(visible) then
        region:SetShown(visible)
        return false
    end
    if visible then region:Show() else region:Hide() end
    return visible
end

-- Retry inaccessible alerts on the next cast event, not every frame.
local function warning(face,key,name)
    local cast=face.cast
    if cast.unavailable[name] then return false end
    local ok,visible=pcall(copyWarning,face.castSource,key,cast[name])
    if ok then return visible end
    cast.unavailable[name]=true
    pcall(cast[name].Hide,cast[name])
    lastCast="Flow ("..name..")"
    return false
end

local function syncWarnings(face)
    local shield=warning(face,"BorderShield","shield")
    local aimed=warning(face,"CastTargetIndicator","aimed")
    local important=warning(face,"ImportantCastIndicator","important")
    local tint=(aimed or important) and color.danger or shield and color.muted or color.gold
    face.cast.fill:SetStatusBarColor(unpack(tint))
end

local function syncCast(face)
    local source,cast=face.castSource,face.cast
    if not source:IsShown() then return stopCast(face) end
    face.castStage="progress"
    if not cast.timed then progress(cast,source) end
    face.castStage="label"
    cast.label:SetText(source.Text:GetText())
    face.castStage="show"
    cast:Show()
    if not cast.unavailable.time and not pcall(updateTime,cast) then
        cast.unavailable.time=true
        pcall(cast.timeText.SetText,cast.timeText,"")
        lastCast="Flow (time)"
    end
    if not cast.unavailable.tint and not pcall(syncWarnings,face) then
        cast.unavailable.tint=true
        lastCast="Flow (tint)"
    end
end

local function fallback(face)
    lastCast="Blizzard ("..(face.castStage or "start")..")"
    stopCast(face)
end

local function updateCast(face)
    local native,source=face.nativeCast,face.castSource
    face.castStage="frame"
    if not native or not UI.CreateCastBar or native:IsForbidden() then return stopCast(face) end
    if not face.cast then
        local cast=UI.CreateCastBar(face,face.unit,270,23,true)
        cast:SetPoint("TOPLEFT",face,"BOTTOMLEFT",0,-11)
        cast:EnableMouse(false)
        cast.shield=cast:CreateTexture(nil,"OVERLAY")
        if not pcall(cast.shield.SetAtlas,cast.shield,"nameplates-InterruptShield") then
            cast.shield=UI.Style.Text(cast,14,color.muted,"OUTLINE")
            cast.shield:SetText("X")
        end
        cast.shield:SetPoint("RIGHT",cast,"LEFT",-3,0)
        cast.shield:SetSize(14,16)
        cast.shield:Hide()
        cast.aimed=cast:CreateTexture(nil,"OVERLAY")
        cast.aimed:SetPoint("BOTTOMLEFT")
        cast.aimed:SetPoint("BOTTOMRIGHT")
        cast.aimed:SetHeight(1)
        cast.aimed:SetColorTexture(unpack(color.danger))
        cast.aimed:Hide()
        cast.important=UI.Text(cast,13,"TOPRIGHT",nil,-46,0,color.danger,"OUTLINE")
        cast.important:SetText("!")
        cast.important:Hide()
        face.cast=cast
    end
    local cast=face.cast
    cast.unit=face.unit
    if source and source.Text and source.GetMinMaxValues then
        if not source:IsShown() then return stopCast(face) end
        cast.duration=nil
        local target=UnitIsUnit(face.unit,"target")
        local token=UI.Public(target) and target and "target" or face.unit
        local ok,timed=pcall(setTimer,cast,token)
        cast.timed=ok and timed
        cast.unavailable={}
        lastCast=cast.timed and "Flow (timer)" or "Flow"
        syncCast(face)
        cast:SetScript("OnUpdate",function()
            if not pcall(syncCast,face) then fallback(face) end
        end)
    else
        cast.Refresh()
        if cast:IsShown() then lastCast="Flow" end
    end
    if not cast:IsShown() then return stopCast(face) end
    face.castStage="alpha"
    if not face.castAlpha then
        local alpha=native:GetAlpha()
        if not UI.Public(alpha) then return fallback(face) end
        face.castAlpha=alpha
    end
    native:SetAlpha(0)
end

local function refreshCast(face)
    if not pcall(updateCast,face) then fallback(face) end
end

local function release(unit)
    local face = units[unit]
    units[unit] = nil
    if not face then return end
    stopCast(face)
    face.nativeCast,face.castSource=nil,nil
    clearIcons(face)
    face.debuffList=nil
    pcall(face.Hide,face)
    for region,alpha in pairs(face.saved) do pcall(region.SetAlpha,region,alpha) end
    face.unit = nil
end

local function mute(face,region)
    if not region or not region.GetAlpha or face.saved[region] then return end
    local alpha = region:GetAlpha()
    if not UI.Public(alpha) then return end
    face.saved[region] = alpha
    region:SetAlpha(0)
end

local tagged = {.56,.58,.59,1}
local function plateColor(unit)
    local controlled = UnitPlayerControlled and UnitPlayerControlled(unit)
    if UI.Public(controlled) and not controlled then
        local denied = UnitIsTapDenied and UnitIsTapDenied(unit)
        if UI.Public(denied) and denied then return tagged end
        -- Neutral creatures can also be attacked. Check reaction first.
        local reaction = UnitReaction and UnitReaction(unit,"player")
        if UI.Public(reaction) and reaction == 4 then return color.gold end
    end
    local hostile = UnitCanAttack("player",unit)
    if UI.Public(hostile) and hostile then return color.danger end
    local friendly = UnitIsFriend("player",unit)
    return UI.Public(friendly) and friendly and color.success or color.gold
end

local function updateColor(face,unit)
    local tint = plateColor(unit)
    if face.tint ~= tint then
        face.hp:SetStatusBarColor(unpack(tint))
        face.tint = tint
    end
end

local function health(face,unit)
    face.hp:SetMinMaxValues(0,UnitHealthMax(unit))
    face.hp:SetValue(UnitHealth(unit))
    updateColor(face,unit)
end

local function identity(face,unit)
    face.name:SetText(UnitName(unit))
    local level = UnitLevel(unit)
    if UI.Public(level) and level and level<0 then level="??" end
    face.level:SetText(level)
    updateColor(face,unit)
end

local function selectTarget(face,unit)
    updateColor(face,unit)
    local target = UnitIsUnit(unit,"target")
    local selected = UI.Public(target) and target or false
    -- Blizzard scales the plate again after the target change. Keep the
    -- selected face at the reference size, and distant NPCs at native scale.
    if face.SetIgnoreParentScale then
        face:SetIgnoreParentScale(selected)
        face:SetScale(selected and UIParent:GetEffectiveScale()*face.designScale or face.baseScale)
    end
    queueRow(face)
    for _,line in ipairs(face.arrow) do line:SetShown(selected) end
end

local function attach(unit)
    release(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or plate:IsForbidden() then return end
    local frame = plate.UnitFrame
    if not frame or frame:IsForbidden() then return end
    local bars = frame.HealthBarsContainer
    local bar = bars and bars.healthBar or frame.healthBar
    if not bar or bar:IsForbidden() or not bar:IsShown() then return end
    local face = faces[bar]
    if not face then face = create(frame,bar); faces[bar] = face end
    if face.unit then release(face.unit) end
    face.saved,face.unit,units[unit] = {},unit,face
    local ratio = frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    face.designScale = math.max(.85,math.min(1.35,UIParent:GetHeight()/1080))
    face.baseScale = face.designScale/ratio
    face:SetScale(face.baseScale)
    health(face,unit)
    identity(face,unit)
    face.debuffList=frame.AurasFrame and frame.AurasFrame.DebuffListFrame or frame.BuffFrame
    pcall(watchLayout,frame,face)
    selectTarget(face,unit)
    mute(face,bar)
    if not face.saved[bar] then return release(unit) end
    mute(face,frame.name)
    mute(face,frame.level)
    mute(face,frame.levelText)
    mute(face,frame.PlayerLevelDiffFrame)
    -- The casting widget animates its own alpha. Fade its dedicated parent
    -- instead, so a delayed animation cannot bring back a second bar.
    face.nativeCast = frame.CastBarsContainer or frame.castBar
    local source=frame.CastBarsContainer and frame.CastBarsContainer.castBar or frame.castBar
    face.castSource=source
    if source and source.HookScript and not hooked[source] then
        local ok=pcall(source.HookScript,source,"OnShow",function()
            if face.unit then refreshCast(face) end
        end)
        if ok then hooked[source]=true end
    end
    refreshCast(face)
    mute(face,frame.selectionHighlight)
    face:Show()
end

function UI.PlateHealth(unit)
    local face = units[unit]
    if face and face:IsVisible() then return face.hp end
end

function UI.StartPlates()
    local events = CreateFrame("Frame")
    for _,event in ipairs({"NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_HEALTH","UNIT_MAXHEALTH",
        "UNIT_AURA","UNIT_NAME_UPDATE","UNIT_FACTION","UNIT_LEVEL","PLAYER_TARGET_CHANGED"}) do events:RegisterEvent(event) end
    for _,suffix in ipairs({"START","STOP","FAILED","INTERRUPTED","DELAYED","CHANNEL_START",
        "CHANNEL_UPDATE","CHANNEL_STOP","EMPOWER_START","EMPOWER_UPDATE","EMPOWER_STOP",
        "INTERRUPTIBLE","NOT_INTERRUPTIBLE"}) do
        pcall(events.RegisterEvent,events,"UNIT_SPELLCAST_"..suffix)
    end
    events:SetScript("OnEvent",function(_,event,unit)
        if event == "PLAYER_TARGET_CHANGED" then
            for key,face in pairs(units) do
                pcall(selectTarget,face,key)
                if face.castSource then refreshCast(face) end
            end
            return
        end
        if not UI.Public(unit) or type(unit)~="string" or not unit:match("^nameplate%d+$") then return end
        local ok = true
        if event == "NAME_PLATE_UNIT_REMOVED" then release(unit)
        elseif event == "NAME_PLATE_UNIT_ADDED" then ok = pcall(attach,unit)
        elseif event == "UNIT_AURA" then
            if units[unit] then queueRow(units[unit]) end
        elseif event:match("^UNIT_SPELLCAST_") then
            local face=units[unit]
            if face and not face.castPending then
                face.castPending=true
                C_Timer.After(0,function()
                    face.castPending=nil
                    if face.unit then refreshCast(face) end
                end)
            end
        elseif units[unit] then
            ok = pcall((event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH") and health or identity,units[unit],unit)
        end
        if not ok then release(unit) end
    end)
end
end)
