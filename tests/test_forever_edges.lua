-- Simulate only the two bars and the map. Native clicks must stay intact.
local combat, cursor, secret, frames = true, nil, {}, {}
local function native(kind, alpha)
    local obj = {alpha = alpha or 1, kind = kind}
    function obj:IsObjectType(name) return name == self.kind end
    function obj:IsMouseEnabled() return self.mouse end
    function obj:EnableMouse(on) assert(not combat);self.mouse=on end
    function obj:SetQuestBlobRingAlpha(a) self.questRing=a end
    function obj:SetArchBlobRingScalar(a) self.archRing=a end
    function obj:GetAlpha() return self.alpha end
    function obj:SetAlpha(a)
        assert(self.kind == "Texture" or (a >= 0 and a <= 1))
        self.alpha = a
    end
    function obj:IsMouseOver(top, bottom, left, right)
        assert(top > 0 and bottom < 0 and left < 0 and right > 0)
        return self.over or false
    end
    function obj:IsShown() return self.shown end
    function obj:SetMaskTexture(texture)
        assert(not combat and self.kind == "Minimap")
        self.mask = texture
    end
    return obj
end
local function create(_, _, parent)
    assert(not combat or not parent, "created a native child in combat")
    local frame = {parent = parent, events = {}, strokes = {}}
    frames[#frames + 1] = frame
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:SetScript(name, handler) self[name] = handler end
    function frame:EnableMouse(enabled) self.mouse = enabled end
    function frame:SetIgnoreParentAlpha(independent) self.independent = independent end
    function frame:SetPoint(point, anchor) assert(not anchor or anchor == self.parent) end
    function frame:SetSize() end
    function frame:SetAlpha(value) self.alpha = value end
    function frame:CreateTexture()
        local texture = {parent = self, SetPoint = self.SetPoint, SetSize = self.SetSize}
        function texture:SetColorTexture(r, g, b) assert(r and g and b) end
        self.strokes[#self.strokes + 1] = texture
        return texture
    end
    return frame
end
local env = setmetatable({
    InCombatLockdown = function() return combat end, CreateFrame = create,
    GetCursorInfo = function() return cursor end, unpack = unpack or table.unpack,
    MicroMenuContainer = native("Frame"), EditModeManagerFrame = native("Frame"),
    Minimap = native("Minimap"), MinimapBorder = native("Texture"),
    MinimapCompassTexture = native("Texture"), MinimapBackdrop = native("Frame"),
    GameTimeFrame = native("Button"), MiniMapMailFrame = native("Button"),
}, {__index = _G})
env._G = env
function env.EditModeManagerFrame:HookScript(event, handler) self[event] = handler end
local settings = {}
local UI = {Style = {WHITE = "square", Color = {border = {}, text = {.98,.96,.91}, gold = {1, .9, .5}, muted = {.8, .9, .9}}}}
function UI.Style.Border(frame, color) assert(color == UI.Style.Color.border); frame.rim = true end
function UI.Public(value) return value ~= secret end
function UI.Foreign(obj, fn)
    if not obj or obj.forbidden then return false end
    return true, fn(obj)
end
local project = {}
function project.Register(client, name, fn)
    assert(client == "Forever" and name == "UI")
    fn("NoRushFlow", UI, {account = {ui = settings}})
end
local path = "Forever/Modules/HUD/Edges.lua"
local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
chunk("NoRushFlow", project)
UI.StartEdges()
UI.StartEdges()
local watcher, micro, map = frames[1], env.MicroMenuContainer, env.Minimap
local function tick() watcher:OnUpdate(.04) end
tick()
assert(#frames == 1 and not map.mask and micro.alpha == 1 and env.MinimapBorder.alpha == 1)
assert(watcher.events.PLAYER_REGEN_ENABLED and watcher.events.PLAYER_ENTERING_WORLD)
combat = false
watcher:OnEvent("PLAYER_REGEN_ENABLED")
watcher:OnEvent("PLAYER_ENTERING_WORLD")
assert(#frames == 2 and frames[2].parent == map and frames[2].rim and frames[2].mouse == false)
assert(map.questRing==0 and map.archRing==0)
assert(map.mask == "square" and env.MinimapBorder.alpha == 0 and env.MinimapCompassTexture.alpha == 0)
assert(env.MinimapBackdrop.alpha == 1 and env.GameTimeFrame.alpha == 1 and env.MiniMapMailFrame.alpha == 1)
tick()
local handle = frames[3]
assert(handle.parent == micro and handle.independent and handle.mouse == false and #handle.strokes == 3)
assert(handle.alpha == 1 and micro.alpha < .15)
local strip = native("Frame")
env.NoRushFlowMinimapBar = strip
micro.over = true; tick()
assert(handle.alpha == 0 and micro.alpha == 1 and strip.alpha == 0 and #frames == 3)
micro.over, map.over = false, true; tick()
assert(micro.alpha < .15 and strip.alpha == 1)
map.over = false; tick()
assert(strip.alpha < .15)
combat = true
micro.over, strip.over = false, true; tick()
assert(micro.alpha < .15 and strip.alpha == 1)
micro.over, strip.over = secret, false; tick()
assert(micro.alpha == 1 and strip.alpha < .15)
combat, micro.over, cursor = false, false, "item"; tick()
assert(micro.alpha == 1 and strip.alpha == 1)
cursor, env.EditModeManagerFrame.shown = nil, true; tick()
assert(micro.alpha == 1 and strip.alpha == 1)
env.EditModeManagerFrame.shown, strip.forbidden = false, true; tick()
assert(micro.alpha < .15 and strip.alpha == 1)
micro.alpha, strip.forbidden = .6, false; tick()
assert(handle.alpha == 0 and micro.alpha == .6 and strip.alpha < .15)
settings.quietMode = false; tick()
assert(micro.alpha == .6 and strip.alpha == 1 and #frames == 3)
-- Keep a readable place name until the native tools are requested.
local title="Eastvale Logging Camp"
env.GetMinimapZoneText=function() return title end
env.GetCVarBool=function() return false end
env.MinimapCluster=native("Frame")
local cluster=env.MinimapCluster
cluster.ZoneTextButton,cluster.Tracking,cluster.BorderTop=native("Button"),native("Button"),native("Texture")
cluster.DielFrame=native("Frame")
map.ZoomIn,map.ZoomOut=native("Button"),native("Button")
env.TimeManagerClockButton=native("Button")
env.AddonCompartmentFrame=native("Button")
local shift=false
env.IsShiftKeyDown=function() return shift end
cluster.Tracking.mouse=true
env.CreateFrame=function(...)
    local f=create(...)
    f.Hide=function(self) self.shown=false end
    f.SetHeight=function() end
    f.SetShown=function(self,on) self.shown=on end
    f.IsMouseOver=function(self) return self.over end
    return f
end
local strings={}
UI.Style.Text=function()
    local t={SetPoint=function() end,SetJustifyH=function() end,SetWordWrap=function() end}
    function t:GetText() return self.text end
    function t:SetText(text) self.text=text end
    strings[#strings+1]=t
    return t
end
settings.quietMode=true
watcher:OnEvent("PLAYER_ENTERING_WORLD");tick()
local caption=frames[#frames]
assert(caption.shown and strings[1].text==title and strings[2].text=="N")
assert(cluster.ZoneTextButton.alpha==0 and env.GameTimeFrame.alpha==0 and env.MiniMapMailFrame.alpha==1)
map.over=true;tick()
assert(caption.shown and strip.alpha==1 and cluster.ZoneTextButton.alpha==0 and env.GameTimeFrame.alpha==0)
assert(cluster.DielFrame.alpha==0 and map.ZoomIn.alpha==0 and map.ZoomOut.alpha==0)
assert(env.TimeManagerClockButton.alpha==0 and cluster.Tracking.mouse and cluster.Tracking.alpha==1)
shift=true;tick()
assert(cluster.Tracking.mouse)
assert(not caption.shown and strip.alpha==1 and cluster.ZoneTextButton.alpha==1 and env.GameTimeFrame.alpha==1)
shift=false;map.over=false;strip.over=true;tick()
assert(strip.alpha==1)
strip.over=false;tick()
title="Goldhain";watcher:OnEvent("ZONE_CHANGED")
assert(strings[1].text==title and caption.shown and strip.alpha==0)
env.EditModeManagerFrame.shown=true;tick()
assert(not caption.shown and strip.alpha==1 and cluster.Tracking.alpha==1)
-- 3440 x 1440 at 1.2 UI scale. The native row spans 351 physical pixels.
settings.positions = {}
env.UIParent = {GetEffectiveScale=function() return 1.2 end, GetWidth=function() return 3440/1.2 end}
env.EditModeManagerFrame.shown=false
function env.UIParent:GetHeight() return 1200 end
cluster.GetEffectiveScale=env.UIParent.GetEffectiveScale
map.GetEffectiveScale=cluster.GetEffectiveScale
cluster.GetRight=env.UIParent.GetWidth
cluster.GetTop=env.UIParent.GetHeight
function map:SetSize(w,h) assert(w==h);self.width=w end
function map:ClearAllPoints() self.x=nil end
function map:SetPoint(_,parent,_,x,y) assert(parent==cluster); self.x,self.y=x,y end
watcher:OnEvent("PLAYER_ENTERING_WORLD")
assert(math.abs(map.width*1.2-250.667)<.01 and math.abs(map.x*1.2+48)<.01 and math.abs(map.y*1.2+80)<.01)
watcher:OnEvent("MINIMAP_UPDATE_ZOOM")
assert(math.abs(map.x*1.2+48)<.01)
-- Native buff row starts at the screen edge. Compare icon edges, not
-- the padded Blizzard container, at 3440 x 1440.
local buffs=native("Frame")
env.BuffFrame=buffs
buffs.GetEffectiveScale=map.GetEffectiveScale
function map:GetLeft() return 3141/1.2 end
function map:GetTop() return (1440-80)/1.2 end
buffs.x,buffs.y=3111/1.2,1200
function buffs:GetRight() return self.x end
function buffs:GetTop() return self.y end
function buffs:GetNumPoints() return 1 end
function buffs:GetPoint() return "TOPRIGHT",env.UIParent,"BOTTOMLEFT",self.x,self.y end
function buffs:SetPoint(_,_,_,x,y) assert(not combat); self.x,self.y=x,y end
local icon={IsVisible=function() return true end,GetRight=function() return buffs.x-12 end,
    GetTop=function() return buffs.y-2 end}
buffs.auraFrames={{Icon=icon,GetEffectiveScale=buffs.GetEffectiveScale}}
watcher:OnEvent("PLAYER_ENTERING_WORLD")
assert(math.abs(icon:GetTop()-map:GetTop())<.01 and math.abs((map:GetLeft()-icon:GetRight())*1.2-26.67)<.01)
watcher:OnEvent("MINIMAP_UPDATE_ZOOM")
assert(math.abs(icon:GetTop()-map:GetTop())<.01)
buffs.y=1199
combat=true; watcher:OnEvent("DISPLAY_SIZE_CHANGED"); assert(buffs.y==1199)
combat=false; watcher:OnEvent("PLAYER_REGEN_ENABLED"); assert(math.abs(icon:GetTop()-map:GetTop())<.01)
buffs.y=800;watcher:OnEvent("EDIT_MODE_LAYOUTS_UPDATED"); assert(buffs.y==800)
-- The native dropdown and the mail stack share the right gutter, even if
-- their scales differ from the map's. A mail update must not show empty mail.
local function tool(scale)
    local f=native("Frame")
    function f:GetEffectiveScale() return scale end
    function f:ClearAllPoints() assert(not combat); self.point=nil end
    function f:SetPoint(point,parent,relative,x,y)
        assert(not combat and not self.point and parent==map and relative=="TOPRIGHT")
        self.point,self.px,self.py=point,x*scale,y*scale
    end
    return f
end
local tracking,indicators=tool(1.2),tool(1)
tracking.Button=native("Button")
tracking.Button.mouse=true
local search,glass,lines=tracking.Button,native("Texture"),{}
tracking.Background=native("Texture")
local function click() return "tracking menu" end
search.OnClick=click
function search:GetRegions() return glass end
function search:HookScript(event,fn) assert(not self[event]); self[event]=fn end
function search:CreateLine(_,layer)
    assert(layer=="OVERLAY" and not combat)
    local l={}
    function l:SetStartPoint(point,parent,x,y) assert(point=="CENTER" and parent==search); self.x,self.y=x,y end
    function l:SetEndPoint(point,parent,x,y) assert(point=="CENTER" and parent==search); self.dx,self.dy=x,y end
    function l:SetThickness(width) self.width=width end
    function l:SetColorTexture(r,g,b) self.r,self.g,self.b=r,g,b end
    lines[#lines+1]=l
    return l
end
cluster.Tracking,cluster.IndicatorFrame=tracking,indicators
indicators.MailFrame=env.MiniMapMailFrame
indicators.MailFrame.shown=false
function map:GetRight() return env.UIParent:GetWidth()+self.x end
watcher:OnEvent("PLAYER_ENTERING_WORLD");tick()
assert(tracking.point=="CENTER" and math.abs(tracking.px-24)<.01 and tracking.py<0)
assert(indicators.point=="TOP" and math.abs(indicators.px-tracking.px)<.01 and indicators.py<tracking.py)
assert(tracking.Button.mouse and tracking.alpha==1 and not indicators.MailFrame.shown)
assert(tracking.Background.alpha==0 and glass.alpha==0 and indicators.MailFrame.alpha==1)
assert(#lines==21 and lines[21].dx==8 and lines[21].dy==-8)
assert(lines[1].g==UI.Style.Color.text[2] and search.OnClick==click)
search:OnEnter();assert(lines[1].g==UI.Style.Color.gold[2])
search:OnLeave();assert(lines[21].g==UI.Style.Color.text[2])
indicators.point=nil
assert(watcher.events.UPDATE_PENDING_MAIL)
combat=true;watcher:OnEvent("UPDATE_PENDING_MAIL");tick()
assert(not indicators.point and tracking.Button.mouse and tracking.alpha==1)
combat=false;watcher:OnEvent("PLAYER_REGEN_ENABLED")
assert(indicators.point=="TOP" and #lines==21 and search.OnClick==click)
cluster.Tracking,cluster.IndicatorFrame=nil,nil
env.MiniMapTracking,env.MiniMapMailFrame=tool(1),tool(1)
watcher:OnEvent("MINIMAP_UPDATE_ZOOM")
assert(env.MiniMapTracking.point=="CENTER" and env.MiniMapMailFrame.point=="TOP")
UI.combatAnchor = {SetWidth=function(self,w) self.width=w end}
local framesMade=0
local function slot()
    local b = native("Button")
    b.shown=true
    b.icon,b.SlotBackground,b.normal=native("Texture"),native("Texture"),native("Texture")
    function b:IsForbidden() return false end
    function b:GetNormalTexture() return self.normal end
    function b:GetEffectiveScale() return 1 end
    function b:CreateTexture()
        framesMade=framesMade+1
        return {SetAllPoints=function() end,SetColorTexture=function() end}
    end
    return b
end
local left,right = slot(),slot()
env.ActionButton1,env.ActionButton7=left,right
function left:GetLeft() return 1544.5 end
function right:GetRight() return 1895.5 end
function UI.Style.Border(button) button.outline=true end
path = "Forever/Modules/HUD/Layout.lua"
chunk = setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
chunk("NoRushFlow",project)
UI.started=true
UI.ApplyLayout=function() end
UI.WatchEditMode()
env.EditModeManagerFrame.shown=true
function cluster:GetTop() return 700 end
map.x=0;watcher:OnEvent("UPDATE_PENDING_MAIL")
assert(env.MiniMapTracking.px>0)
env.EditModeManagerFrame.shown=false;env.EditModeManagerFrame:OnHide()
assert(env.MiniMapTracking.px<0 and env.MiniMapMailFrame.px<0)
combat=true;UI.StyleActionBars()
assert(not left.outline and left.normal.alpha==1)
combat=false;UI.StyleActionBars();UI.StyleActionBars()
assert(framesMade==2 and left.outline and left.icon.alpha==1 and left.normal.alpha<.1)
assert(UI.combatAnchor.width==292.5)
function right:GetRight() return secret end
UI.StyleActionBars()
assert(UI.combatAnchor.width==264)
print("Forever edges and native slots OK")
