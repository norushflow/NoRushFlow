local _, Project = ...
Project.Register("Retail", "NRF", function(...)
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
        if NRF.db.enabled[module.key]==nil then NRF.db.enabled[module.key]=true end
        if NRF.db.enabled[module.key] then
            NRF[module.loader]()
            NRF.loaded[module.key] = true
        end
    end
    SLASH_AZEROTHBUDDY1="/ab"; SLASH_AZEROTHBUDDY2="/azerothbuddy"
    SlashCmdList.AZEROTHBUDDY=function(input)
        local command=(input or ""):match("^%s*(.-)%s*$"):lower()
        local aliases={chars=1,charaktere=1,tiefen=2,omnium=3,transmog=4,meter=5,schadensmeter=5,bars=6,leisten=6,aktionsleisten=6,ring=7,ringe=7}
        if aliases[command] then
            local module=NRF.modules[aliases[command]]
            if module and module.key=="bars" then NRF.Toggle()
            else NRF.OpenModule(module) end
        else NRF.Toggle() end
    end
end
events:SetScript("OnEvent",function()
    NRF.InitializeRotation()
    NRF.CreateMinimap()
    if NRF.loaded.delves then NRF.StartLayout() end
    events:UnregisterEvent("PLAYER_LOGIN")
end)
end)
