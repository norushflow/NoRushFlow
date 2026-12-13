-- Lua-only regression test. The optional argument points to an installed viewer;
-- check the four styles and native display states. No guide or profile is loaded.
local unpack = unpack or table.unpack
local function noop() end
local function widget()
    local f = {shown=true, scripts={}, alpha=1, wheel=false, mouse=false}
    function f:IsShown() return self.shown end
    f.IsVisible = f.IsShown
    function f:Show()
        assert(not self.protected and not self.forbidden)
        if self.shown then return end
        self.shown=true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function f:Hide()
        assert(not self.protected and not self.forbidden)
        if not self.shown then return end
        self.shown=false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function f:SetShown(on) if on then self:Show() else self:Hide() end end
    function f:SetScript(name,fn) self.scripts[name]=fn end
    f.HookScript=f.SetScript
    function f:IsProtected() return self.protected or false end
    function f:IsForbidden() return self.forbidden or false end
    function f:IsMouseEnabled() return self.mouse end
    function f:IsMouseWheelEnabled() return self.wheel end
    function f:EnableMouse(v) self.mouse=v end
    function f:EnableMouseWheel(v) self.wheel=v end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha=a end
    function f:GetRegions() return self.region end
    function f:IsObjectType(k) return k=="Texture" end
    function f:GetStringHeight() return self.text and #self.text > 200 and 151 or 19 end
    function f:SetText(s) self.text=s end
    function f:GetText() return self.text end
    function f:SetFont(file) self.file=file end
    function f:GetFont() return self.file end
    function f:GetTop() return 750 end
    function f:GetHeight() return 1080 end
    function f:GetEffectiveScale() return (self.parent and self.parent:GetEffectiveScale() or 1) * (self.scale or 1) end
    function f:GetScale() return self.scale or 1 end
    function f:SetScale(s) self.scale=s end
    function f:GetNumPoints() return self.point and 1 or 0 end
    function f:GetPoint() return unpack(self.point) end
    function f:SetRotation(angle) self.angle=angle end
    f.SetTexture, f.SetVertexColor = noop, noop
    function f:SetPoint(...) self.point={...} end
    f.CreateTexture, f.CreateFontString = widget, widget
    for _,k in ipairs({"SetWidth","SetWordWrap","SetTextColor","SetJustifyH","ClearAllPoints","SetShadowColor",
        "SetShadowOffset","SetFrameStrata","SetClampedToScreen","SetSize","SetAllPoints","SetColorTexture","RegisterEvent","RegisterForClicks"}) do
        f[k]=noop
    end
    return f
end

local combat, skinLoaded, separate, card, event, secret = false, false, false, nil, nil, {}
local env=setmetatable({UIParent=widget(),unpack=unpack,GetLocale=function() return "deDE" end,
    InCombatLockdown=function() return combat end, CreateFont=widget,
    C_AddOns={IsAddOnLoaded=function(id) return id=="ZygorForeverSkin" and separate end},
    C_Timer={After=function(_, fn) fn() end}}, {__index=_G})
env._G=env
function env.CreateFrame(kind, name)
    local f=widget()
    if name=="NoRushFlowForeverGuide" then card=f elseif kind=="Button" then env.questPanel=f elseif not event then event=f end
    return f
end
function env.hooksecurefunc(obj,k,fn)
    local orig=assert(obj[k])
    obj[k]=function(...) orig(...);fn(...) end
end
local function run(path,...)
    local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    chunk(...)
end
local db,UI={}, {Public=function(value) return value~=secret end}
local Project={client="Forever"}
function Project.Register(client,component,loader)
    assert(client=="Forever")
    if component=="UI" then loader("NoRushFlow", UI, {account={ui=db}}) end
end
for _,file in ipairs({"Menu/Style","HUD/Style","HUD/GuideTheme","HUD/Quests","HUD/GuideNavigation","HUD/Guide"}) do
    run("Forever/Modules/"..file..".lua","NoRushFlow",Project)
