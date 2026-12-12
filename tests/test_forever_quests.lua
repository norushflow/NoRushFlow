-- Watch-list ownership, legacy data, quest item safety and recycled enemy plates.
local combat, item, panel, listener, secret = false,nil,nil,nil,{}
local texts = {}
local function widget()
    local f = {alpha=1,visible=true}
    function f:SetShown(on) self.visible=on end
    function f:Show() self.visible=true end
    function f:Hide() self.visible=false end
    function f:IsShown() return self.visible end
    f.IsVisible=f.IsShown
    function f:IsForbidden() return self.forbidden end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha=a end
    function f:SetScript(k,v) self[k]=v end
    function f:SetText(s) self.text=s; texts[s]=true end
    function f:GetStringHeight() return 16 end
    function f:GetHeight() return 1200 end
    function f:GetEffectiveScale() return 1.2 end
    function f:SetStatusBarColor(r,g,b) self.r,self.g,self.b=r,g,b end
    function f:SetValue(v) self.value=v end
    f.CreateTexture=widget
    return setmetatable(f,{__index=function(_,k)
        if k:match("^Set") or k:match("^Enable") or k:match("^Register") then return function() end end
    end})
end
local world,plate,bar = widget(),widget(),widget()
plate.UnitFrame=widget()
plate.UnitFrame.healthBar=bar
plate.UnitFrame.name=widget()
plate.UnitFrame.PlayerLevelDiffFrame=widget()
plate.UnitFrame.CastBarsContainer=widget()
plate.UnitFrame.CastBarsContainer.castBar=widget()
plate.UnitFrame.CastBarsContainer.castBar.BorderShield=widget()
local env=setmetatable({
    UIParent=world, unpack=unpack or table.unpack, GetLocale=function() return "deDE" end,
    InCombatLockdown=function() return combat end,
    CreateFrame=function(kind)
        local f=widget()
        if kind=="Button" then panel=f elseif kind=="Frame" then listener=f end
        return f
    end,
    C_SuperTrack={GetSuperTrackedQuestID=function() return 22 end},
    C_QuestLog={
        GetNumQuestWatches=function() return 2 end,
        GetQuestIDForQuestWatchIndex=function(i) return i*11 end,
        GetLogIndexForQuestID=function(id) return id/11 end,
        GetTitleForQuestID=function(id) return "Test "..id end,
        GetQuestObjectives=function() return {{text="Wolves: 3/7"},{text="4/4 Deer",finished=true}} end,
    },
    GetQuestLogSpecialItemInfo=function() return item end,
    C_NamePlate={GetNamePlateForUnit=function() return plate end},
    UnitName=function() return "Wolf" end, UnitLevel=function() return 10 end,
    UnitIsUnit=function() return true end, UnitCanAttack=function() return true end,
    UnitIsFriend=function() return false end, UnitHealth=function() return secret end,
    UnitHealthMax=function() return secret end,
    C_Timer={After=function(_,fn) fn() end},
},{__index=_G})
env._G=env
local UI={Public=function(v) return v~=secret end, Text=widget, Style={
    Text=widget, Font=function() end, Color={gold={1,.85,.55},success={.5,1,.8},danger={.97,.53,.45}}}}
local settings={}
local function loadHUD(name)
    local file="Forever/Modules/HUD/"..name..".lua"
    local chunk=setfenv and setfenv(assert(loadfile(file)),env) or assert(loadfile(file,"t",env))
    chunk("NoRushFlow",{Register=function(_,_,fn) fn("NoRushFlow",UI,{account={ui=settings}}) end})
