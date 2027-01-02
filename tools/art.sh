#!/usr/bin/env bash
# Regenerate the checked-in Path tables. No SVG parser ships with the game.
set -euo pipefail
: "${RUNNER_TEMP:?set a build directory}"
export LC_ALL=C
source tools/fetch.sh
svg="$RUNNER_TEMP/soluna-svg"
fetch_dep "$svg" hanxi/soluna-svg 6228e5477981421045047543ff97314785199b19
git -C "$svg" submodule update --init --depth=1 3rd/nanosvg
work=$(mktemp -d "$RUNNER_TEMP/paths-XXXXXX")
trap 'rm -rf -- "$work"' EXIT
"${CC:-cc}" -O2 -shared -fPIC -I"${LUA_INCLUDE:-/usr/include/lua5.4}" \
    -I"$svg/3rd/nanosvg/src" "$svg"/src/{lsvg,svgparse}.c -lm -o "$work/svg.so"
node tools/snake.cjs "$work"
node tools/roles.cjs "$work"
python3 tools/menu.py "$work"
LUA_CPATH="$work/?.so" "${LUA:-lua}" tools/paths.lua "$work"/*.svg > "$work/paths.lua"
cp "$work/paths.lua" art/paths.lua
