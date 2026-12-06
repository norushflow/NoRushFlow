local _, Project = ...
-- Screen size, aspect ratio and the supported layout sizes for the setup. Pure functions, no WoW
-- frames, so the setup windows of both clients and the tests use the same rules.
local Display = {}
Project.Display = Display

local function isSecret(value) return issecretvalue and issecretvalue(value) end

-- Width and height in physical pixels -> {width, height, aspectRatio, aspectWidth, aspectHeight}
-- (aspect reduced, e.g. 16:9), or nil for secret, non-numeric, non-integer or non-positive values.
function Display.Info(width, height)
    if isSecret(width) or isSecret(height) then return end
    if type(width) ~= "number" or type(height) ~= "number"
        or width <= 0 or height <= 0 or width % 1 ~= 0 or height % 1 ~= 0 then return end
    local divisor, remainder = width, height
    while remainder ~= 0 do
        divisor, remainder = remainder, divisor % remainder
    end
    return {
        width = width,
        height = height,
        aspectRatio = width / height,
        aspectWidth = width / divisor,
        aspectHeight = height / divisor,
    }
end

-- Layout templates exist for 3440 x 1440 ("ultrawide") and the two common 16:9 sizes only.
function Display.Kind(display)
    if not display then return nil end
    if display.width == 3440 and display.height == 1440 then return "ultrawide" end
    if (display.width == 2560 and display.height == 1440) or (display.width == 1920 and display.height == 1080) then
        return "16x9"
    end
end

function Display.IsSupported(display) return Display.Kind(display) ~= nil end

-- Reads the physical game window size through the given function (GetPhysicalScreenSize).
function Display.Read(getSize)
    if type(getSize) ~= "function" then return end
    return Display.Info(getSize())
end