end
loadHUD("Quests")
loadHUD("GuideNavigation")
local native=widget()
env.ObjectiveTrackerFrame=native
local function update() UI.GuideNavigation(nil,false) end
UI.StartQuests(update)
local events=listener
update()
assert(panel.visible and not native.visible and texts["Test 22"] and not texts["Test 11"])
assert(texts.Wolves and texts["3 / 7"] and texts.Deer)
combat=true
events:OnEvent("PLAYER_REGEN_DISABLED")
assert(not panel.rule.visible)
panel:OnClick("LeftButton")
assert(panel.rule.visible and texts["Test 11"])
panel:OnMouseWheel(-1)
combat=false
panel:OnClick("RightButton")
assert(native.visible and not panel.visible)
UI.ToggleQuests()
assert(not native.visible and panel.visible)
item="item"
update()
assert(native.visible and not panel.visible)
item=nil
loadHUD("Guide")
local z={name="ZygorGuidesViewerForever",IsForever=true,Frame=widget(),CurrentGuide={},CurrentStep={},
    db={profile={hidetracker=true}}}
env.ZGV=z
env.ObjectiveTrackerFrame=nil
UI.ToggleQuests()
UI.SetGuideMode(false)
assert(settings.compactGuide==false and panel.visible)
UI.GuideNavigation(z,true)
assert(not panel.visible)
native:Hide()
env.ObjectiveTrackerFrame=native
UI.SetGuideMode(false)
assert(panel.visible and not native.visible and z.db.profile.hidetracker)
settings.compactGuide=true
z.db.profile.enable_viewer=false
UI.GuideNavigation(z,false)
assert(panel.visible)
z.db.profile.enable_viewer=true
UI.GuideNavigation(z,true)
assert(not panel.visible)
env.ZGV=nil
native:Show()
env.C_QuestLog=nil
env.GetNumQuestWatches=function() return 1 end
env.GetQuestIndexForWatch=function() return 3 end
env.GetQuestLogTitle=function() return "Legacy",nil,nil,false,nil,nil,nil,42 end
env.GetNumQuestLeaderBoards=function() return 1 end
env.GetQuestLogLeaderBoard=function() return "1/2 Candles" end
update()
assert(panel.visible and texts.Candles and texts["1 / 2"])
env.GetQuestLogLeaderBoard=function() return secret end
update()
assert(not panel.visible and native.visible)
local row=widget()
local timer=widget()
timer.text="13"
function timer:GetText() return self.text end
local icons
local create=env.CreateFrame
env.CreateFrame=function(kind,name,parent)
    local f=create(kind,name,parent)
    function f:SetPoint(...) self.point={...} end
    function f:SetSize(w,h) self.w,self.h=w,h end
    if kind=="Frame" and parent and parent.hp then icons=f end
    return f
end
local first={layoutIndex=1,Icon={GetTexture=function() return 55 end},IsShown=function() return true end}
local second={layoutIndex=2,Icon={GetTexture=function() return 77 end},IsShown=function() return true end,
    Cooldown={GetCooldownTimes=function() error("restricted") end,GetCountdownFontString=function() return timer end}}
function row:GetChildren() return second,first end
function row:IsProtected() return true end
plate.UnitFrame.AurasFrame={DebuffListFrame=row}
plate.UnitFrame.UpdateAnchors=function() end
plate.UnitFrame.AurasFrame.RefreshAuras=function() end
env.hooksecurefunc=function(obj,key,fn) obj[key]=fn end
local active,custom=false
function UI.CreateCastBar(parent,unit,width,height,managed)
    assert(width==270 and managed)
    custom=widget()
    custom.fill,custom.label,custom.timeText=widget(),widget(),widget()
    custom.Refresh=function() custom:SetShown(active) end
    return custom
