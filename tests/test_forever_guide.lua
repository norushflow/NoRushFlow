-- Lua-only regression test. The optional argument points to an installed viewer;
-- check the four styles and native display states. No guide or profile is loaded.
local unpack = unpack or table.unpack
local function noop() end
local function widget()
    local f = {shown=true, scripts={}, alpha=1, wheel=false, mouse=false}
    function f:IsShown() return self.shown end
    function f:SetEnabled(value) self.enabled=value end
    function f:IsEnabled() return self.enabled~=false end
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
function env.CreateFrame(kind, name, parent, template)
    local f=widget()
    if name=="NoRushFlowForeverHearth" then
        assert(not combat and not env.hearth and parent==env.UIParent and template=="SecureActionButtonTemplate")
        env.hearth=f
        f.GetHighlightTexture=widget
        function f:CreateTexture()
            local tex=widget()
            tex.SetHeight,tex.SetTexCoord=noop,noop
            return tex
        end
        function f:SetAttribute(key,value) assert(not combat);self[key]=value end
        function f:RegisterForClicks(...) self.clicks=table.concat({...},",") end
        function f:SetPoint(...) assert(not combat);self.point={...} end
    elseif kind=="Cooldown" then
        assert(parent==env.hearth and template=="CooldownFrameTemplate")
        function f:SetCooldown(start,duration) self.start,self.duration=start,duration end
    elseif name=="NoRushFlowForeverGuide" then
        card=f
        function f:SetSize(width,height) self.width,self.height=width,height end
        function f:GetHeight() return self.height end
    elseif name=="NoRushFlowForeverPrevButton" or name=="NoRushFlowForeverNextButton" then
        env[name]=f
        f.parent=parent
    elseif kind=="Button" then
        env.questPanel=f
        function f:SetSize(width) self.width=width end
        function f:GetWidth() return self.width end
    elseif not event then event=f end
    return f
end
function env.RegisterStateDriver(b,state,rule)
    assert(not combat and state=="visibility" and rule=="[combat] hide; show")
    b.driver=true
    b:Show()
end
function env.UnregisterStateDriver(b,state)
    assert(not combat and state=="visibility")
    b.driver=false
end
env.GameTooltip={IsOwned=function() return false end}
env.C_Item={GetItemInfoInstant=function(id) assert(id==6948);return id,nil,nil,nil,134414 end}
env.C_Container={GetItemCooldown=function(id) assert(id==6948);return 0,0 end}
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
local function fire(e,n)
    event.scripts.OnEvent(event,e,n)
    if e=="PLAYER_REGEN_ENABLED" then event.scripts.OnUpdate(event,.016) end
end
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
    if self.ActionBar and self.ActionBar.Frame then self.ActionBar.Frame:SetShown(on) end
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
controls.PrevButton,controls.NextButton=widget(),widget()
viewer.PrevButton_OnClick=mixin and mixin.PrevButton_OnClick or function(_,mouse)
    z:PreviousStep(mouse=="RightButton",true)
end
viewer.NextButton_OnClick=mixin and mixin.NextButton_OnClick or function(_,mouse)
    z:SkipStep(mouse=="RightButton",false,true)
end
previous.step.num,nextStep.num=1,2
if skinLoaded then mixin.PrevButton_OnClick(viewer,"LeftButton") else z:PreviousStep(false,true) end
assert(controls.Scroll.shown and card.title.text=="Zurück zu Flow")
card.scripts.OnClick(card,"LeftButton");compact()
assert(z.pause and card.title.text:find("Wolf") and card.detail.text=="Erledigt")
if skinLoaded then mixin.NextButton_OnClick(viewer,"LeftButton") else z:SkipStep(false,false,true) end
original()
viewer.stepframes={row}
z:DoUpdateFrame();compact()
assert(z.pause and card.title.text:find("Test"))
local prev,forward=assert(env.NoRushFlowForeverPrevButton),assert(env.NoRushFlowForeverNextButton)
local nav=prev.parent
assert(nav.shown and nav.number.text=="2" and forward.parent==nav and prev.point[4]<forward.point[4])
local function belowStep()
    assert(nav.point[2]==env.UIParent and nav.point[3]=="TOPLEFT" and nav.point[4]==76)
    assert(nav.point[5]<=card.point[5]-card:GetHeight()-10 and nav.point[5]<=-136)
