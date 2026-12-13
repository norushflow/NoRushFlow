-- Simulate native Forever viewers, including their implicit data refresh and
-- the bottom frame manager. No Blizzard code, account or spellbook required.
local UI,db = {},{}
local Project = {
    Register=function(client,component,f)
        assert(client=="Forever" and component=="UI")
        f("NoRushFlow",UI)
    end,
    Inline=function(_,en) return en end,
    rotationNamespace={
        RotationExtras={Forever={HUNTER={{5116,"cc"},{5384,"def"}}}},
        ForeverCooldownTemplate=function() return {cycle={{3044,2973},2643},cd={19574}} end,
    },
}
function GetLocale() return "deDE" end
function UnitClass() return "Hunter","HUNTER" end
function FindBaseSpellByID(id) return id==14281 and 3044 or id end
function UI.GetCharacterSettings() return db end
function UI.GetSpecialization() return 1 end
local combat,available,custom,layout,enabled,editing = false,true,false,1,"0",false
function InCombatLockdown() return combat end
function UI.NativeActionBars() return not custom end
local messages = {}
function UI.Message(text) messages[#messages+1]=text end
local restricted = {}
function UI.Public(value) return value~=restricted end
C_CooldownViewer={IsCooldownViewerAvailable=function() return available end}
C_CVar={GetCVar=function() return enabled end,SetCVar=function(_,v) assert(not combat); enabled=v end}
local known = {
    [10]={spellID=5116,isKnown=true}, [11]={spellID=3044,isKnown=true},
    [12]={spellID=2643,isKnown=false}, [13]={spellID=14281,isKnown=false},
    [14]={spellID=999,isKnown=true,isInvisible=true}, [15]={spellID=5384,isKnown=false},
    [16]={spellID=19574,isKnown=false},[17]={spellID=19801,isKnown=true},
    [20]={spellID=1130,isKnown=true,selfAura=false}, [21]={spellID=3045,isKnown=true,selfAura=true},
    [22]={spellID=1978,isKnown=true,selfAura=false},
}
local order = {{10,12,11,13,14,16},{15,17},{20,21},{22}}
local calls, reads, changes = 0,0,0
local function forbidden()
    calls=calls+1
    error("unsafe manager access")
end
function C_CooldownViewer.GetCooldownViewerCooldownInfo(id)
    assert(not combat and type(id)=="number")
    reads=reads+1
    return known[id]
end
CooldownViewerSettings = {GetDataProvider=forbidden,layoutManager={activeLayoutID=layout},
    IsShown=function() return editing end, HookScript=function(self,event,f) self[event]=f end}
local queue = {}
C_Timer={After=function(_,f) queue[#queue+1]=f end}
local function run()
    for _=1,2 do
        assert(#queue<=1,"events should coalesce")
        if #queue==1 then table.remove(queue,1)() end
    end
    assert(#queue==0,"recursive layout refresh")
end
local events
function CreateFrame()
    return {RegisterEvent=function() end,SetScript=function(_,_,cb) events=cb end}
end
local layoutHooks,pointHooks = {},{}
function hooksecurefunc(viewer,method,callback)
    if method=="SetPoint" then
        assert(not pointHooks[viewer])
        pointHooks[viewer]=callback
        return
    end
    assert(method=="Layout" and not layoutHooks[viewer])
    layoutHooks[viewer]=callback
end
UIParent={GetEffectiveScale=function() return 1 end,
    GetWidth=function() return 1920 end,GetHeight=function() return 1080 end}
local chatTop = 216
ChatFrame1={IsForbidden=function() return false end, GetEffectiveScale=function() return 1 end,
    GetLeft=function() return 32 end, GetTop=function() return chatTop end,
    HookScript=function(self,event,fn) self[event]=fn end}
local dimmed
function UI.SetCooldownBarOpacity(active) dimmed=active end
UI.combatAnchor={GetCenter=function() return 960,365 end,GetTop=function() return 390 end}
-- Blizzard tables are read-only to the add-on. The mock frame methods keep
-- their geometry separately, like engine-side widget methods.
local function readonly(data)
    return setmetatable({}, {__index=data,__newindex=forbidden})
end
local function frame(parent,id,index)
    local point={"TOP",parent,"TOP",0,-100}
    local scale=1
    local f={layoutIndex=index,cooldownID=id,alertsByEvent={},RefreshLayout=forbidden,
        RefreshData=forbidden,UpdateShownState=forbidden,BreakFromFrameManager=forbidden,
        ApplySystemAnchor=forbidden,SetCooldownID=forbidden,GetAuraData=forbidden}
    function f:GetPoint() if point then return unpack(point) end end
    function f:GetNumPoints() return point and 1 or 0 end
    function f:GetWidth() return 264 end
    function f:GetHeight() return 36 end
    function f:IsForbidden() return false end
    function f:IsProtected() return self==MainActionBar or f.protected end
    function f:GetParent() return parent end
    function f:GetScale() return scale end
    function f:SetScale(v) assert(not combat); scale=v;changes=changes+1 end
    function f:ClearAllPoints() if combat and self:IsProtected() then forbidden() end; point=nil end
    function f:SetPoint(...)
        if combat and self:IsProtected() then forbidden() end
        point={...};changes=changes+1
        if pointHooks[self] then pointHooks[self](self,...) end
    end
    function f.nativeReset() point={"BOTTOM",parent,"BOTTOM",0,50} end
    function f:GetEffectiveScale() return scale end
    return readonly(f),f
end
MainActionBar=frame(UIParent)
MultiBarBottomLeft,MultiBarBottomRight=frame(MainActionBar),frame(MainActionBar)
local children,items,data={},{},{}
for lane,name in ipairs({"EssentialCooldownViewer","UtilityCooldownViewer","BuffIconCooldownViewer","BuffBarCooldownViewer"}) do
    local viewer,methods=frame(UIParent)
    methods.systemInfo={isInDefaultPosition=true}
    methods.Layout=forbidden
    _G[name]=viewer
    children[lane]={}
    function methods:IsShown() return enabled=="1" end
    function methods:GetChildren() assert(not combat); return unpack(children[lane]) end
    for i,id in ipairs(order[lane]) do
        items[id],data[id]=frame(viewer,id,i)
        table.insert(children[lane],1,items[id]) -- pool traversal is unordered
    end
end
local function parent(f) return select(2,f:GetPoint()) end
local function position(id)
    local _,relative,_,x,y=items[id]:GetPoint()
    assert(relative==UI.combatAnchor,"missing "..id)
    return math.floor(x*items[id]:GetScale()+.5),math.floor(-y*items[id]:GetScale()+.5)
end
for _,file in ipairs({"CooldownPlan","Cooldowns"}) do
    assert(loadfile("Forever/Modules/HUD/"..file..".lua"))("NoRushFlow",Project)
end
UI.started=true
UI.StartCooldowns()
assert(not events and enabled=="0")
UI.CooldownCommand("auto")
run()
assert(UI.cooldownFrames and enabled=="1",table.concat(messages))
assert(dimmed and parent(MainActionBar)==UIParent and MainActionBar:GetPoint()=="BOTTOMLEFT")
assert(select(4,MainActionBar:GetPoint())==32 and select(5,MainActionBar:GetPoint())==286)
assert(parent(EssentialCooldownViewer)==UI.combatAnchor and parent(UtilityCooldownViewer)==UI.combatAnchor)
chatTop=250
ChatFrame1:OnSizeChanged();run()
assert(select(5,MainActionBar:GetPoint())==320)
ChatFrame1.GetEffectiveScale=function() return .9 end
ChatFrame1:OnDragStop();run()
assert(select(5,MainActionBar:GetPoint())==295)
assert(math.abs(select(4,MainActionBar:GetPoint())-28.8)<.001)
assert(position(11)==0 and select(2,position(11))==0)
assert(select(2,position(10))==46 and select(2,position(21))==84)
assert(select(2,position(22))==86 and parent(items[14])==UIParent)
local before=changes
events(nil,"PLAYER_LEVEL_UP");run()
assert(changes==before and parent(items[12])==UIParent,"level alone is not training")
known[12].isKnown=true
events(nil,"SPELLS_CHANGED");events(nil,"SPELLS_CHANGED");run()
assert(position(11)==-22 and position(12)==22)
before=changes
events(nil,"SPELLS_CHANGED");run()
assert(changes==before,"no changes")
local count=reads
events(nil,"PLAYER_TALENT_UPDATE")
combat=true
layoutHooks[EssentialCooldownViewer]()
assert(dimmed and parent(EssentialCooldownViewer)==UI.combatAnchor)
known[13].isKnown=true
known[11].isKnown=false
known[16].isKnown=true
events(nil,"SPELLS_CHANGED");events(nil,"PLAYER_TALENT_UPDATE");run()
assert(changes==before and reads==count)
-- Simulate Blizzard re-anchoring rows and icons after a surprise pull.
EssentialCooldownViewer.nativeReset()
items[10].nativeReset()
items[11].nativeReset()
data[11].cooldownID=99
data[12].protected=true
items[12].nativeReset()
events(nil,"PLAYER_REGEN_DISABLED")
layoutHooks[EssentialCooldownViewer]()
layoutHooks[UtilityCooldownViewer]()
assert(#queue==0)
run()
assert(parent(EssentialCooldownViewer)==UI.combatAnchor and position(10)==-17)
assert(items[11]:GetPoint()=="BOTTOM" and items[12]:GetPoint()=="BOTTOM")
assert(reads==count and dimmed and MainActionBar:GetPoint()=="BOTTOMLEFT")
data[11].cooldownID=11
data[12].protected=false
layoutHooks[EssentialCooldownViewer]();run()
assert(position(11)==-22 and position(12)==22 and reads==count)
for _=1,3 do
    UtilityCooldownViewer:SetPoint("BOTTOM",UIParent,"BOTTOM",0,15)
    assert(parent(UtilityCooldownViewer)==UI.combatAnchor)
    items[10].nativeReset()
    layoutHooks[EssentialCooldownViewer]()
    assert(position(10)==-17 and #queue==0 and reads==count)
end
combat=false
items[10].nativeReset()
events(nil,"PLAYER_REGEN_ENABLED")
assert(position(10)==-17,"no flash at the clock before the delayed rescan")
run()
assert(position(13)==-44 and position(16)==44)
known[11].isKnown=true
known[16].isKnown=false
known[15].isKnown=true
events(nil,"SPELLS_CHANGED");run()
assert(position(11)==-22 and position(15)==-34 and parent(items[13])==UIParent)
db.cooldownChoices={["1/1"]={["1/3044"]="hide",["1/19801"]="pin"}}
events(nil,"SPELLS_CHANGED");run()
assert(parent(items[11])==UIParent and position(17)==-34)
CooldownViewerSettings.layoutManager.activeLayoutID=2
events(nil,"SPELLS_CHANGED");run()
assert(position(11)==22 and position(15)==-34)
known[11].isKnown=false
UI.CooldownCommand("own");run()
assert(position(10)==-44 and position(12)==0 and position(13)==44 and position(20)==-14)
editing=true
CooldownViewerSettings:OnShow()
assert(not dimmed and not UI.cooldownFrames and MainActionBar:GetPoint()=="TOP")
assert(parent(items[13])==EssentialCooldownViewer and parent(EssentialCooldownViewer)==UIParent)
UtilityCooldownViewer.systemInfo.isInDefaultPosition=false
UtilityCooldownViewer:SetPoint("TOPLEFT",UIParent,"TOPLEFT",300,-500)
editing=false
CooldownViewerSettings:OnHide();run()
assert(UI.cooldownFrames and parent(items[15])==UtilityCooldownViewer)
assert(UtilityCooldownViewer:GetPoint()=="TOPLEFT" and select(4,UtilityCooldownViewer:GetPoint())==300)
-- Native reflow and a pool release. Never restore over a newer Blizzard point.
items[10]:SetPoint("LEFT",UIParent,"LEFT",10,0)
EssentialCooldownViewer:SetPoint("BOTTOM",UIParent,"BOTTOM",0,15)
layoutHooks[EssentialCooldownViewer]()
layoutHooks[UtilityCooldownViewer]()
run()
assert(parent(EssentialCooldownViewer)==UI.combatAnchor and position(10)==-44)
items[12]:ClearAllPoints()
data[12].layoutIndex=nil
events(nil,"SPELLS_CHANGED");run()
assert(items[12]:GetNumPoints()==0)
UI.CooldownCommand("off");run()
assert(enabled=="0" and not db.cooldownMode and not UI.cooldownFrames)
assert(not dimmed and MainActionBar:GetPoint()=="TOP" and items[10]:GetPoint()=="LEFT" and items[10]:GetScale()==1)
assert(EssentialCooldownViewer:GetPoint()=="BOTTOM" and UtilityCooldownViewer:GetPoint()=="TOPLEFT")
data[12].layoutIndex=2
available=false
UI.CooldownCommand("auto");run()
assert(not UI.cooldownFrames and enabled=="0")
available=true
custom=true
events(nil,"PLAYER_ENTERING_WORLD");run()
assert(not UI.cooldownFrames)
custom=false
enabled="1"
events(nil,"PLAYER_ENTERING_WORLD");run()
assert(UI.cooldownFrames)
UI.CooldownCommand("off");run()
assert(enabled=="1","do not disable a previously enabled manager")
for i=31,42 do
    known[i]={isKnown=true,spellID=900+i}
    items[i],data[i]=frame(EssentialCooldownViewer,i,i)
    table.insert(children[1],items[i])
end
data[42].alertsByEvent[1]={}
UI.CooldownCommand("auto");run()
assert(position(42)==-110 and parent(items[41])==UIParent)
data[42].cooldownID=restricted
events(nil,"SPELLS_CHANGED");run()
assert(not UI.cooldownFrames and parent(MainActionBar)==UIParent)
data[42].cooldownID=42
events(nil,"SPELLS_CHANGED");run()
assert(UI.cooldownFrames)
enabled="0"
events(nil,"CVAR_UPDATE","cooldownViewerEnabled");run()
assert(not db.cooldownMode and not UI.cooldownFrames and enabled=="0")
for _,info in pairs(known) do info.isKnown=false end
UI.CooldownCommand("auto");run()
assert(not UI.cooldownFrames and parent(MainActionBar)==UIParent)
assert(calls==0,"forbidden method or write, even inside pcall")
print("Forever CDM: read-only native data, learning, ranks, talents, profiles, pooling, combat, fallback, restoration OK")
