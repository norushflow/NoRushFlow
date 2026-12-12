local env = setmetatable({unpack=unpack or table.unpack},{__index=_G})
env._G=env
local events,strip,win,client,combat
local function widget()
    local f={shown=true,alpha=1,mouse=true}
    function f:GetHeight() return 1200 end
    function f:GetStringWidth() return #self.text*8 end
    function f:SetText(s) self.text=s end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) assert(not combat); self.alpha=a end
    function f:IsMouseEnabled() return self.mouse end
    function f:EnableMouse(b) assert(not combat); self.mouse=b end
    function f:Hide() self.shown=false end
    function f:SetShown(b) self.shown=b end
    function f:IsShown() return self.shown end
    function f:SetScript(k,fn) self[k]=fn end
    f.HookScript=f.SetScript
    f.CreateTexture,f.CreateLine=widget,widget
    return setmetatable(f,{__index=function(_,k)
        if k:match("^Set") or k:match("^Register") or k=="ClearAllPoints" then return function() end end
    end})
end
env.GetLocale=function() return "deDE" end
env.InCombatLockdown=function() return combat end
env.UIParent,env.BagsBar,env.EditModeManagerFrame=widget(),widget(),widget()
env.EditModeManagerFrame:Hide()
local slot=widget()
env.BagsBar.GetChildren=function() return slot end
local free={0,1,4,6,1,0}
local size={20,6,6,6,6,4}
env.Enum={BagIndex={ReagentBag=5}}
env.C_Container={
    GetContainerNumSlots=function(i) return size[i+1] end,
    GetContainerNumFreeSlots=function(i) return free[i+1],i==4 and 1 or 0 end,
}
env.CreateFrame=function(kind,name,parent)
    local f=widget()
    if name then env[name]=f
    elseif kind=="Frame" and parent==win and win then strip=f
    elseif kind=="Frame" and not parent then events=f end
    return f
end
local UI={Style={Color={text={1},gold={1}},Window=function() end,Divider=widget},
    Text=widget,Public=function() return true end}
local NRF={}
function NRF.Register(_,_,fn) fn("NoRushFlow",UI,{account={ui={}}}) end
function NRF.CreateBagWindow(_,_,adapter) client=adapter end
local path="Forever/Modules/Bags.lua"
local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
chunk("NoRushFlow",NRF)
assert(not UI.StartPack() and env.BagsBar.alpha==1)
function NRF.ToggleBags()
    if not win then
        win=widget()
        env.NRFBagWindow=win
        client.window(win)
        strip:OnShow()
    else
        win:Hide()
        strip:OnHide()
    end
end
assert(UI.StartPack())
local pack=env.NoRushFlowForeverPack
assert(pack.shown and pack.label.text=="12 frei" and #pack.lines>10)
assert(not slot.mouse and env.BagsBar.alpha==0)
pack:OnClick("LeftButton")
assert(win.shown)
for i,n in ipairs(free) do assert(strip.cells[i].label.text==n.."/"..size[i]) end
free[5]=0
events:OnEvent("BAG_UPDATE_DELAYED")
assert(pack.label.text=="11 frei" and strip.cells[5].label.text=="0/6")
for i in ipairs(free) do free[i]=0 end
events:OnEvent("BAG_UPDATE_DELAYED")
assert(pack.label.text=="0 frei" and strip.cells[1].label.text=="0/20")
pack:OnClick("RightButton")
assert(slot.mouse and env.BagsBar.alpha==1)
pack:OnClick("LeftButton")
assert(not win.shown and not slot.mouse and env.BagsBar.alpha==0)
env.EditModeManagerFrame.shown=true
env.EditModeManagerFrame:OnShow()
assert(not pack.shown and slot.mouse and env.BagsBar.alpha==1)
env.EditModeManagerFrame:Hide()
env.EditModeManagerFrame:OnHide()
assert(pack.shown and not slot.mouse)
combat=true
local calls=0
env.ToggleAllBags=function() calls=calls+1 end
pack:OnClick("LeftButton")
assert(calls==1)
print("Forever: pack toggle, bag capacities, specialty slots, edit mode and combat OK")