end
belowStep()
local normalY=nav.point[5]
local function click(b,mouse) b.scripts.OnClick(b,mouse or "LeftButton") end
click(prev);compact()
assert(nav.shown and nav.number.text=="1" and z.CurrentStep==previous.step and z.pause)
belowStep()
assert(nav.point[5]==normalY)
assert(card.detail.text=="Erledigt")
controls.NextButton:SetEnabled(false);event.scripts.OnUpdate(event,.2)
assert(not forward:IsEnabled())
click(forward)
assert(z.CurrentStep==previous.step)
controls.NextButton:SetEnabled(true);event.scripts.OnUpdate(event,.2)
assert(forward:IsEnabled())
click(forward)
assert(z.CurrentStep==nextStep and not nav.shown) -- native fallback until the row is rendered
viewer.stepframes={row};z:DoUpdateFrame();compact()
assert(nav.shown and nav.number.text=="2")
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not nav.shown)
click(prev)
assert(z.CurrentStep==nextStep)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(nav.shown)
click(card,"RightButton")
assert(not nav.shown)
click(card);compact()
z:SetVisible(nil,false)
assert(nav.shown and not viewer.shown)
click(prev);compact()
assert(z.CurrentStep==previous.step and nav.number.text=="1")
click(forward,"RightButton")
assert(z.CurrentStep==nextStep and not z.pause)
viewer.stepframes={row};z:DoUpdateFrame();compact()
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
belowStep()
local normalHeight=card.title.GetStringHeight
card.title.GetStringHeight=function() return 57 end
move(621);belowStep()
assert(nav.point[5]<normalY)
card.title.GetStringHeight=normalHeight
move(622);belowStep()
assert(nav.point[5]==normalY)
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
assert(nav.shown and nav.point[2]==list and nav.point[3]=="BOTTOMLEFT" and nav.point[5]==-10)
local guideRows=viewer.stepframes
click(prev);compact()
belowStep()
assert(not list.shown and z.CurrentStep==previous.step)
click(forward)
viewer.stepframes=guideRows;z.pause=false;z:DoUpdateFrame();compact()
click(card)
assert(list.shown and nav.shown)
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
-- The viewer may be closed on a passive use line with a separate arrival goal.
local oldLines=row.lines
local use,arrive=line("use","Use Hearthstone"),line("complete","Return to the inn")
use.goal.itemid,use.goal.status=6948,"passive"
arrive.goal.condition_complete,arrive.goal.status=noop,"incomplete"
card.scripts.OnClick(card,"LeftButton")
assert(list.shown)
local oldStep=row.step
row.step={};z.CurrentStep=row.step
row.lines,row.step.goals={use,arrive},{use.goal,arrive.goal}
viewer:ShowSpecialState();compact()
assert(not list.shown)
local hearth=assert(env.hearth)
assert(hearth.shown and hearth.driver and hearth.type1=="item" and hearth.item1=="item:6948")
assert(hearth.clicks=="LeftButtonDown,LeftButtonUp" and not bar.shown)
assert(card.title.text==arrive.label.text and card.detail.text:find(use.label.text))
assert(hearth.point[2]==env.UIParent and hearth.point[4]==card.point[4]+330+8)
env.C_Container.GetItemCooldown=function() return 13,1800 end
hearth.scripts.OnEvent(hearth,"BAG_UPDATE_COOLDOWN")
assert(hearth.cooldown.start==13 and hearth.cooldown.duration==1800)
card.scripts.OnClick(card,"LeftButton")
assert(list.shown and not hearth.shown)
list.scripts.OnClick(list,"LeftButton")
assert(hearth.shown)
z:SetVisible(nil,false)
assert(not card.shown and list.shown and hearth.shown and hearth.point[4]==36+338+8)
assert(nav.shown and nav.point[2]==list and nav.point[3]=="BOTTOMLEFT" and nav.point[5]==-10)
assert(hearth.point[2]==env.UIParent)
assert(not z.db.profile.enable_viewer)
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(hearth.driver)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(hearth.shown)
z.CurrentStep={goals={{action="use",itemid=123}}}
event.scripts.OnUpdate(event,.2)
assert(not hearth.shown and not hearth.driver)
z.CurrentStep=row.step
event.scripts.OnUpdate(event,.2)
assert(hearth.shown)
-- Reaching the destination while hidden can leave the rendered status stale.
arrive.goal.GetStatus=function() return "complete" end
fire("ZONE_CHANGED")
assert(not hearth.shown)
arrive.goal.GetStatus=nil
fire("ZONE_CHANGED_INDOORS")
assert(hearth.shown)
arrive.goal.status="complete";fire("ZONE_CHANGED")
assert(not hearth.shown)
local direct=line("hearth","Return home")
row.lines,row.step.goals={direct},{direct.goal}
UI.SetGuideMode(true);compact()
assert(hearth.shown and card.title.text==direct.label.text)
card.scripts.OnClick(card,"RightButton")
assert(not hearth.shown and controls.Scroll.shown)
card.scripts.OnClick(card,"LeftButton");compact()
direct.goal.status="hidden";z:DoUpdateFrame()
assert(not hearth.shown)
direct.goal.status=nil
direct.goal.macrosrc="ignored";viewer:ShowSpecialState()
assert(not hearth.shown)
direct.goal.macrosrc=nil
viewer:ShowSpecialState();compact()
assert(hearth.shown)
combat=true;fire("PLAYER_REGEN_DISABLED")
row.lines,row.step,z.CurrentStep=oldLines,oldStep,oldStep
z:DoUpdateFrame()
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(not hearth.shown and not hearth.driver)
viewer:ShowSpecialState();compact()
-- A route can suggest the hearthstone during a plain talk step. Zygor
-- hides its arrow sprite and shows a separate secure child of the controller.
do
    local originalWay=arrow.waypoint
    local travel=widget()
    travel.parent,travel.protected,travel.item,travel.kind=ctrl,true,6948,"item"
    function travel:GetParent() return self.parent end
    function travel:GetWidth() return 60.8 end
    function travel:GetAttribute(key) assert(not combat and key=="type"); return self.kind end
    arrow.ArrowIcon=travel
    local path={type="route",pathnode={link={item=6948},parentlink={mode="hearth"}}}
    local function routeTick() event.scripts.OnUpdate(event,.2) end
    local function docked()
        assert(travel.shown and not hearth.shown and ctrl.point[3]=="TOPLEFT")
        assert(math.abs(travel:GetWidth()*travel:GetEffectiveScale()-36)<.01)
        assert(math.abs(ctrl.point[4]*ctrl.scale-50)<.01 and card.point[4]==76)
        assert(arrow.title.alpha==0 and arrow.desc.alpha==0 and not icons[1].shown)
    end
    row.lines={npc}
    viewer:ShowSpecialState();compact()
    arrow.waypoint=path
    if skinLoaded then
        env.LibRover.GetPlayerPosition=function() return 0,0,1 end
        z.GetMapContinent=function() return 1 end
        z.GetMapNameByID=function() return "Test zone" end
        arrow:ShowNothing()
        arrow:ShowText("Return to the inn")
    else
        arrow.arrow:Hide()
        arrow.title:SetText("Return to the inn")
        arrow.desc:SetText("|cffffff00Test zone|r")
    end
    routeTick();docked()
    assert(card.title.text:find("Talk to") and card.detail.text=="Return to the inn")
    arrow.desc:SetText(nil);routeTick();docked()
    arrow.title:SetText("Return to another inn");routeTick()
    assert(card.detail.text=="Return to another inn")
    click(card,"RightButton")
    assert(ctrl.scale==1.25 and ctrl.point[3]=="TOP" and arrow.title.alpha==1 and arrow.desc.alpha==.8)
    click(card);compact();docked()
    for _,kind in ipairs({"manual","corpse"}) do
        z.Pointer.DestinationWaypoint={type=kind};routeTick()
        assert(ctrl.scale==1.25 and ctrl.point[3]=="TOP" and arrow.title.alpha==1)
    end
    z.Pointer.DestinationWaypoint=nil
    travel.kind="toy";routeTick()
    assert(ctrl.point[3]=="TOP")
    travel.kind="item";travel.item=123;routeTick()
    assert(ctrl.point[3]=="TOP")
    travel.item=6948;path.pathnode.link=nil;path.pathnode.item=6948
    routeTick();docked()
    local point,scale=ctrl.point,ctrl.scale
    combat=true;fire("PLAYER_REGEN_DISABLED")
    travel.shown=false;routeTick()
    assert(ctrl.point==point and ctrl.scale==scale and not card.shown)
    combat=false;fire("PLAYER_REGEN_ENABLED")
    assert(ctrl.point[3]=="TOP" and ctrl.scale==1.25)
    travel.shown=true;routeTick();docked()
    -- If the step also requests the same item, only one button is needed.
    row.lines,row.step.goals={direct},{direct.goal}
    viewer:ShowSpecialState();compact();docked()
    travel.shown=false;arrow.waypoint=originalWay
    arrow.arrow:Show();move(415)
    assert(hearth.shown and ctrl.point[3]=="TOPLEFT" and math.abs(ctrl.point[4]*ctrl.scale-54)<.01)
    arrow.ArrowIcon=nil
    row.lines,row.step.goals=oldLines,nil
    viewer:ShowSpecialState();compact()
    assert(not hearth.shown)
