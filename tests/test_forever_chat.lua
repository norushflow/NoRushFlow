local combat, watcher, bubble, shift, command, selected
local buttons={}
local function noop() end
local function frame()
    local f={alpha=1, shown=true}
    function f:SetScript(key,fn) self[key]=fn end
    function f:SetAlpha(value) self.alpha=value end
    function f:GetAlpha() return self.alpha end
    function f:IsShown() return self.shown end
    function f:HasFocus() return self.focus end
    function f:SetShown(value) self.shown=value end
    function f:Hide() self.shown=false end
    function f:IsMouseOver() return self.over end
    function f:ResetAllFadeTimes() self.restored=true end
    f.SetPoint,f.SetSize,f.RegisterEvent,f.EnableMouse=noop,noop,noop,noop
    f.SetAllPoints,f.SetColorTexture,f.CreateTexture=noop,noop,frame
    f.CreateLine,f.SetStartPoint,f.SetEndPoint,f.SetThickness=frame,noop,noop,noop
    f.SetScale,f.SetFrameStrata,f.SetTextColor=noop,noop,noop
    function f:Show() self.shown=true end
    function f:GetWidth() return 420 end
    function f:SetText(s) self.label=s end
    function f:GetStringWidth() return #self.label*8 end
    function f:GetFont() return self.file or "Original",self.size or 19,"" end
    function f:SetFont(file,size) self.file,self.size=file,size end
    function f:GetSpacing() return self.spacing or 0 end
    function f:SetSpacing(v) self.spacing=v end
    return f
end
local settings={}
local tabOpened, online, toast = nil, 2, "1"
local UI={Style={Text=frame,Font=function(f,size) f:SetFont("Inter",size) end,
    Color={text={1,1,1},success={0,1,0},gold={1,1,0}}},Public=function() return true end}
function UI.Foreign(f,fn)
    if not f then return false end
    if f.forbidden then return false,"forbidden" end
    return true,fn(f)
end
local chat, tab, edit, button, other=frame(),frame(),frame(),frame(),frame()
tab.alpha=.65
local env=setmetatable({ChatFrame1=chat,ChatFrame1Tab=tab,ChatFrame1EditBox=edit,
    ChatFrameMenuButton=button,ChatFrame1BottomTexture=frame(),ChatFrame1Background=frame(),ChatFrame2=other,GeneralDockManager=frame(),
    QuickJoinToastButton={forbidden=true},NUM_CHAT_WINDOWS=2,unpack=unpack or table.unpack,
    ToggleFriendsFrame=function(tab) tabOpened=tab end,FRIEND_TAB_FRIENDS=1,
    BNGetNumFriends=function() return 20,online end,
    C_FriendList={GetNumOnlineFriends=function() return 1 end},
    BNToastFrame={SetToastsEnabled=function(self,enabled) self.enabled=enabled end},
    C_CVar={GetCVar=function(name) assert(name=="showToastWindow");return toast end,
        SetCVar=function(name,value) assert(name=="showToastWindow"); toast=value end},
    InCombatLockdown=function() return combat end,
    UIParent={GetHeight=function() return 1080 end},ChatFrame2Tab=frame(),
    IsShiftKeyDown=function() return shift end,
    GetLocale=function() return "deDE" end,IsInGroup=function() return true end,
    GetChatWindowInfo=function(i) return i==1 and "Allgemein" or "Kampflog" end,
    ChatFrame_OpenChat=function(s) command=s end,
    FCF_SelectDockFrame=function(f) selected=f end,
    CreateFrame=function(kind)
        if kind=="Button" then local b=frame();buttons[#buttons+1]=b;return b end
        if not watcher then watcher=frame();return watcher end
        bubble=frame();return bubble
    end},{__index=_G})
env._G=env
local path="Forever/Modules/HUD/Chat.lua"
local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
chunk("NoRushFlow",{Register=function(client,id,fn)
    assert(client=="Forever" and id=="UI")
    fn("NoRushFlow",UI,{account={ui=settings}})
end})
UI.StartChat()
local friends=table.remove(buttons,1)
assert(friends.count.label=="3" and toast=="0" and settings.blizzardToasts==false)
assert(env.BNToastFrame.enabled==false)
friends:OnClick();assert(tabOpened==1)
online=3;watcher:OnEvent("BN_FRIEND_ACCOUNT_ONLINE")
assert(friends.count.label=="4" and chat.alpha==0)
friends:OnEnter();friends:OnLeave()
local function folded()
    assert(chat.alpha==0 and button.alpha==0 and tab.alpha==0 and edit.alpha==0 and bubble.shown)
end
local function open()
    assert(chat.alpha==1 and button.alpha==1 and tab.alpha==.65 and edit.alpha==1 and not bubble.shown)
end
local function tick() watcher:OnUpdate(.05) end
folded();assert(other.alpha==1)
local function compact()
    assert(chat.alpha==1 and button.alpha==0 and tab.alpha==0 and edit.alpha==0 and bubble.shown)
    assert(chat.file=="Inter" and chat.size==15 and chat.spacing==5)
end
chat.over=true;tick();compact();assert(chat.restored)
assert(buttons[2].text.label=="Gruppe")
buttons[2]:OnClick();assert(command=="/p ")
shift=true;tick();open();assert(chat.file=="Original" and chat.spacing==0)
shift=false
chat.over=false;edit.focus=true;tick();assert(edit.alpha==1 and chat.alpha==1 and not bubble.shown)
edit.focus=false;tick();folded()
button.over=true;tick();compact()
button.over=false;other.isDocked=true;tick();folded();assert(other.alpha==0)
chat.over=true;tick();buttons[3]:OnClick();assert(selected==other)
chat.over=false;tick()
watcher:OnEvent("CHAT_MSG_WHISPER")
assert(chat.alpha==1 and other.alpha==1 and tab.alpha==0 and bubble.shown and not buttons[1].shown)
watcher:OnUpdate(10.1);folded()
combat=true;watcher:OnEvent("PLAYER_REGEN_DISABLED");folded()
chat.over=true;shift=true;tick();compact()
assert(env.ChatFrame1BottomTexture.alpha==0 and env.ChatFrame1Background.alpha==0)
edit.focus=true;tick();assert(edit.alpha==1 and not bubble.shown and tab.alpha==0)
edit.focus=false;shift=false;chat.over=false;tick();folded()
watcher:OnEvent("CHAT_MSG_PARTY")
assert(chat.alpha==1 and button.alpha==0 and tab.alpha==0)
watcher:OnUpdate(10.1);folded()
combat=false;watcher:OnEvent("PLAYER_REGEN_ENABLED");folded()
settings.quietMode=false;UI.RefreshChat();open()
assert(env.ChatFrame1BottomTexture.alpha==1 and env.ChatFrame1Background.alpha==1)
print("Forever chat: hover, input, notifications, dock, combat and restore OK")
