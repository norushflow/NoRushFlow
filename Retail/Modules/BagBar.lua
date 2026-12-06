local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
-- Hides Blizzard's bag bar (backpack button and bag slots) at the bottom right. Only alpha and the mouse
-- are touched, never Hide(): the bar belongs to Edit Mode, and bags still open with the B key and through
-- bag add-ons (Baganator, Syndicator). Switch: config.account.ui.hideBags (default hidden); the menu
-- option calls NRF.RefreshBagBar.
local uiDB = config and config.account and config.account.ui

local function hidden() return not (uiDB and uiDB.hideBags == false) end

local busy, hooked, pendingMouse
local function setMouse(frame, enabled, depth)
    if not frame then return end
    UI.Foreign(frame, function(native)
        if native.EnableMouse then native:EnableMouse(enabled) end
        if depth > 0 and native.GetChildren then
            for _, child in ipairs({native:GetChildren()}) do setMouse(child, enabled, depth - 1) end
        end
    end)
end

local function apply()
    local bar = _G.BagsBar
    if not bar then return end
    local hide = hidden()
    UI.Foreign(bar, function(native)
        busy = true
        native:SetAlpha(hide and 0 or 1)
        busy = false
        if not hooked and native.SetAlpha then
            hooked = true
            -- Edit Mode and the fade logic set the alpha again; keep it at 0 while hidden.
            hooksecurefunc(native, "SetAlpha", function(self, alpha)
                if busy or not hidden() or alpha == 0 then return end
                busy = true
                self:SetAlpha(0)
                busy = false
            end)
        end
    end)
    if InCombatLockdown() then
        pendingMouse = true
    else
        pendingMouse = false
        setMouse(bar, not hide, 2)
    end
end
NRF.RefreshBagBar = apply

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and not pendingMouse then return end
    apply()
end)
end)
