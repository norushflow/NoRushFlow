#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
[[ ${1---quick} == --quick || ${1-} == --full ]] || exit 2
lua_bin=${WOW_LUA:-$(command -v luajit || command -v lua5.1 || command -v lua)}
"$lua_bin" tests/test_bootstrap.lua
"$lua_bin" tests/test_boot.lua
"$lua_bin" tests/test_aurora.lua
"$lua_bin" tests/test_blizzard_skin.lua
"$lua_bin" tests/test_rotation_presets.lua
"$lua_bin" tests/test_locales.lua
"$lua_bin" tests/test_ring.lua
"$lua_bin" tests/test_beacon.lua
"$lua_bin" tests/test_omnium.lua
"$lua_bin" tests/test_questspot.lua
"$lua_bin" tests/test_campfire.lua
"$lua_bin" tests/test_kompakt.lua
"$lua_bin" tests/test_alerts.lua
"$lua_bin" tests/test_shape.lua
"$lua_bin" tests/test_fps_corner.lua
"$lua_bin" tests/test_xpbar.lua
"$lua_bin" tests/test_xpbar_retail.lua
"$lua_bin" tests/test_talkinghead.lua
"$lua_bin" tests/test_transmog.lua
"$lua_bin" tests/test_characters_model.lua
"$lua_bin" tests/test_display.lua
"$lua_bin" tests/test_bagbar.lua
"$lua_bin" tests/test_minimapbar.lua
"$lua_bin" tests/test_baglayout.lua
"$lua_bin" tests/test_bags_window.lua
NRF_BAGS_PRESET=1 "$lua_bin" tests/test_bags_window.lua
NRF_BAGS_FOREVER=1 "$lua_bin" tests/test_bags_window.lua
NRF_BAGS_PRESET=1 NRF_BAGS_FAIL_SKIN=1 "$lua_bin" tests/test_bags_window.lua
# GitHub's LuaJIT has no Lua 5.2 compatibility: no table.unpack without a fallback.
for test in tests/test_*.lua; do "$lua_bin" -e "table.unpack=nil" "$test" >/dev/null; done
python3 tools/package.py --check