end
loadHUD("Plates")
UI.StartPlates()
events=listener
events:OnEvent("NAME_PLATE_UNIT_ADDED","nameplate1")
assert(plate.UnitFrame.PlayerLevelDiffFrame.alpha==0)
local hp=UI.PlateHealth("nameplate1")
assert(hp.g==.53)
local denied,reaction,controlled=false,4,false
env.UnitReaction=function(unit,other) assert(unit=="nameplate1" and other=="player");return reaction end
env.UnitPlayerControlled=function() return controlled end
env.UnitIsTapDenied=function() return denied end
events:OnEvent("UNIT_FACTION","nameplate1")
assert(hp.g==.85)
denied=true
events:OnEvent("UNIT_HEALTH","nameplate1")
assert(hp.g==.58)
reaction=2
events:OnEvent("PLAYER_TARGET_CHANGED")
assert(hp.g==.58)
denied=false
events:OnEvent("UNIT_FACTION","nameplate1")
assert(hp.g==.53)
denied,reaction=secret,secret
events:OnEvent("UNIT_HEALTH","nameplate1")
assert(hp.g==.53)
denied,controlled=true,true
events:OnEvent("PLAYER_TARGET_CHANGED")
assert(hp.g==.53)
env.UnitReaction,env.UnitIsTapDenied,env.UnitPlayerControlled=nil,nil,nil
local cast=plate.UnitFrame.CastBarsContainer
assert(row.alpha==0 and icons.slots[2].time.text=="13")
assert(icons.point[3]=="TOPLEFT" and icons.point[5]==8)
assert(icons.slots[1].h==18 and icons.slots[1].point[5]==13)
row.alpha=1
timer.text="9"
plate.UnitFrame.AurasFrame:RefreshAuras()
assert(row.alpha==0 and icons.slots[2].time.text=="9")
combat=true
timer.text=secret
events:OnEvent("UNIT_AURA","nameplate1")
assert(row.alpha==0 and icons.slots[2].time.text==secret)
timer.text="4"
icons:OnUpdate(.12)
assert(icons.slots[2].time.text=="4")
timer:Hide()
icons:OnUpdate(.12)
assert(icons.slots[2].time.text=="")
timer:Show()
second.Cooldown.GetCountdownFontString=function() error("restricted") end
events:OnEvent("UNIT_AURA","nameplate1")
assert(row.alpha==0 and icons.slots[2].visible and icons.slots[2].time.text=="")
function row:GetChildren() return first end
events:OnEvent("UNIT_AURA","nameplate1")
assert(not icons.slots[2].visible and not icons.slots[2].countdown)
combat=false
assert(cast.alpha==1 and not custom.visible)
active=true
events:OnEvent("UNIT_SPELLCAST_START","nameplate1")
assert(cast.alpha==0 and custom.visible and custom.unit=="nameplate1")
active=false
events:OnEvent("UNIT_SPELLCAST_STOP","nameplate1")
assert(cast.alpha==1 and not custom.visible)
active=true
assert(bar.alpha==0 and UI.PlateHealth("nameplate1").value==secret)
events:OnEvent("NAME_PLATE_UNIT_ADDED","nameplate2")
assert(not UI.PlateHealth("nameplate1") and UI.PlateHealth("nameplate2"))
assert(custom.unit=="nameplate2" and custom.visible and cast.alpha==0)
events:OnEvent("NAME_PLATE_UNIT_REMOVED","nameplate2")
assert(row.alpha==1)
assert(cast.alpha==1 and not custom.visible and cast.castBar.BorderShield.alpha==1)
assert(bar.alpha==1 and plate.UnitFrame.name.alpha==1 and plate.UnitFrame.PlayerLevelDiffFrame.alpha==1)
-- Use the actual cast factory on a fresh bar for native plate tests.
local castPath="Forever/Modules/Castbars.lua"
local loadCast=setfenv and setfenv(assert(loadfile(castPath)),env) or assert(loadfile(castPath,"t",env))
loadCast("NoRushFlow",{Register=function(_,_,init) init("NoRushFlow",UI) end})
UI.Style.Color.text={1,1,1}
UI.Style.Color.muted={.8,.8,.8}
UI.StyleStatusBar=function(fill) fill.GetStatusBarTexture=widget end
local factory=UI.CreateCastBar
UI.CreateCastBar=function(...)
    custom=factory(...)
    return custom
