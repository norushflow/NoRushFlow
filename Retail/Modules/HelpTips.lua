local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
-- Blizzard's yellow help boxes ("You can now choose ...") have no setting of their own: with tutorials off
-- (the NoRushFlow preset does that) they stay invisible and clickless. Only drawn differently, never closed,
-- so Blizzard's own bookkeeping never runs through addon code.
local function tutorialsOff()
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local value = get and get("showTutorials")
    return UI.Public(value) and value == "0"
end

local function apply()
    local pool = HelpTip.framePool
    if not pool or not pool.EnumerateActive then return end
    local hide = tutorialsOff()
    for frame in pool:EnumerateActive() do
        UI.Foreign(frame, function(tip)
            tip:SetAlpha(hide and 0 or 1)
            for _, part in ipairs({tip, tip.CloseButton, tip.OkayButton}) do
                if part.EnableMouse then part:EnableMouse(not hide) end
            end
        end)
    end
end

function UI.CreateHelpTips()
    if UI.helpTips or not HelpTip or type(HelpTip.Show) ~= "function" then return end
    UI.helpTips = true
    hooksecurefunc(HelpTip, "Show", apply)
    apply()
end
end)
