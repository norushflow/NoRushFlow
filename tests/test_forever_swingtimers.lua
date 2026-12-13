local UI = {started=true, Style={WHITE="white"}}
local combat, editing, onEvent = false, false
local project = {Register=function(_,_,init) init("NoRushFlow",UI) end}
function InCombatLockdown() return combat end
function CreateFrame()
    return {RegisterEvent=function() end, SetScript=function(_,_,fn) onEvent=fn end}
end
function hooksecurefunc() end
UIParent = {GetEffectiveScale=function() return 1.2 end}
EditModeManagerFrame = {IsShown=function() return editing end}
local function timer()
    local bar={points={}}
    function bar:ClearAllPoints() self.points={} end
    function bar:SetPoint(...) table.insert(self.points,{...}) end
    function bar:SetWidth(w) self.width=w end
    function bar:SetHeight(h) self.height=h end
    function bar:GetEffectiveScale() return .9 end
    function bar:SetStatusBarTexture() end
    function bar:SetStatusBarColor() end
    function bar:CreateTexture() return {SetAllPoints=function() end, SetColorTexture=function() end} end
    function bar:GetRegions() end
    function bar:GetChildren() end
    return {StatusBar=bar,systemInfo={isInDefaultPosition=true},
        GetWidth=function() return 426 end,GetRegions=function() end,GetChildren=function() return bar end}
end
assert(loadfile("Forever/Modules/SwingTimers.lua"))("NoRushFlow",project)
UI.InstallSwingTimers()
SwingTimerMainHandFrame, SwingTimerOffHandFrame, SwingTimerRangedFrame = timer(),timer(),timer()
local function check(frame,y)
    local bar=frame.StatusBar
    local p=bar.points[1]
    assert(#bar.points==1 and p[1]=="CENTER" and p[2]==UIParent and p[3]=="BOTTOM" and p[4]==0)
    assert(math.abs(p[5]*bar:GetEffectiveScale()/UIParent:GetEffectiveScale()-y)<.01)
    assert(bar.width==426 and bar.height==3)
end
onEvent(nil,"ADDON_LOADED","Blizzard_SwingTimer")
check(SwingTimerMainHandFrame,84)
check(SwingTimerOffHandFrame,67)
check(SwingTimerRangedFrame,50)
editing=true
UI.InstallSwingTimers()
assert(SwingTimerMainHandFrame.StatusBar.points[1][2]==SwingTimerMainHandFrame)
editing=false
SwingTimerOffHandFrame.systemInfo.isInDefaultPosition=false
onEvent(nil,"EDIT_MODE_LAYOUTS_UPDATED")
check(SwingTimerMainHandFrame,84)
assert(SwingTimerOffHandFrame.StatusBar.points[1][2]==SwingTimerOffHandFrame)
combat=true
editing=true
UI.InstallSwingTimers()
check(SwingTimerMainHandFrame,84)
print("Forever swing timers: footer, scaling, edit mode, combat OK")
