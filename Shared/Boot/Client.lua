local _, NRF = ...

-- Client detection by build number: Forever has interface 16xxx-19xxx (Classic-Era base),
-- Retail 12.0 or newer. Pure function; the globals are passed in.
local Client = {}
NRF.Client = Client

function Client.Detect(interface, mainlineProject, currentProject)
    if type(interface) ~= "number" then return nil end
    local client = math.floor(interface / 100)
    if client >= 160 and client < 200 then
        return "Forever"
    elseif interface >= 120000 and (not mainlineProject or currentProject == mainlineProject) then
        return "Retail"
    end
end
