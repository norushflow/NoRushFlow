local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
-- Fixed offsets in UI points: increase DOWN for more room below minimap icons.
local RIGHT = 2
local DOWN = 40
-- Check before indexing or traversing restricted frames. Keep method lookup
-- inside pcall as well: third-party/Blizzard objects may reject access itself.
local function accessible(frame)
    if not frame then return false end
    local ok, forbidden = pcall(function()
        return frame.IsForbidden and frame:IsForbidden() or false
    end)
    return ok and not (issecretvalue and issecretvalue(forbidden)) and forbidden == false
end
local function invoke(frame, method)
    if not accessible(frame) then return false end
    return pcall(function()
        local fn = frame[method]
        if type(fn) ~= "function" then return end
        return fn(frame)
    end)
end
local function read(frame, method)
    local ok, value = invoke(frame, method)
    if ok and not (issecretvalue and issecretvalue(value)) and type(value)=="number" then return value end
end
function NRF.MinimapAnchor()
    local bottom = read(Minimap,"GetBottom")
    local mapScale = read(Minimap,"GetEffectiveScale")
    local rootScale = read(UIParent,"GetEffectiveScale")
    local width = read(UIParent,"GetWidth")
    if not bottom or not mapScale or not rootScale or rootScale<=0 or not width then return end
    return width-RIGHT, bottom*mapScale/rootScale-DOWN, rootScale
end
function NRF.PlaceAutomatic()
    if not NRF.db or (InCombatLockdown and InCombatLockdown()) then return end
    local delve=NRF.Tiefen.panel
    local settings=NRF.Tiefen.db
    if not delve or not settings or settings.position or settings.unlocked then return end
    local right,top,rootScale=NRF.MinimapAnchor()
    if not right then return end
    local factor=delve:GetEffectiveScale()/rootScale
    delve:ClearAllPoints()
    delve:SetPoint("TOPRIGHT",UIParent,"BOTTOMLEFT",right/factor,top/factor)
end
function NRF.StartLayout()
    -- Apply the requested automatic arrangement once for existing installations.
    if NRF.db.layoutVersion ~= 2 then
        NRF.db.delves.position=nil
        NRF.db.delves.unlocked=false
        NRF.db.layoutVersion=2
    end
    local frame=CreateFrame("Frame")
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_REGEN_ENABLED"}) do
        frame:RegisterEvent(event)
    end
    frame:SetScript("OnEvent",function()
        NRF.PlaceAutomatic()
        C_Timer.After(1,NRF.PlaceAutomatic)
    end)
    NRF.PlaceAutomatic()
end
end)
