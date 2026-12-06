-- Screen size rules of the setup: aspect ratio, supported layout sizes, secret and invalid values.
local project = {}
assert(loadfile("Shared/Modules/Display.lua"))("NoRushFlow", project)
local D = assert(project.Display)

local info = D.Info(1920, 1080)
assert(info.aspectWidth == 16 and info.aspectHeight == 9 and math.abs(info.aspectRatio - 16 / 9) < 1e-9)
info = D.Info(3440, 1440)
assert(info.aspectWidth == 43 and info.aspectHeight == 18)
assert(D.Info(0, 1080) == nil and D.Info(-1, 5) == nil and D.Info(1920.5, 1080) == nil)
assert(D.Info("1920", 1080) == nil and D.Info(nil, nil) == nil)

assert(D.Kind(D.Info(3440, 1440)) == "ultrawide")
assert(D.Kind(D.Info(2560, 1440)) == "16x9" and D.Kind(D.Info(1920, 1080)) == "16x9")
assert(D.Kind(D.Info(2560, 1080)) == nil and D.Kind(D.Info(1366, 768)) == nil and D.Kind(nil) == nil)
assert(D.IsSupported(D.Info(1920, 1080)) and not D.IsSupported(D.Info(1280, 720)) and not D.IsSupported(nil))

assert(D.Read(function() return 2560, 1440 end).width == 2560)
assert(D.Read(nil) == nil)
local secret = {}
issecretvalue = function(v) return v == secret end
assert(D.Info(secret, 1080) == nil and D.Read(function() return 1920, secret end) == nil)
issecretvalue = nil
print("test_display: ok")
