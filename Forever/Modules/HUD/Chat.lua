local _, Project = ...
Project.Register("Forever", "UI", function(_, UI, config)
local settings, style = config.account.ui, UI.Style
local events, bubble, anchor, friends
local timer, hold = 0, 0
local saved, fonts, links = {}, {}, {}
local scale = 1
local controls = {"GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton",
    "ChatFrameToggleVoiceMuteButton", "ChatFrameToggleVoiceDeafenButton",
    "QuickJoinToastButton", "FriendsMicroButton"}
local messages = {"CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER", "PARTY_INVITE_REQUEST", "READY_CHECK"}

-- Only change the popup window. Keep the individual message categories
-- (online, offline, friend requests) and the chat log independent.
function Project.SetForeverToasts(enabled)
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    if not get or not set then return false end
    local wanted = enabled and "1" or "0"
    local ok, applied = pcall(function()
        local current = get("showToastWindow")
        if not current then return false end
        if current ~= wanted then set("showToastWindow",wanted) end
        return get("showToastWindow") == wanted
    end)
    if not ok or not applied then return false end
    settings.blizzardToasts = enabled
    UI.Foreign(_G.BNToastFrame,function(frame)
        if frame.SetToastsEnabled then frame:SetToastsEnabled(enabled) end
    end)
    return true
end

local function friendCount()
    if not friends then return end
    local online = 0
    if BNGetNumFriends then
        local _, n = BNGetNumFriends()
        if UI.Public(n) and type(n)=="number" then online=n end
    end
    if C_FriendList and C_FriendList.GetNumOnlineFriends and
        (not C_FriendList.IsLegacyFriendSystemEnabled or C_FriendList.IsLegacyFriendSystemEnabled()) then
        local n = C_FriendList.GetNumOnlineFriends()
        if UI.Public(n) and type(n)=="number" then online=online+n end
    end
    friends.count:SetText(tostring(online))
end

local function createFriends()
    friends = nil
    if not ToggleFriendsFrame then return end
    local b = CreateFrame("Button",nil,bubble)
    b:SetSize(48,22)
    b:SetPoint("LEFT",bubble,"LEFT",30,0)
    b.count = style.Text(b,14,style.Color.text)
    b.count:SetPoint("LEFT",b,"LEFT",23,0)
    local lines = {}
    local function stroke(x,y,dx,dy)
        local line = b:CreateLine(nil,"ARTWORK")
        line:SetStartPoint("TOPLEFT",b,x,-y)
        line:SetEndPoint("TOPLEFT",b,dx,-dy)
        line:SetThickness(1.5)
        lines[#lines+1]=line
    end
    for i=0,15 do
        local a,d=i*math.pi/8,(i+1)*math.pi/8
        stroke(10+4*math.cos(a),6+4*math.sin(a),10+4*math.cos(d),6+4*math.sin(d))
    end
    local path={{2,20},{2,17},{4,14},{7,13},{13,13},{16,14},{18,17},{18,20},{2,20}}
    for i=2,#path do stroke(path[i-1][1],path[i-1][2],path[i][1],path[i][2]) end
    local function tint(color)
        for _,line in ipairs(lines) do line:SetColorTexture(unpack(color)) end
        b.count:SetTextColor(unpack(color))
    end
    b:SetScript("OnEnter",function()
        tint(style.Color.gold)
        if GameTooltip then
            GameTooltip:SetOwner(b,"ANCHOR_TOP")
            GameTooltip:SetText(FRIENDS or Project.Inline("Freunde","Friends"))
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave",function()
        tint(style.Color.text)
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick",function() ToggleFriendsFrame(FRIEND_TAB_FRIENDS) end)
    tint(style.Color.text)
    friends=b
    friendCount()
end

-- A mouse-transparent marker at the existing dock. No duplicate chat log,
-- filters, saved chat settings or changes to native input and link handlers.
local function create(f)
    if anchor == f and bubble then return end
    if bubble then bubble:Hide() end
    links = {}
    anchor = f
    scale = math.max(.85, math.min(1.15, (UIParent:GetHeight() or 1080)/1080))
    -- Keep the message history and navigation on the same transparent surface.
    bubble = CreateFrame("Frame", nil, UIParent)
    bubble:SetSize(22,22)
    bubble:SetScale(scale)
    bubble:SetFrameStrata("HIGH")
    bubble:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 4,-5)
    bubble:EnableMouse(false)
    local function stroke(x,y,w,h)
        local line = bubble:CreateTexture(nil,"OVERLAY")
        line:SetPoint("TOPLEFT",x,-y)
        line:SetSize(w,h)
        line:SetColorTexture(unpack(style.Color.text))
    end
    stroke(1,1,18,1.5); stroke(0,2,1.5,12); stroke(18.5,2,1.5,12)
    stroke(1,14,4,1.5); stroke(8,14,11,1.5)
    for i=0,3 do stroke(4+i,17-i,1.6,1.6) end
    stroke(4,14,1.5,4); stroke(4,5,12,1.5); stroke(4,9,7,1.5)
    createFriends()
end

local function fold(f)
    if InCombatLockdown() and f.IsProtected and f:IsProtected() then return end
    local alpha = f:GetAlpha()
    if not UI.Public(alpha) or type(alpha) ~= "number" or alpha <= 0 then return end
    saved[f] = saved[f] or alpha
    f:SetAlpha(0)
end

local function restore(f)
    if not saved[f] or (InCombatLockdown() and f.IsProtected and f:IsProtected()) then return end
    if f:GetAlpha() == 0 then f:SetAlpha(saved[f]) end
    saved[f] = nil
end

local function release()
    for f in pairs(saved) do UI.Foreign(f,restore) end
end

local function near(f)
    return f:IsShown() and f:IsMouseOver(40,-44,-46,18)
end

local function docked(f)
    return f == anchor or f.isDocked or (FCF_IsDocked and FCF_IsDocked(f))
end

-- Native history keeps its links, scroll position, filters and channel colours.
-- Only change typography for docked windows, without saving a Blizzard font size.
local function format(chat)
    if fonts[chat] or not chat.GetFont or not chat.SetFont then return end
    local file,size,flags = chat:GetFont()
    if not file or not UI.Public(size) or type(size)~="number" then return end
    fonts[chat]={file,size,flags,chat.GetSpacing and chat:GetSpacing()}
    style.Font(chat,15*scale,"")
    if chat.SetSpacing then chat:SetSpacing(5*scale) end
end

local function unformat(chat)
    local old=fonts[chat]
    if not old then return end
    chat:SetFont(old[1],old[2],old[3])
    if old[4] and chat.SetSpacing then chat:SetSpacing(old[4]) end
    fonts[chat]=nil
end

local function reading()
    local active=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if active and active:HasFocus() then return true,true end
    local open=near(anchor)
    for i=1,NUM_CHAT_WINDOWS or 10 do
        local key="ChatFrame"..i
        local chat,edit=_G[key],_G[key.."EditBox"]
        if edit and edit:HasFocus() then return true,true end
        if chat and docked(chat) and (near(chat) or (_G[key.."Tab"] and near(_G[key.."Tab"]))) then open=true end
    end
    for _,name in ipairs(controls) do
        local ok,over=UI.Foreign(_G[name],near)
        if ok and over then open=true end
    end
    return open,false
end

local function useLink(b)
    if b.chat then
        if FCF_SelectDockFrame then FCF_SelectDockFrame(b.chat)
        elseif b.tab and b.tab.Click then b.tab:Click("LeftButton") end
    elseif ChatFrame_OpenChat then
        local raid=IsInRaid and IsInRaid()
        local instance=LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        ChatFrame_OpenChat(instance and "/i " or raid and "/raid " or "/p ")
    end
    UI.RefreshChat()
end

-- Small text controls below the history. Use the actual localized tab names.
local function navigation()
    local x,n=friends and 84 or 32,0
    local limit=anchor:GetWidth()/scale
    local function add(label,chat,tab)
        if not UI.Public(label) or type(label)~="string" or label=="" then return end
        local b=links[n+1]
        if not b then
            b=CreateFrame("Button",nil,bubble)
            b.text=style.Text(b,14,style.Color.gold)
            b.text:SetPoint("CENTER")
            b:SetScript("OnClick",useLink)
            b:SetScript("OnEnter",function(self) self.text:SetTextColor(unpack(style.Color.success)) end)
            b:SetScript("OnLeave",function(self) self.text:SetTextColor(unpack(style.Color.gold)) end)
            if n>0 then
                local dot=style.Text(b,14,style.Color.gold)
                dot:SetPoint("RIGHT",b,"LEFT",-6,0)
                dot:SetText("·")
            end
            links[n+1]=b
        end
        if b.label~=label then b.text:SetText(label); b.label=label end
        local width=b.text:GetStringWidth()+6
        if x+width>limit then b:Hide(); return end
        b.chat,b.tab=chat,tab
        if b.x~=x or b.width~=width then
            b.x,b.width=x,width
            b:SetSize(width,22)
            b:SetPoint("LEFT",bubble,"LEFT",x,0)
        end
        if not b:IsShown() then b:Show() end
        x,n=x+width+18,n+1
    end
    for i=1,NUM_CHAT_WINDOWS or 10 do
        local key="ChatFrame"..i
        local chat,tab=_G[key],_G[key.."Tab"]
        if chat and tab and docked(chat) then
            local name=GetChatWindowInfo and GetChatWindowInfo(i)
            if not name and tab.Text and tab.Text.GetText then name=tab.Text:GetText() end
            if not name and tab.GetText then name=tab:GetText() end
            add(name,chat,tab)
            if i==1 and IsInGroup and IsInGroup() and ChatFrame_OpenChat then
                add(GetLocale()=="deDE" and "Gruppe" or "Group")
            end
        end
    end
    for i=n+1,#links do links[i]:Hide() end
end

local pieces={"Tab","ButtonFrame","ScrollBar","ScrollToBottomButton","Background","ResizeButton",
    "TopLeftTexture","TopRightTexture","BottomLeftTexture","BottomRightTexture",
    "TopTexture","BottomTexture","LeftTexture","RightTexture"}
local function reset()
    release()
    for chat in pairs(fonts) do UI.Foreign(chat,unformat) end
    if bubble then bubble:Hide() end
end

local function apply(f)
    create(f)
    local open,typing=reading()
    if open and not typing and not InCombatLockdown() and IsShiftKeyDown and IsShiftKeyDown() then return reset() end
    local visible=open or hold>0
    bubble:SetShown(not typing)
    if open and not typing then navigation()
    else for _,b in ipairs(links) do b:Hide() end end
    for _,name in ipairs(controls) do UI.Foreign(_G[name],fold) end
    for i=1,NUM_CHAT_WINDOWS or 10 do
        local key="ChatFrame"..i
        local chat=_G[key]
        if chat and docked(chat) then
            UI.Foreign(chat,format)
            if visible then
                local hidden=saved[chat]
                UI.Foreign(chat,restore)
                if hidden and open and chat.ResetAllFadeTimes then chat:ResetAllFadeTimes() end
            else
                UI.Foreign(chat,fold)
            end
            for _,suffix in ipairs(pieces) do UI.Foreign(_G[key..suffix],fold) end
            UI.Foreign(chat.ScrollBar,fold)
            UI.Foreign(chat.ScrollToBottomButton,fold)
            local edit=_G[key.."EditBox"]
            if edit then UI.Foreign(edit,edit:HasFocus() and restore or fold) end
        elseif chat and fonts[chat] then
            UI.Foreign(chat,unformat)
            UI.Foreign(chat,restore)
            UI.Foreign(chat.ScrollBar,restore)
            UI.Foreign(chat.ScrollToBottomButton,restore)
            for _,suffix in ipairs(pieces) do UI.Foreign(_G[key..suffix],restore) end
            UI.Foreign(_G[key.."EditBox"],restore)
        end
    end
end

function UI.RefreshChat()
    if settings.quietMode ~= false
        and not (EditModeManagerFrame and EditModeManagerFrame:IsShown())
        and UI.Foreign(_G.ChatFrame1,apply) then return end
    reset()
end

function UI.RevealChat()
    hold = 10
    UI.RefreshChat()
end

function UI.StartChat()
    if events then return end
    Project.SetForeverToasts(settings.blizzardToasts == true)
    events = CreateFrame("Frame")
    local social = {FRIENDLIST_UPDATE=true, BN_FRIEND_INFO_CHANGED=true, BN_FRIEND_ACCOUNT_ONLINE=true,
        BN_FRIEND_ACCOUNT_OFFLINE=true, BN_CONNECTED=true, BN_DISCONNECTED=true, PLAYER_ENTERING_WORLD=true}
    for event in pairs(social) do pcall(events.RegisterEvent, events, event) end
    for _, event in ipairs(messages) do pcall(events.RegisterEvent, events, event) end
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent",function(_,event)
        if social[event] then friendCount(); return end
        if event ~= "PLAYER_REGEN_DISABLED" and event ~= "PLAYER_REGEN_ENABLED" then hold = 10 end
        UI.RefreshChat()
    end)
    events:SetScript("OnUpdate",function(_,dt)
        hold = math.max(0,hold-dt)
        timer = timer + dt
        if timer < .04 then return end
        timer = 0
        UI.RefreshChat()
    end)
    UI.RefreshChat()
end
end)
