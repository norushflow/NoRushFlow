-- Pure boot modules: client detection and legacy import, without the WoW API.
local function load(file)
    local NRF = {}
    assert(loadfile(file))("NoRushFlow", NRF)
    return NRF
end

local Client = load("Shared/Boot/Client.lua").Client
assert(Client.Detect(16001) == "Forever" and Client.Detect(19050) == "Forever")
assert(Client.Detect(120100) == "Retail" and Client.Detect(120100, 1, 1) == "Retail")
assert(Client.Detect(120100, 1, 2) == nil, "non-mainline project is not Retail")
assert(Client.Detect(110002) == nil and Client.Detect(20504) == nil and Client.Detect(200000) == "Retail")
assert(Client.Detect(nil) == nil and Client.Detect("12") == nil)

local Legacy = load("Shared/Boot/Legacy.lua").Legacy
local previous = Legacy.Names.Retail
local function config() return { account = {}, character = {} } end

-- Copy is deep and keeps shared references and cycles.
local source = { a = { b = 1 } }
source.self = source
local copy = Legacy.Copy(source)
assert(copy ~= source and copy.a ~= source.a and copy.a.b == 1 and copy.self == copy)

-- Import never overwrites an existing table.
local section = { keep = { x = 1 } }
assert(not Legacy.Import(section, "keep", { x = 2 }) and section.keep.x == 1)
assert(Legacy.Import(section, "new", { x = 3 }) and section.new.x == 3)
assert(not Legacy.Import(section, "none", nil))

-- Data import: old names, ScreenshotUIDB fallback, welcome version bump.
local cfg = config()
Legacy.ImportData(cfg, previous, "9.9.9", {
    AzerothBuddyDB = { v = 1 }, AzerothBuddyCharDB = { c = 1 },
    ScreenshotUIDB = { s = 1 }, AzerothBuddyUICharDB = { welcomeVersion = "0.1" },
})
assert(cfg.account.buddy.v == 1 and cfg.character.buddy.c == 1)
assert(cfg.account.ui.s == 1, "UI account data falls back to ScreenshotUIDB")
assert(cfg.character.ui.welcomeVersion == "9.9.9")
local again = config()
again.account.buddy = { own = true }
Legacy.ImportData(again, previous, "1", { AzerothBuddyDB = { v = 1 } })
assert(again.account.buddy.own and not again.account.buddy.v, "existing data is kept")
local forever = config()
Legacy.ImportData(forever, Legacy.Names.Forever, "1", { ForeverbuddyDB = { f = 1 }, ForeverbuddyuiDB = { u = 1 } })
assert(forever.account.buddy.f == 1 and forever.account.ui.u == 1)

-- Rotation import: copied once per macro key, never again, store merged by class and spec.
local cfg2 = config()
local nrf = { db = {}, char = { rotations = { { key = "A" } }, rotationSerial = 2 } }
local globals = {
    BuddyRotationCharDB = { rotations = { { key = "A" }, { key = "B" } }, rotationSerial = 5 },
    BuddyRotationDB = { rotationStore = { MAGE = { serial = 3, specs = { [1] = { { key = "C" } } } } } },
}
Legacy.ImportRotation(cfg2, nrf, globals)
assert(#nrf.char.rotations == 2 and nrf.char.rotations[2].key == "B")
assert(nrf.char.rotations[2] ~= globals.BuddyRotationCharDB.rotations[2], "copied, not shared")
assert(nrf.char.rotationSerial == 5)
assert(nrf.db.rotationStore.MAGE.specs[1][1].key == "C" and nrf.db.rotationStore.MAGE.serial == 3)
assert(cfg2.character.rotationImported.A and cfg2.character.rotationImported.B)
nrf.char.rotations = { { key = "A" } }
Legacy.ImportRotation(cfg2, nrf, globals)
assert(#nrf.char.rotations == 1, "already imported keys are not copied again")

print("test_boot: ok")
