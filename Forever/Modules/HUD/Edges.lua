local _, Project = ...
Project.Register("Forever", "UI", function(_, UI, config)
local Style, settings = UI.Style, config.account.ui
local watcher, bordered, poll = nil, nil, 0
local caption, zone, north
local textScale = 1
local muted = {}
local handles = {}
local DIM = 0

local function muteRing(region)
    if region:IsObjectType("Texture") then region:SetAlpha(0) end
end

local function square(map)
    -- Keep the cluster movable. Only inset the stock top-right layout.
    local cluster = _G.MinimapCluster
    if cluster and cluster.GetRight and UIParent and UIParent.GetHeight
        and not (_G.EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
        local h = UIParent:GetHeight()
        local ratio = cluster:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local right, top = cluster:GetRight(), cluster:GetTop()
        if right and top and UIParent:GetWidth()-right*ratio < 75 and h-top*ratio < 100 then
            local r = map:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local scale = math.max(.85,math.min(1.35,h/1080))/r
            textScale = scale
            map:SetSize(188*scale,188*scale)
            map:ClearAllPoints()
            map:SetPoint("TOPRIGHT",cluster,"TOPRIGHT",
                (UIParent:GetWidth()-right*ratio)/r-36*scale,(h-top*ratio)/r-60*scale)
        end
    end
    map:SetMaskTexture(Style.WHITE)
    -- The circular boundary of quest overlays is rendered independently
    -- of the map mask. Keep the actual area fills, icons and routes.
    for _, method in ipairs({"SetQuestBlobRingAlpha","SetQuestBlobRingScalar",
        "SetArchBlobRingAlpha","SetArchBlobRingScalar"}) do
        if type(map[method]) == "function" then pcall(map[method],map,0) end
    end
    if bordered ~= map then
        local rim = CreateFrame("Frame", nil, map)
        rim:EnableMouse(false)
        rim:SetPoint("TOPLEFT", map, "TOPLEFT", -1, 1)
        rim:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 1, -1)
        Style.Border(rim, Style.Color.border, "OVERLAY")
        if map.GetEffectiveScale then
            Style.Border(map, {.043,.071,.078,.96}, "OVERLAY")
        end
        local tick = rim:CreateTexture(nil, "OVERLAY", nil, 1)
        tick:SetPoint("TOP")
        tick:SetSize(8, 2)
        tick:SetColorTexture(unpack(Style.Color.gold))
        bordered = map
    end
    UI.Foreign(_G.MinimapCompassTexture, muteRing)
    UI.Foreign(_G.MinimapBorder, muteRing)
end

local function writeZone()
    if not zone then return end
    local text = GetMinimapZoneText and GetMinimapZoneText()
    if not UI.Public(text) or not text or text == "" then text = GetZoneText and GetZoneText() end
    if not UI.Public(text) or not text or text == "" then zone:SetText(""); return end
    zone:SetText(text)
    if zone.IsTruncated and Style.Font then
        Style.Font(north,12*textScale,nil,Style.Color.gold)
        Style.Font(zone,16*textScale,nil,Style.Color.text)
        if zone:IsTruncated() then Style.Font(zone,14*textScale,nil,Style.Color.text) end
        if zone:IsTruncated() then Style.Font(zone,12*textScale,nil,Style.Color.text) end
    end
    local rotating = GetCVarBool and GetCVarBool("rotateMinimap")
    north:SetText(rotating and "" or "N")
end

local function createCaption(map)
    if caption or not _G.MinimapCluster or not MinimapCluster.ZoneTextButton then return end
    local f = CreateFrame("Frame", nil, map)
    f:EnableMouse(false)
    f:SetPoint("BOTTOMLEFT", map, "TOPLEFT", 0, 5)
    f:SetPoint("BOTTOMRIGHT", map, "TOPRIGHT", 0, 5)
    f:SetHeight(22)
    f:Hide()
    local name = Style.Text(f,16,Style.Color.text)
    name:SetPoint("LEFT")
    name:SetPoint("RIGHT",f,"RIGHT",-19,0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    local marker = Style.Text(f,12,Style.Color.gold)
    marker:SetPoint("RIGHT")
    caption, zone, north = f, name, marker
end

-- Align the visible top row, excluding native frame padding and the
-- collapse arrow. Keep custom placements and the native aura buttons.
local function alignBuffs(frame)
    local map = _G.Minimap
    if not map or not map.GetLeft or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    local ratio = frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local h = UIParent:GetHeight()
    local right,top = frame:GetRight(),frame:GetTop()
    local left,mapTop = map:GetLeft(),map:GetTop()
    if not (right and top and left and mapTop) then return end
    local r = map:GetEffectiveScale()/frame:GetEffectiveScale()
    if math.abs(right-left*r)*ratio>105 or h-top*ratio>130 or h-mapTop*r*ratio>130 then return end
    local insetX,insetY = 0,0
    local x,y
    for _,button in pairs(frame.auraFrames or {}) do
        local icon = button.Icon or button.icon
        if icon and icon.GetTop and icon:IsVisible() then
            local s = button:GetEffectiveScale()/frame:GetEffectiveScale()
            local ix,iy = icon:GetRight(),icon:GetTop()
            if ix and iy then
                x = math.max(x or 0,ix*s)
                y = math.max(y or 0,iy*s)
            end
        end
    end
    if x and right-x>=0 and right-x<32 then insetX=right-x end
    if y and top-y>=0 and top-y<12 then insetY=top-y end
    local gap = 20*math.max(.85,math.min(1.35,h/1080))/ratio
    local dx,dy = left*r-gap+insetX-right,mapTop*r+insetY-top
    if math.abs(dx)<.3 and math.abs(dy)<.3 then return end
    if frame:GetNumPoints()~=1 then return end
    local point,parent,relative,ox,oy = frame:GetPoint(1)
    if point then frame:SetPoint(point,parent,relative,ox+dx,oy+dy) end
end

local function positionBuffs()
    if not InCombatLockdown() then UI.Foreign(_G.BuffFrame,alignBuffs) end
end

-- Match the bag and chat glyphs. Draw on the dropdown itself, leaving its
-- hit area, menu and tooltip in Blizzard's hands.
local searchSkins = {}
local function skinSearch(button)
    if not button.CreateLine or not button.HookScript or not button.GetRegions then return end
    local art = searchSkins[button]
    if not art then
        art = {button:GetRegions()}
        local lines = {}
        local function stroke(x, y, dx, dy, width)
            local line = button:CreateLine(nil, "OVERLAY")
            line:SetStartPoint("CENTER", button, x, y)
            line:SetEndPoint("CENTER", button, dx, dy)
            line:SetThickness(width)
            lines[#lines+1] = line
        end
        for i = 0, 19 do
            local a, b = i*math.pi/10, (i+1)*math.pi/10
            stroke(-2+6*math.cos(a), 2+6*math.sin(a), -2+6*math.cos(b), 2+6*math.sin(b), 1.5)
        end
        stroke(2,-2,8,-8,2)
        local function tint(color)
            for _, line in ipairs(lines) do line:SetColorTexture(unpack(color)) end
        end
        tint(Style.Color.text)
        button:HookScript("OnEnter", function() tint(Style.Color.gold) end)
        button:HookScript("OnLeave", function() tint(Style.Color.text) end)
        searchSkins[button] = art
    end
    for _, region in ipairs(art) do UI.Foreign(region, muteRing) end
    return true
end

local function styleTracking(frame)
    local ok, styled = UI.Foreign(frame.Button or _G.MiniMapTrackingButton or frame, skinSearch)
    if ok and styled then UI.Foreign(frame.Background, muteRing) end
end

-- Move the native tracking dropdown and the whole indicator stack. Mail
-- visibility, tooltips and the layout of individual alerts stay with WoW.
local function dockTools(map)
    if not UIParent or not map.GetRight then return end
    local cluster = _G.MinimapCluster
    local scale = map:GetEffectiveScale()
    local right = map:GetRight()
    if not UI.Public(right) or not right then return end
    local room = UIParent:GetWidth()*UIParent:GetEffectiveScale()/scale - right
    local x = 18 * textScale
    -- A custom layout may put the map flush against the screen edge.
    if room < 2*x-1 then x = -x end
    local function dock(frame, point, offset)
        UI.Foreign(frame, function(f)
            local ratio = scale/f:GetEffectiveScale()
            f:ClearAllPoints()
            f:SetPoint(point, map, "TOPRIGHT", x*ratio, -offset*textScale*ratio)
        end)
    end
    local tracking = (cluster and cluster.Tracking) or _G.MiniMapTracking or _G.MiniMapTrackingButton
    dock(tracking, "CENTER", 13)
    UI.Foreign(tracking, styleTracking)
    local indicators = cluster and (cluster.IndicatorFrame or cluster.MailFrame)
    dock(indicators or _G.MiniMapMailFrame, "TOP", 29)
end

local function positionTools()
    if InCombatLockdown() or (_G.EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    UI.Foreign(_G.Minimap, dockTools)
end

local function refreshMap(_,event,key)
    if event == "UPDATE_PENDING_MAIL" then
        if C_Timer and C_Timer.After then C_Timer.After(0,positionTools) else positionTools() end
        return
    end
    if event == "CVAR_UPDATE" and key ~= "rotateMinimap" and key ~= "ROTATE_MINIMAP" then return end
    if not InCombatLockdown() and (event == nil or event == "PLAYER_REGEN_ENABLED"
        or event == "PLAYER_ENTERING_WORLD" or event == "MINIMAP_UPDATE_ZOOM"
        or event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" or event == "EDIT_MODE_LAYOUTS_UPDATED") then
        UI.Foreign(_G.Minimap, square)
        UI.Foreign(_G.Minimap, createCaption)
        positionBuffs()
        positionTools()
        if C_Timer and C_Timer.After then
            C_Timer.After(.15,function() positionBuffs(); positionTools() end)
        end
    end
    writeZone()
end
UI.RefreshMinimap = refreshMap

-- A small menu glyph follows its bar even if the player moves it. No extra
-- button, mouse listener, reparenting or replacement of secure menu scripts.
local function makeHandle(bar)
    local handle = CreateFrame("Frame", nil, bar)
    handle:EnableMouse(false)
    handle:SetIgnoreParentAlpha(true)
    handle:SetSize(16, 12)
    handle:SetPoint("LEFT", bar, "LEFT", 12, 0)
    for i = -1, 1 do
        local line = handle:CreateTexture(nil, "OVERLAY")
        line:SetPoint("LEFT", handle, "LEFT", 0, i * 5)
        line:SetSize(i == 0 and 11 or 16, 2)
        line:SetColorTexture(unpack(Style.Color.muted))
    end
    handle:SetAlpha(0)
    handles[bar] = handle
    return handle
end

local function hovered(frame)
    local over = frame:IsMouseOver(10, -10, -10, 10)
    return not UI.Public(over) or over
end

local function updateMenu(bar, open)
    local handle, alpha = handles[bar], bar:GetAlpha()
    -- Leave another add-on's fade alone. Alpha is quantized on some builds.
    if not UI.Public(alpha) or type(alpha) ~= "number"
        or math.abs(alpha - (handle and handle.dim and DIM or 1)) > .005 then
        if handle and handle.dim then
            handle:SetAlpha(0)
            handle.dim = false
        end
        return
    end
    if open or hovered(bar) then
        if handle and handle.dim then
            bar:SetAlpha(1)
            handle:SetAlpha(0)
            handle.dim = false
        end
    elseif not (handle and handle.dim) then
        if not handle then
            if InCombatLockdown() then return end
            handle = makeHandle(bar)
        end
        bar:SetAlpha(DIM)
        handle:SetAlpha(1)
        handle.dim = true
    end
end

-- Show native controls together as the cursor crosses the map or the gap
-- to the tools. Never dim the cluster itself (mail, pins and queue alerts).
local disabled = {}
local function quietControl(f)
    if not InCombatLockdown() and f.IsMouseEnabled and f.EnableMouse and f:IsMouseEnabled() then
        f:EnableMouse(false)
        disabled[f] = true
    end
end

local function mute(f)
    local alpha = f:GetAlpha()
    if UI.Public(alpha) and type(alpha) == "number" and alpha > 0 then
        muted[f] = alpha
        f:SetAlpha(0)
    end
end

local function restore(f)
    if f:GetAlpha() == 0 then f:SetAlpha(muted[f]) end
    muted[f] = nil
end

local function nativeControl(f)
    mute(f)
    quietControl(f)
    if f.Button then UI.Foreign(f.Button,quietControl) end
end

local function enable(f)
    if not f:IsMouseEnabled() then f:EnableMouse(true) end
    disabled[f] = nil
end

local function near(f)
    local ok, over = UI.Foreign(f,hovered)
    return ok and over
end

local function mapTools(open)
    local cluster, strip = _G.MinimapCluster, _G.NoRushFlowMinimapBar
    local header = cluster and cluster.ZoneTextButton
    local ready = caption and header and zone:GetText() and zone:GetText() ~= ""
    local hover = near(_G.Minimap) or near(strip) or near(cluster) or near(caption) or near(header)
    -- Plain hover keeps the same name, north marker and map bounds. Only
    -- an explicit Shift-hover reveals the original control strip.
    local native = open or not ready or (hover and IsShiftKeyDown and IsShiftKeyDown() and not InCombatLockdown())
    if caption then caption:SetShown(not native) end
    if native then
        for f in pairs(muted) do
            if f ~= strip then UI.Foreign(f,restore) end
        end
        if not InCombatLockdown() then
            for f in pairs(disabled) do UI.Foreign(f,enable) end
        end
    else
        UI.Foreign(header,nativeControl)
        UI.Foreign(cluster.BorderTop,mute)
        UI.Foreign(cluster.DielFrame,nativeControl)
        UI.Foreign(_G.TimeManagerClockButton,nativeControl)
        UI.Foreign(_G.GameTimeFrame,nativeControl)
        UI.Foreign(_G.AddonCompartmentFrame,nativeControl)
        local map = _G.Minimap
        UI.Foreign(map and map.ZoomIn or _G.MinimapZoomIn,nativeControl)
        UI.Foreign(map and map.ZoomOut or _G.MinimapZoomOut,nativeControl)
    end
    if open or hover then
        if strip and muted[strip] then UI.Foreign(strip,restore) end
    else
        UI.Foreign(strip,mute)
    end
end

local function editing(frame)
    local shown = frame:IsShown()
    return not UI.Public(shown) or shown
end

local function update(_, elapsed)
    poll = poll + elapsed
    if poll < .03 then return end
    poll = 0
    local cursor = GetCursorInfo and GetCursorInfo()
    local open = settings.quietMode == false or not UI.Public(cursor) or cursor
    if not open and _G.EditModeManagerFrame then
        local ok, active = UI.Foreign(_G.EditModeManagerFrame, editing)
        open = not ok or active
    end
    UI.Foreign(_G.MicroMenuContainer, function(bar) updateMenu(bar, open) end)
    mapTools(open)
end

function UI.StartEdges()
    if watcher then return end
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
    watcher:RegisterEvent("UPDATE_PENDING_MAIL")
    for _, event in ipairs({"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","EDIT_MODE_LAYOUTS_UPDATED","ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "MINIMAP_UPDATE_ZOOM", "CVAR_UPDATE"}) do
        pcall(watcher.RegisterEvent, watcher, event)
    end
    watcher:SetScript("OnUpdate", update)
    watcher:SetScript("OnEvent", refreshMap)
    refreshMap()
end
end)
