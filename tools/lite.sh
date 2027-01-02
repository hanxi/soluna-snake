#!/usr/bin/env bash
# Use the same Lua, sproto and WebSocket transport as the main game.
set -euo pipefail
game="$RUNNER_TEMP/game"
lua="$ENGINE/3rd/lua"
proto=3rd/soluna-sproto/3rd/sproto
assets=${1:-"$RUNNER_TEMP/web-package"}
source tools/canvas.sh
for item in main.lua game.lua art shared client; do
    args+=(--embed-file "$assets/$item@/$item")
done
if [[ -n ${SNAKE_WS:-} ]]; then
    args+=(-DONLINE "$proto"/{lsproto,sproto}.c 3rd/soluna-net/clibs/netjs/soluna_netjs.c)
    for item in endpoint.txt snake.spb 3rd; do
        args+=(--embed-file "$assets/$item@/$item")
    done
fi
emcc -O2 -DMAKE_LIB -I"$lua" "$lua/onelua.c" web/lite/runtime.c "${args[@]}" \
    --pre-js web/lite/pre.js --embed-file web/lite/canvas.lua@/canvas.lua \
    --exclude-file '*/fonts/*' --exclude-file '*/gradient.lua' \
    -sMODULARIZE -sEXPORT_ES6 -sENVIRONMENT=web -sALLOW_MEMORY_GROWTH \
    -sEXPORTED_FUNCTIONS=_malloc,_free -sEXPORTED_RUNTIME_METHODS=FS,ccall \
    -sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE='$getWasmTableEntry' -o "$game/lite.js"
cp web/lite/player.js "$game/"
sed -n '/^\* Copyright (C) 1994-.*Lua.org/,/^\*.*\*\//p' "$lua/lua.h" > "$game/LICENSE.lua"
