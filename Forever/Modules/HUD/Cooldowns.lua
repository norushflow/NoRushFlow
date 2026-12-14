local _, Project = ...
Project.Register("Forever", "UI", function(_, UI)
local db = UI.GetCharacterSettings()
local function tr(de,en) return GetLocale()=="deDE" and de or Project.Inline(de,en) end
local function mode() return db.cooldownMode or "off" end
local names = {"EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer"}
local sizes, offsets = {40,30,24,22}, {0,46,84,86}
local labels = {tr("Kern","Core"), tr("Hilfe","Utility"), tr("Effekte","Effects"),
    tr("Laufzeiten","Timers"),tr("Weitere","More")}
local snapshots, hooked, pickers = {}, {}, {}
local current, queued, busy, watcher, state
local cvar = "cooldownViewerEnabled"
local function enabled()
    return (C_CVar and C_CVar.GetCVar or GetCVar)(cvar)
end
local function enable(value)
    (C_CVar and C_CVar.SetCVar or SetCVar)(cvar,value)
end

-- Never call the viewer layout/data methods, edit its Lua fields, or assign
-- cooldown IDs. Those paths populate the native item pool in the caller's
-- execution context. Plan and save temporary geometry outside combat.
local function same(a,b)
    return a and a[1] and b[1] and a[1]==b[1] and a[2]==b[2] and a[3]==b[3]
        and math.abs(a[4]-b[4])<.01 and math.abs(a[5]-b[5])<.01
end
local function place(frame,point)
    local clear = frame.ClearAllPointsBase or frame.ClearAllPoints
    local put = frame.SetPointBase or frame.SetPoint
    clear(frame)
    if point[1] then put(frame,unpack(point)) end
end
local function move(frame,point,scale)
    local before = {frame:GetPoint(1)}
    local s = snapshots[frame]
    if not s then
        s = {before=before,scale=frame:GetScale()}
        snapshots[frame] = s
    else
        if not same(s.after,before) then s.before = before end
        if s.applied and frame:GetScale()~=s.applied then s.scale = frame:GetScale() end
    end
    if scale and frame:GetScale()~=scale then
        frame:SetScale(scale)
        s.applied = frame:GetScale()
    end
    if not same(point,before) then place(frame,point) end
    s.after = {frame:GetPoint(1)}
end
local function restore(frame,s)
    if frame:IsForbidden() then return end
    if s.applied and frame:GetScale()==s.applied then frame:SetScale(s.scale) end
    if not s.after or same(s.after,{frame:GetPoint(1)}) then place(frame,s.before) end
end
local function release(keepEnabled)
    if UI.cooldownFrames and UI.WakeCooldowns then UI.WakeCooldowns() end
    if UI.SetCooldownBarOpacity then UI.SetCooldownBarOpacity(false) end
    UI.cooldownFrames = nil
    for frame,s in pairs(snapshots) do
        pcall(restore, frame,s)
        snapshots[frame] = nil
    end
    if not keepEnabled and db.cooldownPrevious then
        if enabled()=="1" then enable(db.cooldownPrevious) end
        db.cooldownPrevious = nil
    end
end

local function ready(frame)
    return frame and not frame:IsForbidden() and frame:GetNumPoints()==1 and frame:GetPoint(1)
end
local function dock()
    -- Both auxiliary rows are snapped to the main row in the Forever preset.
    -- Do not take over a custom layout, an action bar replacement or a vehicle.
    if not UI.NativeActionBars() or not ready(MainActionBar) or not MultiBarBottomLeft or not MultiBarBottomRight then return end
    for _,bar in ipairs({MultiBarBottomLeft,MultiBarBottomRight}) do
        if not ready(bar) or select(2,bar:GetPoint(1)) ~= MainActionBar then return end
    end
    local scale = MainActionBar:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local w,h = MainActionBar:GetWidth()*scale, MainActionBar:GetHeight()*scale
    -- Anchor to UIParent, never make the chat window part of a protected
    -- action bar's anchor chain. ChatFrame1 retains its bounds when folded.
    local left,top = 32,230
    local chat = _G.ChatFrame1
    if chat and not chat:IsForbidden() then
        local factor = chat:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local x,y = chat:GetLeft(),chat:GetTop()
        if UI.Public(x) and UI.Public(y) and x and y then
            left,top = math.max(26, x*factor),y*factor
        end
    end
    local function height(bar)
        return bar:GetHeight()*bar:GetEffectiveScale()/UIParent:GetEffectiveScale()
    end
    -- Leave room above the chat tabs, and for the pager on the left.
    local bottom = top+30+height(MultiBarBottomRight)+4
    if w<1 or h<1 or w>410 or h>58 or left+w>UIParent:GetWidth()-12
        or bottom+h+4+height(MultiBarBottomLeft)>UIParent:GetHeight()-12 then return end
    return left/scale,bottom/scale
end

-- Only use public, static IDs and category metadata. The native widgets
-- continue to own auras, alerts, charges, targets, tooltips and countdowns.
local function public(value)
    assert(UI.Public(value), "restricted viewer data")
    return value
end
local function collect()
    local manager = public(CooldownViewerSettings.layoutManager)
    local profile = manager and public(manager.activeLayoutID)
    local catalog = {profile=tostring(UI.GetSpecialization() or 0).."/"..tostring(profile or "default")}
    for lane,name in ipairs(names) do
        local viewer = _G[name]
        if not viewer or viewer:IsForbidden() then return end
        local row = {}
        catalog[lane] = row
        if public(viewer:IsShown()) then
            for _,frame in ipairs({viewer:GetChildren()}) do
                if not frame:IsForbidden() then
                    local index = public(frame.layoutIndex)
                    local id = index and public(frame.cooldownID)
                    if type(id)=="number" and type(index)=="number" then
                        if frame:IsProtected() or frame:GetNumPoints()>1 then return end
                        local info = public(C_CooldownViewer.GetCooldownViewerCooldownInfo(id))
                        if not info then return end
                        local alerts = public(frame.alertsByEvent)
                        row[#row+1] = {id=id, index=index, info=info, frame=frame,
                            alert=type(alerts)=="table" and public(next(alerts))~=nil}
                    end
                end
            end
            table.sort(row,function(a,b) return a.index<b.index end)
        end
    end
    return catalog
end

-- GridLayout can anchor its children again during a full aura update.
-- Keep the row itself at the HUD too. An explicit Blizzard Edit Mode
-- position takes precedence and is never written to the saved layout.
local function rowAnchor(i,used)
    local viewer = _G[names[i]]
    local bar = i==4
    local point = bar and "TOPLEFT" or "TOP"
    local info = viewer.systemInfo
    if info and info.isInDefaultPosition==false then
        return viewer,point,0,0
    end
    local relative,dx,dy = bar and "TOPRIGHT" or "TOP",bar and 20 or 0,offsets[i]
    if ready(viewer) and not viewer:IsProtected() then
        local scale = viewer:GetEffectiveScale()/UIParent:GetEffectiveScale()
        move(viewer,{point,UI.combatAnchor,relative,dx/scale,-dy/scale})
        used[viewer]=true
    end
    return UI.combatAnchor,relative,dx,dy
end

local function arrange(catalog,plan,x,y)
    local visible, used = {}, {[MainActionBar]=true}
    local previous = UI.cooldownFrames or {}
    local changed = false
    for i=1,4 do
        local anchor,relative,left,top = rowAnchor(i,used)
        local n = #plan[i]
        local size = sizes[i]
        if i<4 and n>0 then size = math.min(size,268/n-4) end
        for j,item in ipairs(plan[i]) do
            local f = item.frame
            local factor = size / f:GetHeight()
            local scale = factor*UIParent:GetEffectiveScale()/f:GetParent():GetEffectiveScale()
            local point,dx,dy = "TOP",left+(j-(n+1)/2)*(size+4),top
            if i==4 then point,dx,dy = "TOPLEFT",left,top+(j-1)*30 end
            move(f,{point,anchor,relative,dx/factor,-dy/factor},scale)
            visible[#visible+1],used[f] = f,true
            if previous[#visible]~=f then changed=true end
        end
    end
    -- Keep overflow outside the viewport. Never hide/reparent a native item
    -- or leave transparent tooltip targets over the world.
    for _,row in ipairs(catalog) do
        for _,entry in ipairs(row) do
            local f = entry.frame
            if not used[f] then
                move(f,{"BOTTOM",UIParent,"TOP",0,100})
                used[f] = true
            end
        end
    end
    for frame,s in pairs(snapshots) do
        if not used[frame] then
            restore(frame,s)
            snapshots[frame] = nil
        end
    end
    move(MainActionBar,{"BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y})
    if (changed or #previous~=#visible) and UI.WakeCooldowns then UI.WakeCooldowns() end
    UI.cooldownFrames = visible
    if UI.SetCooldownBarOpacity then UI.SetCooldownBarOpacity(true) end
end

-- Native grids can snap back above the clock on a pull. Replay only the
-- last known points of unprotected viewers and still-assigned icons.
-- Never run collect/arrange or move the action bars during lockdown.
local function pin(frame, id)
    local s = snapshots[frame]
    if not s or not s.after or frame:IsForbidden() or frame:IsProtected() then return end
    if id then
        local assigned = frame.cooldownID
        if not UI.Public(assigned) or assigned ~= id then return end
    end
    if frame:GetNumPoints() ~= 1 then return end
    local point = {frame:GetPoint(1)}
    for i=1,5 do if not UI.Public(point[i]) then return end end
    if same(s.after,point) then return end
    if pcall(place,frame,s.after) then
        s.before = point
    elseif frame:GetNumPoints()==0 then
        place(frame,point)
    end
end
local function editorOpen()
    return (EditModeManagerFrame and EditModeManagerFrame:IsShown())
        or (CooldownViewerSettings and CooldownViewerSettings:IsShown())
end
local function pinViewer(viewer)
    if busy or not UI.cooldownFrames or not snapshots[viewer] or editorOpen() then return end
    busy = true
    pcall(pin,viewer)
    busy = false
end
local function pinRows()
    if busy or not UI.cooldownFrames or not current or editorOpen() then return end
    busy = true
    for i,name in ipairs(names) do
        pcall(pin,_G[name])
        for _,item in ipairs(current[i]) do pcall(pin,item.frame,item.id) end
    end
    busy = false
end
local function update()
    if mode()=="off" then
        current = nil
        release()
        return tr("Aktionsleisten","Action bars")
    end
    if editorOpen() then release(true); return tr("Bearbeitung","Editing") end
    if (UI.cooldownFrames or db.cooldownPrevious) and enabled()=="0" then
        -- The player turned the manager off in Blizzard's options.
        db.cooldownMode, current = nil,nil
        release()
        return tr("Aktionsleisten","Action bars")
    end
    if not C_CooldownViewer or not C_CooldownViewer.IsCooldownViewerAvailable()
        or not CooldownViewerSettings then
        current = nil
        release()
        return tr("Manager nicht verfügbar","Manager unavailable")
    end
    local x,y = dock()
    if not x then
        current = nil
        release()
        return tr("NoRushFlow-Leisten oder Platz fehlen","Requires NoRushFlow bars and space")
    end
    local value = enabled()
    assert(value=="1" or value=="0")
    if value=="0" then
        -- Let Blizzard finish creating the rows on its own event cycle.
        db.cooldownPrevious = "0"
        enable("1")
        assert(enabled()=="1")
        return tr("Lädt","Loading"),true
    end
    local catalog = collect()
    if not catalog then
        release(true)
        current = nil
        return tr("Manager nicht bereit","Manager not ready")
    end
    local plan = UI.CooldownPlan(catalog,mode(),current)
    current = plan
    if #plan[1]+#plan[2]==0 then
        release(true)
        return tr("Keine sichtbaren Fähigkeiten","No visible abilities")
    end
    if #plan[1]>13 or #plan[2]>13 or #plan[3]>13 or #plan[4]*30+offsets[4]>UI.combatAnchor:GetTop()-36 then
        release(true)
        return tr("Belegung zu groß für die Kampfmitte","Layout too large for the combat area")
    end
    arrange(catalog,plan,x,y)
    return mode()
end

local function summary()
    local text = state or mode()
    if text=="auto" then text=tr("Automatisch","Automatic")
    elseif text=="own" then text=tr("Eigene Belegung","My layout")
    elseif text=="off" then text=tr("Aktionsleisten","Action bars") end
    local t = {"CDM 4", text}
    if current then
        for i,label in ipairs(labels) do t[#t+1] = label.." "..#(current[i] or current.more) end
    end
    return table.concat(t," · ")
end
local function refresh()
    queued = nil
    if InCombatLockdown() or busy then return end
    busy = true
    local ok, result, again = pcall(update)
    if not ok then
        current = nil
        pcall(release,true)
        local line = UI.Public(result) and type(result)=="string" and result:match("([%w_]+%.lua:%d+)")
        result = tr("Managerfehler, Aktionsleisten aktiv","Viewer error, using action bars")
            ..(line and " · "..line or "")
        if state~=result then UI.Message(result) end
    end
    busy = false
    if again then UI.ScheduleCooldowns(); return end
    local notify = state~=result and mode()~="off" and ok
    state = result
    if notify then UI.Message(summary()) end
    for _,fn in ipairs(pickers) do fn() end
end
function UI.ScheduleCooldowns()
    if not UI.started or (mode()=="off" and not UI.cooldownFrames and not db.cooldownPrevious) then return end
    if not queued and not busy and not InCombatLockdown() then
        queued = true
        C_Timer.After(.15,refresh)
    end
end
function UI.StartCooldowns()
    if watcher or mode()=="off" then return end
    watcher = CreateFrame("Frame")
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD","PLAYER_LEVEL_UP","PLAYER_LEVEL_CHANGED",
        "SPELLS_CHANGED","PLAYER_TALENT_UPDATE","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_ROLES_ASSIGNED",
        "COOLDOWN_VIEWER_DATA_LOADED","COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED","COOLDOWN_VIEWER_TABLE_HOTFIXED",
        "UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","EDIT_MODE_LAYOUTS_UPDATED","ADDON_LOADED","CVAR_UPDATE"}) do
        pcall(watcher.RegisterEvent,watcher,event)
    end
    if EventRegistry then
        EventRegistry:RegisterCallback("CooldownViewerSettings.OnDataChanged",function() UI.ScheduleCooldowns() end,watcher)
    end
    local function onEditor()
        if mode()=="off" or InCombatLockdown() or busy then return end
        if editorOpen() then
            busy=true
            pcall(release,true)
            busy=false
        else UI.ScheduleCooldowns() end
    end
    local function watch(frame)
        if not frame or hooked[frame] then return end
        frame:HookScript("OnShow",onEditor)
        frame:HookScript("OnHide",onEditor)
        hooked[frame] = true
    end
    local function reflow()
        -- Restore geometry before the next render. Only the data scan needs
        -- to wait for the pool to settle and combat to end.
        if not UI.cooldownFrames or busy then return end
        pinRows()
        UI.ScheduleCooldowns()
    end
    local function watchEditors()
        watch(EditModeManagerFrame)
        watch(CooldownViewerSettings)
        for _,name in ipairs(names) do
            local viewer = _G[name]
            if viewer and not hooked[viewer] and not viewer:IsForbidden() then
                hooked[viewer] = true
                if type(viewer.Layout)=="function" then hooksecurefunc(viewer,"Layout",reflow) end
                -- Blizzard can move the entire viewer without laying out its children.
                if not viewer:IsProtected() then
                    hooksecurefunc(viewer, viewer.SetPointBase and "SetPointBase" or "SetPoint", pinViewer)
                end
            end
        end
        local chat = _G.ChatFrame1
        if chat and not hooked[chat] and not chat:IsForbidden() then
            hooked[chat] = true
            chat:HookScript("OnSizeChanged",UI.ScheduleCooldowns)
            chat:HookScript("OnDragStop",UI.ScheduleCooldowns)
        end
    end
    watcher:SetScript("OnEvent",function(_,event,name)
        if event=="PLAYER_REGEN_DISABLED" then pinRows(); return end
        if event=="PLAYER_REGEN_ENABLED" then pinRows() end
        if event=="CVAR_UPDATE" and (name~=cvar or not UI.cooldownFrames) then return end
        if event=="ADDON_LOADED" then
            if name~="Blizzard_CooldownViewer" and name~="Blizzard_EditMode" then return end
            watchEditors()
        end
        UI.ScheduleCooldowns()
    end)
    watchEditors()
    UI.ScheduleCooldowns()
end

function UI.SuspendCooldowns()
    busy = true
    release()
    busy = false
end

-- Setup explicitly selects Blizzard's action bars even if the viewer was
-- already enabled before NRF took over. Ordinary suspension still restores it.
function UI.ApplySetupCooldownMode()
    if mode()~="off" or InCombatLockdown() then return end
    local ok = pcall(function()
        local value = enabled()
        assert(UI.Public(value) and (value=="0" or value=="1"))
        if value=="1" then
            enable("0")
            value = enabled()
            assert(UI.Public(value) and value=="0")
        end
    end)
    if not ok then UI.Message(tr("Managerfehler, Aktionsleisten aktiv","Viewer error, using action bars")) end
end

local function choose(key)
    if InCombatLockdown() then return end
    db.cooldownMode = key~="off" and key or nil
    if key=="off" then
        UI.SuspendCooldowns()
        current, state = nil,nil
    elseif UI.started then
        UI.StartCooldowns()
        UI.ScheduleCooldowns()
    end
    for _,fn in ipairs(pickers) do fn() end
end

local function spellName(item)
    return (item.spell and C_Spell and C_Spell.GetSpellName(item.spell)) or ("#"..item.id)
end
local function list()
    UI.Message(summary())
    if not current then return end
    for i,label in ipairs(labels) do
        local spells = {}
        for j,item in ipairs(current[i] or current.more) do spells[j] = spellName(item) end
        if #spells>0 then UI.Message(label.." · "..table.concat(spells,", ")) end
    end
end
function UI.CooldownCommand(key)
    if key=="auto" or key=="own" or key=="off" then choose(key)
    else list() end
end

local function option(item,profile,choice)
    return function()
        if InCombatLockdown() or mode()~="auto" or not current or current.profile~=profile then return end
        db.cooldownChoices = db.cooldownChoices or {}
        local choices = db.cooldownChoices
        choices[profile] = choices[profile] or {}
        choices[profile][item.key] = choice
        UI.ScheduleCooldowns()
    end
end
local function details(button)
    if not current or not MenuUtil or not MenuUtil.CreateContextMenu then list(); return end
    local plan = current
    MenuUtil.CreateContextMenu(button,function(_,root)
        for i,label in ipairs(labels) do
            local row = plan[i] or plan.more
            local category = root:CreateButton(label.."  "..#row)
            for _,item in ipairs(row) do
                local mark = item.choice=="pin" and " + " or item.choice=="hide" and " - " or ""
                local entry = category:CreateButton(mark..spellName(item))
                if plan.mode=="auto" and not item.alert then
                    entry:CreateButton(tr("Automatisch","Automatic"),option(item,plan.profile,nil))
                    entry:CreateButton(tr("Bevorzugen","Prioritize"),option(item,plan.profile,"pin"))
                    entry:CreateButton(tr("Ausblenden","Hide"),option(item,plan.profile,"hide"))
                end
            end
        end
    end)
end
function Project.BuildForeverCooldownPicker(parent,style,width,centered)
    local picker = CreateFrame("Frame",nil,parent)
    picker:SetSize(width,80)
    picker.buttons = {}
    local title = style.Text(picker,"body")
    title:SetPoint(centered and "TOP" or "TOPLEFT",0,0)
    if centered then title:SetJustifyH("CENTER") end
    title:SetText(tr("Kampfmitte","Combat layout"))
    local function button(key,label,w,x,y)
        local b = style.Button(CreateFrame("Button",nil,picker,"UIPanelButtonTemplate"))
        picker.buttons[key] = b
        b:SetSize(w,24)
        b:SetPoint("TOPLEFT",x,y)
        b:SetText(label)
        return b
    end
    local half = (width-6)/2
    local left = button("off",tr("Aktionsleisten","Action bars"),half,0,-21)
    local right = button("auto",tr("Abklingzeiten","Cooldowns"),half,half+6,-21)
    local fill = button("fill","",half,0,-51)
    local content = button("details",tr("Belegung anzeigen","Show abilities"),half,half+6,-51)
    left:SetScript("OnClick",function()
        choose("off")
        if parent==UI.welcome then UI.ApplySetupCooldownMode() end
    end)
    right:SetScript("OnClick",function() if mode()=="off" then choose("auto") end end)
    fill:SetScript("OnClick",function() choose(mode()=="auto" and "own" or "auto") end)
    content:SetScript("OnClick",details)
    local mark = picker:CreateTexture(nil,"OVERLAY")
    mark:SetSize(28,2)
    mark:SetColorTexture(unpack(UI.Style.Color.gold))
    local function paint()
        mark:ClearAllPoints()
        mark:SetPoint("TOP",mode()=="off" and left or right,"BOTTOM",0,-1)
        fill:SetText(mode()=="own" and tr("Eigene Belegung","My layout") or tr("Automatisch","Automatic"))
        if mode()=="off" then fill:Hide(); content:Hide() else fill:Show(); content:Show() end
    end
    pickers[#pickers+1] = paint
    paint()
    return picker
end
end)
