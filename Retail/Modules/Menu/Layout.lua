local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
-- Check before indexing or traversing restricted frames. Keep method lookup
-- inside pcall as well: third-party/Blizzard objects may reject access itself.
local function accessible(frame)
    if not frame then return false end
    local ok, forbidden = pcall(function()
        return frame.IsForbidden and frame:IsForbidden() or false
    end)
    return ok and not (issecretvalue and issecretvalue(forbidden)) and forbidden == false
end
-- The extra windows (delve helper, omnium) open where the quest panel does: HUD/Core.lua puts the quest
-- panel's right edge 250 + its own width from the screen's right edge, 250 below the top.
function NRF.PlaceAtQuest(panel)
    local width,questScale=338,1
    local quest=QuestFrame
    if accessible(quest) then
        local ok,w,s=pcall(function() return quest:GetWidth(),quest:GetScale() end)
        if ok and type(w)=="number" and w>0 and type(s)=="number" and s>0 then width,questScale=w,s end
    end
    local factor=panel:GetEffectiveScale()/UIParent:GetEffectiveScale()
    panel:ClearAllPoints()
    panel:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",-(250+width*questScale)/factor,-250/factor)
end
function NRF.PlaceAutomatic()
    if not NRF.db or (InCombatLockdown and InCombatLockdown()) then return end
    local delve=NRF.Tiefen.panel
    local settings=NRF.Tiefen.db
    if not delve or not settings or settings.position or settings.unlocked then return end
    NRF.PlaceAtQuest(delve)
end
function NRF.StartLayout()
    -- Apply the requested automatic arrangement once for existing installations.
    if NRF.db.layoutVersion ~= 3 then
        NRF.db.delves.position=nil
        if NRF.db.tiefen then NRF.db.tiefen.position=nil end
        NRF.db.delves.unlocked=false
        NRF.db.layoutVersion=3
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
