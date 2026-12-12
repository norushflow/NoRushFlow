local _, Project = ...
Project.Register("Forever", "UI", function(_, UI)
-- Use Zygor’s public skin registry. Keep the four built-in style identities,
-- frame geometry, navigation art and profiles. Only in-memory paint changes.
local C = UI.Style.Color
local surface = {bgFile=UI.Style.WHITE, edgeFile=UI.Style.WHITE, edgeSize=1,
    insets={left=1, right=1, top=1, bottom=1}}
local fill = {bgFile=UI.Style.WHITE}
local accents = {
    MainBackdrop=surface, MainBackdropColor=C.background, MainBackdropBorderColor=C.border,
    Backdrop=surface, BackdropColor=C.inset, BackdropBorderColor=C.border,
    WindowBackdrop=surface, WindowBackdropColor=C.background, WindowBackdropBorderColor=C.border,
    WindowBottomBackdrop=surface, WindowBottomBackdropColor=C.inset, WindowBottomBackdropBorderColor=C.border,
    StepBackdrop=fill, StepBackdropColor=C.inset, StepBackdropBorderColor=C.inset,
    StepStickySeparatorColor=C.gold, SystemBarBackdropColor=C.background,
    SystemBarBackdropBorderColor=C.border, TabBackdropColor=C.inset,
    TabsBackdropActive=C.button, TabsTextColor=C.text, TabsTextColorOver=C.success,
    TabsSeparatorColor=C.border, TabsBorderColor=C.border, ScrollBarColor=C.muted,
    ProgressBarTextureColor=C.gold, ProgressBarBackdropColor=C.inset,
    ProgressBarBackdropBorderColor=C.border, ButtonHighlight=C.highlight,
    ButtonTextColor1Out=C.text, ButtonTextColor1Over=C.success,
    GuideMenuBackdrop=surface, GuideMenuBackdropColor=C.background,
    GuideMenuHeaderFooterBackground=C.button, GuideMenuHeaderFooterBorder=C.border,
    GuideMenuSectionBorder=C.border, GuideMenuGuideButtonDecorColor=C.gold,
    GuideMenuContentBackground=C.inset, GuideMenuDetailsBackground=C.background,
    GuideMenuContentBackdrop=surface, GuideMenuContentBackdropColor=C.inset,
    GuideMenuContentBackdropBorderColor=C.border, GuideMenuMenuBackground=surface,
    GuideMenuMenuBackgroundColor=C.background, GuideMenuDetailsBackdrop=surface,
    GuideMenuDetailsBackdropColor=C.background, GuideMenuDetailsBackdropBorderColor=C.border,
    WidgetsTextColor=C.text, ActiveSectionColor=C.gold,
}
local styles = {"starlight", "starlight-glass", "stealth", "stealth-glass"}
local changes, current, probe = {}, nil, nil

local function apply(z)
    local f = z.Frame
    if f and not f:IsForbidden() and not f:IsProtected() and type(f.ApplySkin) == "function" then
        pcall(f.ApplySkin, f)
    end
end

local function reset()
    for i = #changes, 1, -1 do
        local change = changes[i]
        if change.object[change.key] == change.value then change.object[change.key] = change.before end
        changes[i] = nil
    end
    current = nil
end

local function replace(object, key, value)
    changes[#changes+1] = {object=object, key=key, before=rawget(object, key), value=value}
    object[key] = value
end

function UI.GuideTheme(z, enabled)
    if InCombatLockdown() then return end
    -- A separately installed skin remains the owner of the detailed viewer.
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local separate = loaded and loaded("ZygorForeverSkin")
    local wanted = enabled and not separate and z and z.IsForever and z.Skins
    if current and current ~= wanted then
        reset()
        if z and not separate then apply(z) end
    end
    if not wanted or current or type(wanted.GetSkin) ~= "function" then return end
    local skin = wanted:GetSkin("default")
    if not skin or type(skin.GetStyle) ~= "function" then return end
    local ok = pcall(function()
        for _, name in ipairs(styles) do
            local style = skin:GetStyle(name)
            if type(style) == "table" then
                for key, value in pairs(accents) do replace(style, key, value) end
            end
        end
        if #changes == 0 then return end
        if CreateFont then
            probe = probe or CreateFont("NoRushFlowForeverGuideFont")
            UI.Style.Font(probe, 14)
            local file = probe:GetFont()
            if file then
                replace(z, "Font", file)
                replace(z, "FontBold", file)
            end
        end
        current = wanted
    end)
    if not ok then reset() end
    if current then apply(z) end
end
end)
