local _, NRF = ...
-- Forever bag window: the shared window (Shared/Modules/Bags.lua) in the look of the other Forever
-- windows (stone background, Blizzard frame, bronze buttons, gold headings).
NRF.Register("Forever", "UI", function(...)
local _, UI, config = ...
local Style = UI.Style
local Color = Style.Color
local de = GetLocale() == "deDE"

local tabFont
local pack, strip, managing, hovering
local savedMouse, originalAlpha, observed = {}, nil, nil
local bags = {0,1,2,3,4}
local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
if reagent and reagent > 4 then bags[#bags+1] = reagent end
local function number(v)
    if UI.Public(v) and type(v)=="number" then return v end
end

-- Keep the Edit Mode anchor in place: MultiBarRight is attached to BagsBar.
local function disableMouse(frame,depth)
    if frame.IsForbidden and frame:IsForbidden() then return end
    if frame.IsMouseEnabled and frame:IsMouseEnabled() then
        savedMouse[frame] = true
        frame:EnableMouse(false)
    end
    if depth>0 and frame.GetChildren then
        for _,child in ipairs({frame:GetChildren()}) do disableMouse(child,depth-1) end
    end
end

local function restore(bar)
    for f in pairs(savedMouse) do
        pcall(f.EnableMouse,f,true)
        savedMouse[f] = nil
    end
    local alpha = originalAlpha
    originalAlpha=nil
    if alpha then bar:SetAlpha(alpha) end
end

local function layout()
    if not pack or InCombatLockdown() then return end
    local edit = EditModeManagerFrame and EditModeManagerFrame:IsShown()
    local bar = _G.BagsBar
    if bar then
        if managing or edit then
            restore(bar)
        else
            local ok = pcall(function()
                if hooksecurefunc and observed~=bar then
                    hooksecurefunc(bar,"SetAlpha",function(self,alpha)
                        if originalAlpha and UI.Public(alpha) and alpha~=0 then self:SetAlpha(0) end
                    end)
                    observed=bar
                end
                originalAlpha = originalAlpha or bar:GetAlpha()
                disableMouse(bar,2)
                bar:SetAlpha(0)
            end)
            if not ok then restore(bar); managing=true end
        end
    end
    pack:SetShown(not edit)
    pack:SetScale(math.max(.85,math.min(1.35,UIParent:GetHeight()/1080)))
    pack:ClearAllPoints()
    pack:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-36,managing and 49 or 25)
end

local function manage()
    if InCombatLockdown() then UI.Message(UI.L["Bitte nach dem Kampf erneut versuchen."]); return end
    managing = not managing
    layout()
end

local function tint()
    local open = _G.NRFBagWindow and NRFBagWindow:IsShown()
    local c = (hovering or open or managing) and Color.gold or Color.text
    pack.label:SetTextColor(unpack(c))
    for _,line in ipairs(pack.lines) do line:SetColorTexture(unpack(c)) end
end

local function refresh()
    local total,known = 0,true
    for i,bag in ipairs(bags) do
        local size = number(C_Container.GetContainerNumSlots(bag))
        local free = number(C_Container.GetContainerNumFreeSlots(bag))
        if not size or (size>0 and not free) then known=false end
        -- Match the inventory footer, including specialized bag slots.
        total=total+(free or 0)
        if strip then
            local cell = strip.cells[i]
            local texture = "Interface\\Buttons\\Button-Backpack-Up"
            if bag>0 then
                local slot = C_Container.ContainerIDToInventoryID or ContainerIDToInventoryID
                texture = slot and GetInventoryItemTexture and GetInventoryItemTexture("player",slot(bag))
                    or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
            end
            cell.icon:SetTexture(texture)
            cell.label:SetText(size and size>0 and free and (free.."/"..size) or "–")
        end
    end
    if pack then
        pack.label:SetText(known and (total..(de and " frei" or " free")) or (BACKPACK_TOOLTIP or "Bags"))
        pack:SetWidth(pack.label:GetStringWidth()+30)
        tint()
    end
end

local function inventoryRow(win)
    strip = CreateFrame("Frame",nil,win)
    strip:SetPoint("TOPLEFT",win,"TOPLEFT",13,-82)
    strip:SetPoint("TOPRIGHT",win,"TOPRIGHT",-13,-82)
    strip:SetHeight(26)
    strip.cells={}
    for i,bag in ipairs(bags) do
        local cell = CreateFrame("Frame",nil,strip)
        cell:SetSize(68,24)
        cell:SetPoint("LEFT",strip,"LEFT",(i-1)*69,0)
        cell.icon=cell:CreateTexture(nil,"ARTWORK")
        cell.icon:SetSize(22,22)
        cell.icon:SetPoint("LEFT")
        cell.icon:SetTexCoord(.07,.93,.07,.93)
        cell.label=UI.Text(cell,12,"LEFT",nil,25,0,Color.text)
        strip.cells[i]=cell
    end
    local button=CreateFrame("Button",nil,strip)
    button:SetSize(62,24)
    button:SetPoint("RIGHT")
    UI.Text(button,12,"CENTER",nil,0,0,Color.gold):SetText(de and "Leiste" or "Bag bar")
    button:SetScript("OnClick",function() manage(); if pack then tint() end end)
    strip:SetScript("OnShow",refresh)
    strip:SetScript("OnHide",function()
        if managing then managing=false; layout() end
        if pack then tint() end
    end)
end

-- A small line drawing follows the bag glyph in the Forever prototype.
local function drawPack()
    local path={{2,9},{3,7},{5,6},{16,6},{18,7},{19,9},{19,18},{18,19},{3,19},{2,18},{2,9},
        {6,6},{6,5},{7,3},{9,2},{12,2},{14,3},{15,5},{15,6},
        {2,10},{6,12},{10.5,13},{15,12},{19,10},{10.5,13},{10.5,16}}
    pack.lines={}
    for i=2,#path do
        if i~=12 and i~=19 and i~=24 then
            local a,b=path[i-1],path[i]
            local line=pack:CreateLine(nil,"ARTWORK")
            line:SetStartPoint("TOPLEFT",pack,a[1],-a[2]-1)
            line:SetEndPoint("TOPLEFT",pack,b[1],-b[2]-1)
            line:SetThickness(1.5)
            pack.lines[#pack.lines+1]=line
        end
    end
end

function UI.StartPack()
    if pack then return true end
    if not NRF.ToggleBags or not C_Container or not C_Container.GetContainerNumFreeSlots then return false end
    pack=CreateFrame("Button","NoRushFlowForeverPack",UIParent)
    pack:Hide()
    pack:SetHeight(24)
    pack.label=UI.Text(pack,15,"RIGHT",nil,0,0,Color.text)
    drawPack()
    pack:RegisterForClicks("LeftButtonUp","RightButtonUp")
    pack:SetScript("OnClick",function(_,button)
        if button=="RightButton" then manage()
        elseif InCombatLockdown() and ToggleAllBags then ToggleAllBags()
        else NRF.ToggleBags() end
        tint()
    end)
    pack:SetScript("OnEnter",function() hovering=true; tint() end)
    pack:SetScript("OnLeave",function() hovering=false; tint() end)
    local events=CreateFrame("Frame")
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED","PLAYER_REGEN_ENABLED",
        "EDIT_MODE_LAYOUTS_UPDATED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do
        pcall(events.RegisterEvent,events,event)
    end
    events:SetScript("OnEvent",function(_,event)
        if event~="BAG_UPDATE_DELAYED" then layout() end
        refresh()
    end)
    if EditModeManagerFrame and EditModeManagerFrame.HookScript then
        EditModeManagerFrame:HookScript("OnShow",layout)
        EditModeManagerFrame:HookScript("OnHide",layout)
    end
    refresh()
    layout()
    return true
end

local HEADER = 110

NRF.CreateBagWindow(UI, config, {
    top = HEADER + 8,
    tabY = -54,
    meters = {"ForeverbuddyMeter2", "ForeverbuddyMeter1"},
    warbandName = de and "Accountbank" or "Account Bank",
    -- The key ring stays Blizzard's own frame; its button must keep working next to this window.
    keepFrame = function(frame) return frame.GetID and frame:GetID() == (KEYRING_CONTAINER or -1) end,
    window = function(win)
        Style.Window(win, HEADER)
        inventoryRow(win)
        local foot = Style.Divider(win)
        foot:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 26)
        foot:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 26)
    end,
    title = function(title, win)
        title:ClearAllPoints()
        title:SetPoint("TOP", win, "TOP", 0, -4)
    end,
    search = function(search, win)
        search:ClearAllPoints()
        search:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -27)
        search:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -27)
    end,
    -- The shown view is the disabled tab: it reads in gold instead of grey.
    tab = function(tab)
        if not (CreateFont and tab.SetDisabledFontObject) then return end
        if not tabFont then
            tabFont = CreateFont("NoRushFlowBagTabSelected")
            Style.Font(tabFont, "button", "OUTLINE", Color.gold)
        end
        tab:SetDisabledFontObject(tabFont)
    end,
    header = function(header, content)
        local line = Style.Divider(content)
        line:SetPoint("TOPLEFT", header, "BOTTOMLEFT", -2, -2)
        header.nrfLine = line
    end,
})
end)
