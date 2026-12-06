#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
[[ ${1---quick} == --quick || ${1-} == --full ]] || exit 2
lua_bin=${WOW_LUA:-$(command -v luajit || command -v lua5.1 || command -v lua)}
"$lua_bin" tests/test_bootstrap.lua
"$lua_bin" tests/test_boot.lua
"$lua_bin" tests/test_aurora.lua
"$lua_bin" tests/test_blizzard_skin.lua
"$lua_bin" tests/test_forever_merchant.lua
"$lua_bin" tests/test_rotation_presets.lua
"$lua_bin" tests/test_locales.lua
"$lua_bin" tests/test_ring.lua
"$lua_bin" tests/test_beacon.lua
"$lua_bin" tests/test_omnium.lua
"$lua_bin" tests/test_campfire.lua
"$lua_bin" tests/test_xpbar.lua
"$lua_bin" tests/test_xpbar_retail.lua
"$lua_bin" tests/test_talkinghead.lua
"$lua_bin" tests/test_transmog.lua
"$lua_bin" tests/test_characters_model.lua
"$lua_bin" tests/test_display.lua
"$lua_bin" tests/test_bagbar.lua
python3 tools/package.py --check