end
bar=widget()
plate.UnitFrame.healthBar=bar
-- Native plate shows Frostbolt without a usable casting token.
local src=cast.castBar
src.Text={GetText=function() return "Frostbolt" end}
src.CastTargetIndicator=widget()
src.BorderShield:Hide()
function src:GetMinMaxValues() return 0,100 end
function src:GetValue() return secret end
src.HookScript=src.SetScript
src:Hide()
active=false
events:OnEvent("NAME_PLATE_UNIT_ADDED","nameplate1")
src:Show()
src:OnShow()
assert(custom.visible and custom.fill.value==secret and custom.label.text=="Frostbolt")
assert(custom.fill.g==.53 and cast.alpha==0 and not custom.shield.visible)
src.BorderShield:Show()
custom:OnUpdate()
assert(custom.shield.visible)
-- Shadow Bolt on a targeted nameplate with an inaccessible native range.
combat=true
src.Text.GetText=function() return "Shadow Bolt" end
src.GetMinMaxValues=function() error("restricted range") end
src.CastTargetIndicator.IsShown=function() return secret end
env.Enum={StatusBarInterpolation={Immediate=0},StatusBarTimerDirection={ElapsedTime=1,RemainingTime=2}}
env.UnitCastingDuration=function(unit) assert(unit=="target");return secret end
function custom.fill:SetTimerDuration(v,_,dir) self.timer,self.dir=v,dir end
events:OnEvent("UNIT_SPELLCAST_START","nameplate1")
custom:OnUpdate()
assert(cast.alpha==0 and custom.visible and custom.label.text=="Shadow Bolt")
assert(custom.fill.timer==secret and custom.fill.dir==1 and custom.aimed.visible==secret)
-- Flow 18: one inaccessible alert discarded a working timer and label.
src.Text.GetText=function() return "Faerie Fire" end
custom.aimed.SetShown=function() error("restricted alert") end
src.ImportantCastIndicator=widget()
events:OnEvent("UNIT_SPELLCAST_START","nameplate1")
assert(custom.visible and cast.alpha==0 and custom.label.text=="Faerie Fire")
assert(custom.shield.visible and custom.important.visible and not custom.aimed.visible)
assert(UI.PlateStatus():find("Cast Flow") and UI.PlateStatus():find("aimed"))
src.BorderShield.IsShown=function() error("restricted shield") end
src.ImportantCastIndicator.IsShown=function() error("restricted marker") end
custom:OnUpdate()
assert(custom.visible and cast.alpha==0 and not custom.shield.visible and not custom.important.visible)
assert(custom.fill.timer==secret and UI.PlateStatus():find("Cast Flow"))
src.BorderShield=widget()
src.CastTargetIndicator=widget()
src.ImportantCastIndicator=nil
custom.aimed.SetShown=widget().SetShown
events:OnEvent("UNIT_SPELLCAST_START","nameplate1")
assert(custom.shield.visible and custom.aimed.visible and not UI.PlateStatus():find("aimed"))
local paint=custom.fill.SetStatusBarColor
custom.fill.SetStatusBarColor=function() error("unavailable tint") end
custom:OnUpdate()
assert(custom.visible and cast.alpha==0 and UI.PlateStatus():find("Flow %(tint%)"))
custom.fill.SetStatusBarColor=paint
env.UnitCastingDuration=function() return nil end
env.UnitChannelDuration=function() return secret end
events:OnEvent("UNIT_SPELLCAST_CHANNEL_START","nameplate1")
assert(custom.visible and custom.fill.dir==2)
combat=false
src:Hide()
custom:OnUpdate()
assert(not custom.visible and cast.alpha==1)
events:OnEvent("NAME_PLATE_UNIT_REMOVED","nameplate1")
plate.forbidden=true
events:OnEvent("NAME_PLATE_UNIT_ADDED","nameplate1")
assert(not UI.PlateHealth("nameplate1") and bar.alpha==1)
print("Forever: compact quest watch, combat, native fallback and nameplate recycling OK")
