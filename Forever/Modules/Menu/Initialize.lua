local _, Project = ...
Project.Register("Forever", "NRF", function(...)
local _, NRF = ...
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
function NRF.Initialize()
    NRF.db.enabled = NRF.db.enabled or {}
    NRF.db.clock, NRF.db.schedule = nil, nil
    NRF.db.enabled.clock, NRF.db.enabled.schedule = nil, nil
    NRF.db.minimap = NRF.db.minimap or {angle=220}
    NRF.db.minimap.angle = tonumber(NRF.db.minimap.angle) or 220
    NRF.loaded = {}
    for _,module in ipairs(NRF.modules) do
        NRF.db[module.key] = NRF.db[module.key] or {}
        if NRF.db.enabled[module.key]==nil then NRF.db.enabled[module.key]=module.defaultEnabled~=false end
        if NRF.db.enabled[module.key] then
            NRF[module.loader]()
            NRF.loaded[module.key] = true
        end
    end
    SLASH_FOREVERBUDDY1="/fb"; SLASH_FOREVERBUDDY2="/foreverbuddy"
    SlashCmdList.FOREVERBUDDY=function(input)
        local command=(input or ""):match("^%s*(.-)%s*$"):lower()
        local aliases={mail=5,post=5,chars=1,charaktere=1,transmog=2,meter=3,schadensmeter=3,bars=4,leisten=4,aktionsleisten=4,consumables=6,verbrauchsgueter=6,["verbrauchsgüter"]=6}
        if aliases[command] then
            local module=NRF.modules[aliases[command]]
            if module and module.key=="bars" then NRF.Toggle()
            else NRF.OpenModule(module) end
        else NRF.Toggle() end
    end
end
events:SetScript("OnEvent",function()
    if NRF.InitializeGatherHighlight then NRF.InitializeGatherHighlight() end
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if NRF.InitializeRotation and not (isLoaded and isLoaded("BuddyRotation")) then
        NRF.InitializeRotation()
    end
    NRF.CreateMinimap()
    events:UnregisterEvent("PLAYER_LOGIN")
end)
end)