end
UI.StartGuide()
assert(not card)
local shift=false
env.IsShiftKeyDown=function() return shift end
local name="ZygorGuidesViewerForever"
local z={IsForever=true,name=name,CurrentStep={},CurrentGuide={},Font="before",FontBold="before-bold",
    db={profile={enable_viewer=true,showcountsteps=2}},DoUpdateFrame=noop}
local styles={}
if arg[1] then
    z.UI={SkinData=noop}
    z.DIR="Interface\\AddOns\\"..name
    z.SKINSDIR="Interface\\AddOns\\"..name.."\\Skins\\"
    z.F={HTMLColor=function(s)
        return tonumber(s:sub(2,3),16)/255,tonumber(s:sub(4,5),16)/255,tonumber(s:sub(6,7),16)/255,1
    end}
    run(arg[1].."/Skins.lua",name,z)
    local skin=z.Skins:AddSkin("default","Default")
    for _,dir in ipairs({"Starlight","Starlight-glass","Stealth","Stealth-glass"}) do
        run(arg[1].."/Skins/Default/"..dir.."/Style.lua",name,z)
        styles[#styles+1]=assert(skin:GetStyle(dir:lower()))
    end
    skinLoaded=true
else
    z.Skins={GetSkin=function() return {GetStyle=function(_,id)
        local entry={id=id,WindowBackdropColor="original"}
        styles[#styles+1]=entry
        return entry
    end} end}
end
local before=skinLoaded and styles[1].WindowBackdropColor or "original"
env.ZGV=z
local function fire(e,n) event.scripts.OnEvent(event,e,n) end
fire("ADDON_LOADED",name)
assert(not card and #styles==4)
for _,s in ipairs(styles) do assert(s.WindowBackdropColor==UI.Style.Color.background) end
assert(z.Font:find("Inter",1,true))
local viewer=widget()
local controls={}
for _,k in ipairs({"TitleBar","MenuSettingsButton","TabContainer","Toolbar","ProgressBar","Scroll","DefaultStateButton"}) do
    controls[k]=widget()
end
controls.DefaultStateButton:Hide()
viewer.Controls=controls
viewer.Border=widget()
viewer.Border.Back=widget()
viewer.Border.region=widget()
viewer.Border.region.alpha=.7
viewer.wheel,viewer.Border.mouse=true,true
viewer.specialstate="normal"
viewer.ResizerLeft,viewer.ThinFlash=widget(),widget()
viewer.ThinFlash:Hide()
viewer.ShowSpecialState=function(self)
    local normal=self.specialstate=="normal"
    controls.DefaultStateButton:SetShown(not normal)
    for _,k in ipairs({"MenuSettingsButton","TabContainer","Toolbar","ProgressBar","Scroll"}) do
        controls[k]:SetShown(normal)
    end
    self.Border.Back:Show()
end
if skinLoaded then
    z.UIFrameFade, z.L, z.CFG = {}, {}, {LINES_PER_STEP=20}
    z.ActionBar, z.BugReport = {}, {GuideRating={HideRatingWidgets=noop}}
    controls.StepContainer=widget()
    run(arg[1].."/Skins/Default/ViewerFrame.lua",name,z)
    viewer.ShowSpecialState=assert(env.ZGV_DefaultSkin_Frame_Mixin.ShowSpecialState)
end
viewer.ApplySkin=noop
local function line(action,text)
    local l=widget()
    l.goal={action=action,questid=3,objnum=1}
    l.label=widget()
    l.label:SetText(text)
    return l
end
local task=line("kill","|cff00aaaaTest|r 3/7")
local route=line("goto","Ort")
local row=widget()
row.step,row.lines=z.CurrentStep,{task,route}
viewer.stepframes={row}
z.Frame=viewer
z:DoUpdateFrame()
local function compact()
    assert(card and card.shown and viewer.shown and not controls.TitleBar.shown and not controls.Scroll.shown,UI.GuideStatus())
    assert(not viewer.Border.mouse and not viewer.wheel and not viewer.ResizerLeft.shown and viewer.Border.region.alpha==0)
end
local function original()
    assert(not card.shown and controls.TitleBar.shown and controls.Scroll.shown and viewer.wheel)
    assert(viewer.Border.mouse and viewer.Border.region.alpha==.7 and viewer.ResizerLeft.shown)
end
compact()
shift=true
card.scripts.OnClick(card,"LeftButton")
assert(card.title.text=="Zurück zu Flow" and card.point[2]==viewer and card.point[1]=="BOTTOMLEFT")
shift=false
viewer.GetTop=function() return 1079 end
viewer:ShowSpecialState()
assert(card.shown and card.point[1]=="TOPLEFT" and card.point[3]=="BOTTOMLEFT")
card.scripts.OnClick(card,"LeftButton");compact()
assert(card.point[2]==env.UIParent)
viewer.stepframes={}
viewer:ShowSpecialState();original()
viewer.stepframes={row}
z:DoUpdateFrame();compact()
controls.Toolbar:Show();controls.Scroll:Show();z:DoUpdateFrame();compact()
assert(not controls.Toolbar.shown)
function z:SetVisible(_,on)
    self.Frame:SetShown(on)
    self.db.profile.enable_viewer=on
end
z:SetVisible(nil,false)
assert(not card.shown)
UI.SetGuideMode(true);compact()
assert(z.db.profile.enable_viewer)
assert(card.title.text=="Test |cffffda8b3/7|r" and card.detail.text=="Ort" and card.title.file==z.Font)
viewer:ShowSpecialState()
viewer.ThinFlash:Show()
assert(not viewer.ThinFlash.shown)
compact()
card.scripts.OnClick()
assert(card.title.text:find("Zurück") and controls.Scroll.shown and controls.TitleBar.shown)
card.scripts.OnClick()
compact()
-- Native previous/next can pause on a completed step and render rows late.
local nextStep=z.CurrentStep
local previous=widget()
previous.step,previous.lines={}, {line("kill","Wolf 7/7")}
previous.lines[1].goal.status="complete"
shift=true;card.scripts.OnClick(card,"LeftButton");shift=false
function z:PreviousStep(fast,forced)
    assert(forced)
    self.pause,self.CurrentStep,viewer.stepframes=not fast,previous.step,{previous}
    viewer:ShowSpecialState();self:DoUpdateFrame()
end
function z:SkipStep(fast,_,forced)
    assert(forced)
    self.pause,self.CurrentStep=not fast,nextStep
    self:DoUpdateFrame()
end
env.IsControlKeyDown=function() return false end
local mixin=env.ZGV_DefaultSkin_Frame_Mixin
if skinLoaded then mixin.PrevButton_OnClick(viewer,"LeftButton") else z:PreviousStep(false,true) end
assert(controls.Scroll.shown and card.title.text=="Zurück zu Flow")
card.scripts.OnClick(card,"LeftButton");compact()
assert(z.pause and card.title.text:find("Wolf") and card.detail.text=="Erledigt")
if skinLoaded then mixin.NextButton_OnClick(viewer,"LeftButton") else z:SkipStep(false,false,true) end
original()
viewer.stepframes={row}
z:DoUpdateFrame();compact()
assert(z.pause and card.title.text:find("Test"))
z.pause=false; viewer:ShowSpecialState(); compact()
viewer.specialstate="select"; viewer:ShowSpecialState()
assert(not card.shown and not controls.Scroll.shown and controls.DefaultStateButton.shown)
viewer.specialstate="normal"; viewer:ShowSpecialState(); compact()
viewer:Hide()
assert(not card.shown and viewer.Border.mouse)
viewer:Show(); compact()
for _,key in ipairs({"useitem","macrosrc","castspellid","extraaction","buttonicon","loadguide","script","petaction"}) do
    task.goal[key]=true; viewer:ShowSpecialState(); original(); task.goal[key]=nil
end
for _,value in ipairs({"","|Hitem:1|hX",secret,string.rep("A",250)}) do
    task.label.text=value;viewer:ShowSpecialState();original()
end
task.label.text="Test 4/7"
row.lines={task,line("get","Y")}; viewer:ShowSpecialState();compact()
assert(card.title.text:match("^Test "))
task.goal.status="complete";viewer:ShowSpecialState();compact()
assert(card.title.text=="Y")
task.goal.status=nil
row.lines={line("talk","NPC"),line("turnin","Done")}; viewer:ShowSpecialState();compact()
assert(card.title.text=="Done" and card.detail.text=="NPC")
row.lines={task}
row.is_sticky=true;viewer:ShowSpecialState();compact()
row.is_sticky=nil

-- Reproduce the Goldshire screenshot with a live conversation, its tip,
-- a delivery, two parallel groups and a future row. Never open guide files.
local npc=line("talk","Talk to |cff88ff88Maybell Maclure|r")
local tip=line("info","Inside the building.")
tip.goal,tip.tipgoal=nil,npc.goal
local turnin=line("turnin","Turn in |cff9955ff'The Escape'|r")
local function extra(...)
    local r=widget()
    r.step,r.lines,r.is_sticky={},{...},true
    return r
end
local boars=extra(line("kill","Stonetusk Boars"),line("get","Vials (0/6)"))
local flowers=extra(line("click","Duskweed"),line("get","Petals (0/18)"))
local future=extra(line("use","Later"))
future.is_sticky=false
row.lines={npc,tip,turnin}
viewer.stepframes={boars,row,flowers,future}
local tracker,bar,ctrl,arrow=widget(),widget(),widget(),widget()
env.ObjectiveTrackerFrame=tracker
tracker.parent=env.UIParent
function tracker:GetParent() return self.parent end
function tracker:SetParent(parent) assert(not combat);self.parent=parent end
function tracker:IsVisible() return self.shown and self.parent.shown end
z.ActionBar={Frame=bar,Active=true,ReanchorButtons=noop}
ctrl:SetPoint("TOP",env.UIParent,"TOP",0,-120)
ctrl.scale=1.25
arrow.parent,arrow.scale,arrow.protected=ctrl,.8,true
arrow.arrow,arrow.title,arrow.desc,arrow.special=widget(),widget(),widget(),widget()
arrow.arrow.arr,arrow.arrow.arrspecular=widget(),widget()
arrow.arrow.arr.SetSpriteNum=noop
arrow.arrow.arrspecular.alpha=.7
arrow.desc.alpha=.8
local icons={}
function arrow.arrow:CreateTexture()
    icons[#icons+1]=widget()
    return icons[#icons]
end
arrow.waypoint={type="way",goal=turnin.goal}
z.Pointer={ArrowFrameCtrl=ctrl,ArrowFrame=arrow,current_waypoint=arrow.waypoint}
if skinLoaded then
    -- Real native formatting, real rotation updates and real ShowSpecialState.
    env.LibRover={}
    env.CreateFromMixins=function(mixin) return setmetatable({},{__index=mixin}) end
    env.math=setmetatable({round=function(n) return math.floor(n+.5) end},{__index=math})
    env.max,env.min,env.floor=math.max,math.min,math.floor
    z.FormatDistance=function(n) return n.." m" end
    z.gradient3=function() return 1,1,1 end
    run(arg[1].."/Arrows/Arrows.lua",name,z)
    run(arg[1].."/Arrows/ArrowSkin.lua",name,z)
    arrow.options={}
    setmetatable(arrow,{__index=env.ZygorGuidesViewerFrame_ArrowSkin_Mixin})
else
    function arrow:ShowText(_,dist,eta,status)
        self.desc:SetText("|cffff8844"..dist.." m|r  "..eta..(status and "|n"..status or ""))
    end
    arrow.ShowTraveling=noop
end
local function move(dist,status)
    arrow:ShowText("Turn in 'The Escape'",dist,"1:21",status)
    event.scripts.OnUpdate(event,.2)
end
env.EditModeManagerFrame=widget()
env.EditModeManagerFrame:Hide()
move(622)
viewer:ShowSpecialState();compact()
assert(UI.GuideStatus():find("Kurzansicht") and UI.GuideStatus():find("Pfeil links"))
env.EditModeManagerFrame:Show();original()
assert(tracker.shown and bar.shown and ctrl.point[3]=="TOP")
env.EditModeManagerFrame:Hide();compact()
assert(card.title.text=="Turn in 'The Escape'" and card.detail.text:find("Talk to Maybell Maclure",1,true))
assert(card.hint=="Inside the building." and card.detail.text:find("622 m") and not card.detail.text:find("1:21"))
assert(card.point[4]==76 and ctrl.point[3]=="TOPLEFT" and math.abs(ctrl.point[4]*ctrl.scale-54)<.01)
assert(not tracker.shown and not bar.shown and arrow.title.alpha==0 and arrow.desc.alpha==0)
arrow:ShowTraveling(.01,math.pi/2,622)
assert(icons[1].angle==math.pi/2 and icons[2].shown and arrow.arrow.arr.alpha==0)
tracker:Show();bar:Show();move(519)
assert(not tracker.shown and not bar.shown and card.detail.text:find("519 m"))
UI.Text=widget
env.C_QuestLog={GetNumQuestWatches=function() return 2 end,
    GetQuestIDForQuestWatchIndex=function(i) return i end,
    GetTitleForQuestID=function(i) return "Test "..i end}
card.scripts.OnClick(card,"LeftButton")
local list=assert(env.questPanel)
assert(list.shown and list.header.text:find("Zurück zu Zygor") and list.header.text:find("1%-2 / 2"))
assert(not card.shown and not controls.Scroll.shown and not tracker.shown)
move(510)
assert(list.shown and not card.shown)
shift=true
list.scripts.OnClick(list,"LeftButton")
assert(not list.shown and card.shown and card.point[2]==viewer and controls.Scroll.shown)
shift=false
card.scripts.OnClick(card,"LeftButton");compact()
card.scripts.OnClick(card,"LeftButton")
assert(list.shown)
list.scripts.OnClick(list,"LeftButton")
compact()
assert(not list.shown and card.detail.text:find("510 m"))
UI.SetGuideMode(false)
z:SetVisible(nil,false)
assert(list.shown)
shift=true
list.scripts.OnClick(list,"LeftButton")
shift=false
assert(viewer.shown and controls.Scroll.shown and card.shown and card.point[2]==viewer and not list.shown)
card.scripts.OnClick(card,"LeftButton");compact()
card.scripts.OnClick(card,"LeftButton")
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not list.shown and not card.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
env.C_QuestLog=nil
card.scripts.OnClick(card,"RightButton")
assert(tracker.shown and bar.shown and controls.Scroll.shown and card.title.text:find("Zurück"))
assert(ctrl.scale==1.25 and ctrl.point[3]=="TOP" and ctrl.point[5]==-120)
assert(arrow.desc.alpha==.8 and arrow.title.alpha==1 and arrow.arrow.arr.alpha==1 and not icons[1].shown)
card.scripts.OnClick();compact()
arrow.specialmode="here";arrow.arrow:Hide();arrow.special:Show();move(0)
assert(card.point[4]==76 and card.detail.text=="Talk to Maybell Maclure" and ctrl.point[3]=="TOPLEFT")
arrow.specialmode=nil;arrow.arrow:Show()
move(420,"Travel warning")
assert(ctrl.point[3]=="TOP" and arrow.desc.alpha==.8 and card.point[4]==36)
for _,way in ipairs({"manual","corpse"}) do
    arrow.waypoint.type=way;move(351)
    assert(ctrl.point[3]=="TOP" and arrow.desc.alpha==.8 and card.point[4]==36)
end
arrow.waypoint.type="way";move(278)
assert(ctrl.point[3]=="TOPLEFT" and #icons==2)
combat=true;fire("PLAYER_REGEN_DISABLED")
tracker:Show()
assert(not tracker:IsVisible() and not card.shown and not controls.Scroll.shown)
viewer:ShowSpecialState()
assert(not tracker:IsVisible() and not card.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
assert(not tracker:IsVisible())
card.scripts.OnClick()
assert(tracker:IsVisible() and tracker.parent==env.UIParent)
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(tracker:IsVisible() and controls.Scroll.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");card.scripts.OnClick();compact()
combat=true
arrow.waypoint.type="manual";move(194)
assert(ctrl.point[3]=="TOPLEFT" and arrow.desc.alpha==.8)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(ctrl.point[3]=="TOP" and ctrl.scale==1.25)
arrow.waypoint.type="way";move(102)
-- The item bar is populated after the text. Keep its actual action while
-- switching automatically from the fallback to the compact objective.
local item=line("use","Use Lunar Pendant")
item.goal.itemid=123
bar:SetPoint("BOTTOM",env.UIParent,"BOTTOM",0,15)
bar.scale=.8
function bar:ClearAllPoints() assert(not combat); self.point=nil end
local key=widget()
key.protected=true
function key:GetAttribute(k) assert(k=="itemid"); return self.itemid end
z.ActionBar.Buttons={key}
row.lines={item,line("goal","Place a Sentinel Owl")}
key.itemid=456
viewer:ShowSpecialState();original()
key.itemid=123
z.ActionBar:ReanchorButtons();compact()
assert(bar.shown and not tracker:IsVisible() and card.title.text=="Place a Sentinel Owl")
assert(card.detail.text:find("Use Lunar Pendant",1,true))
assert(bar.point[1]=="LEFT" and bar.point[2]==env.UIParent and bar.point[3]=="TOPLEFT")
assert(math.abs(bar.point[4]*bar.scale-(card.point[4]+330+8))<.01)
local itemAnchor=bar.point
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not card.shown and bar.point==itemAnchor)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
card.scripts.OnClick(card,"RightButton")
assert(bar.point[1]=="BOTTOM" and bar.point[5]==15)
card.scripts.OnClick(card,"LeftButton");compact()
key.itemid=secret;z.ActionBar:ReanchorButtons();original()
key.itemid=123;z.ActionBar:ReanchorButtons();compact()
row.lines={npc,tip,turnin}
viewer:ShowSpecialState();compact()
assert(not bar.shown and bar.point[1]=="BOTTOM" and bar.point[5]==15)
flowers.lines[1].goal.useitem=true;viewer:ShowSpecialState();compact()
assert(bar.shown and not tracker.shown)
npc.goal.useitem=true;viewer:ShowSpecialState();original()
assert(bar.shown and tracker.shown and ctrl.point[3]=="TOP")
npc.goal.useitem=nil;flowers.lines[1].goal.useitem=nil
tracker:Hide()
viewer:ShowSpecialState();compact()
UI.SetGuideMode(false);original()
assert(not tracker.shown and bar.shown and arrow.desc.alpha==.8 and ctrl.point[3]=="TOP")
tracker:Show();UI.SetGuideMode(true);compact()
viewer:Hide()
assert(not card.shown and tracker.shown and not bar.shown and ctrl.point[3]=="TOP")
viewer:Show();compact()
UI.SetGuideMode(false)
env.ObjectiveTrackerFrame,z.Pointer,z.ActionBar=nil,nil,{}
row.lines,viewer.stepframes={task},{row}
UI.SetGuideMode(true);compact()
controls.Toolbar.protected=true;fire("PLAYER_ENTERING_WORLD");original()
controls.Toolbar.protected=nil
viewer:ShowSpecialState();compact()
UI.HasTargetQuestProgress=function(id,idx) return id==3 and idx==1 end
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not card.shown and not controls.Scroll.shown)
task.goal.objnum=2;UI.OnTargetQuestProgressChanged();assert(not card.shown)
card.scripts.OnClick()
assert(card.shown and controls.Scroll.shown)
card.scripts.OnClick()
original() -- do not refold a restored viewer in combat
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
combat=true
z.db.profile.hideincombat=true;viewer:ShowSpecialState();assert(not card.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
UI.SetGuideMode(false);original()
assert(z.Font=="before" and z.FontBold=="before-bold" and styles[1].WindowBackdropColor==before)
assert(z.db.profile.showcountsteps==2 and z.db.profile.hideincombat)
separate=true
UI.SetGuideMode(true);compact()
assert(z.Font=="before" and styles[1].WindowBackdropColor==before)
z.db.profile.windowlocked=true
viewer.Border:EnableMouse(false)
UI.SetGuideMode(false)
assert(not viewer.Border.mouse and not card.shown and controls.Scroll.shown)
print("Forever: active step, stickies, tracker, arrow, controls, combat and separate skin OK"..(skinLoaded and " (installed styles, viewer and arrow methods)" or ""))
