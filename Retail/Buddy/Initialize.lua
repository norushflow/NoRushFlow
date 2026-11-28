local _, NRF = ...
NRF.Register("Retail", "Buddy", function(...)
local _, Buddy = ...
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
function Buddy.Initialize()
    Buddy.db.enabled = Buddy.db.enabled or {}
    Buddy.db.clock, Buddy.db.schedule = nil, nil
    Buddy.db.enabled.clock, Buddy.db.enabled.schedule = nil, nil
    Buddy.db.minimap = Buddy.db.minimap or {angle=220}
    Buddy.db.minimap.angle = tonumber(Buddy.db.minimap.angle) or 220
    Buddy.loaded = {}
    for _,module in ipairs(Buddy.modules) do
        Buddy.db[module.key] = Buddy.db[module.key] or {}
        if Buddy.db.enabled[module.key]==nil then Buddy.db.enabled[module.key]=true end
        if Buddy.db.enabled[module.key] then
            Buddy[module.loader]()
            Buddy.loaded[module.key] = true
        end
    end
    SLASH_AZEROTHBUDDY1="/ab"; SLASH_AZEROTHBUDDY2="/azerothbuddy"
    SlashCmdList.AZEROTHBUDDY=function(input)
        local command=(input or ""):match("^%s*(.-)%s*$"):lower()
        local aliases={chars=1,charaktere=1,tiefen=2,omnium=3,transmog=4,meter=5,schadensmeter=5,bars=6,leisten=6,aktionsleisten=6}
        if aliases[command] then
            local module=Buddy.modules[aliases[command]]
            if module and module.key=="bars" then Buddy.Toggle()
            else Buddy.OpenModule(module) end
        else Buddy.Toggle() end
    end
end
events:SetScript("OnEvent",function()
    Buddy.CreateMinimap()
    if Buddy.loaded.delves then Buddy.StartLayout() end
    events:UnregisterEvent("PLAYER_LOGIN")
end)
end)