end
UI.SetGuideMode(false)
z:SetVisible(nil,false)
assert(list.shown and not nav.shown)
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
-- The event and the lockdown flag need not change together. Track every
-- attempted change even if the integration catches an API error via pcall.
do
    local writes,restore={},{}
    local function monitor(frame,method)
        local originalMethod=assert(frame[method])
        restore[#restore+1]=function() frame[method]=originalMethod end
        frame[method]=function(...)
            writes[#writes+1]=method
            return originalMethod(...)
        end
    end
    for _,f in ipairs({viewer,viewer.Border,viewer.Border.Back,viewer.ThinFlash,controls.Scroll,
        controls.Toolbar,controls.TitleBar,bar,ctrl,arrow.title,arrow.desc,arrow.arrow.arr}) do
        for _,k in ipairs({"Show","Hide","SetAlpha","EnableMouse","EnableMouseWheel","SetPoint","ClearAllPoints","SetScale"}) do
            monitor(f,k)
        end
    end
    local first=row.step
    fire("PLAYER_REGEN_DISABLED") -- event first, lockdown still false
    assert(UI.GuideLocked() and not card.shown and not nav.shown)
    controls.Scroll.shown,viewer.ThinFlash.shown=true,true
    viewer.ThinFlash.scripts.OnShow(viewer.ThinFlash)
    z:DoUpdateFrame()
    UI.OpenGuideDetails()
    UI.ToggleGuide()
    UI.GuideNavigation(z,false)
    UI.GuideTheme(z,false)
    UI.OnTargetQuestProgressChanged()
    assert(z.Font~="before")
    combat=true
    z.CurrentStep={num=71}
    viewer.stepframes={}
    z:DoUpdateFrame()
    fire("ZONE_CHANGED")
    fire("PLAYER_REGEN_ENABLED") -- a locked frame remains after the event
    assert(UI.GuideLocked() and not card.shown)
    combat=false
    fire("PLAYER_REGEN_DISABLED") -- no unlocked update between fights
    event.scripts.OnUpdate(event,.2)
    assert(UI.GuideLocked() and not card.shown)
    combat=true
    local last=widget()
    last.step,last.lines={num=72},{line("talk","Newest step")}
    z.CurrentStep,viewer.stepframes=last.step,{last}
    z:DoUpdateFrame()
    combat=false
    event.scripts.OnEvent(event,"PLAYER_REGEN_ENABLED")
    fire("QUEST_WATCH_UPDATE")
    assert(#writes==0,table.concat(writes,","))
    assert(not card.shown and not nav.shown)
    for _,reset in ipairs(restore) do reset() end
    event.scripts.OnUpdate(event,.016)
    compact()
    assert(not UI.GuideLocked() and card.title.text=="Newest step" and nav.number.text=="72")
    assert(not viewer.ThinFlash.shown)
    z.CurrentStep,viewer.stepframes=first,{boars,row,flowers,future}
    z:DoUpdateFrame();compact()
end
combat=true;fire("PLAYER_REGEN_DISABLED")
tracker:Show()
assert(not tracker:IsVisible() and not card.shown and not controls.Scroll.shown)
viewer:ShowSpecialState()
assert(not tracker:IsVisible() and not card.shown and controls.Scroll.shown)
viewer.ThinFlash:Show()
assert(viewer.ThinFlash.shown)
local angle=icons[1].angle
arrow:ShowTraveling(.01,.37,278)
assert(icons[1].angle==angle)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
assert(not tracker:IsVisible() and not viewer.ThinFlash.shown)
arrow:ShowTraveling(.01,.65,278)
assert(icons[1].angle==.65)
card.scripts.OnClick()
assert(tracker:IsVisible() and tracker.parent==env.UIParent)
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(tracker:IsVisible() and controls.Scroll.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");card.scripts.OnClick();compact()
combat=true
arrow.waypoint.type="manual";move(194)
assert(ctrl.point[3]=="TOPLEFT" and arrow.desc.alpha==0)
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
assert(not card.shown and not controls.Scroll.shown)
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
