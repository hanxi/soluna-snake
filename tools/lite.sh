#!/usr/bin/env bash
# Use the same Lua, sproto and WebSocket transport as the main game.
set -euo pipefail
game="$RUNNER_TEMP/game"
assets=${1:-"$RUNNER_TEMP/web-package"}
source tools/canvas.sh
for item in main.lua game.lua art shared client vg/paint.lua; do
    args+=(--embed-file "$assets/$item@/$item")
done
if [[ -n ${SNAKE_WS:-} ]]; then
    for item in endpoint.txt snake.spb 3rd; do
        args+=(--embed-file "$assets/$item@/$item")
    done
fi
bash "$ENGINE/canvas/compile.sh" "$game/lite.js" "${args[@]}" \
    --embed-file web/lite/canvas.lua@/canvas.lua -sEXPORT_ES6 -sENVIRONMENT=web
cp web/lite/player.js "$game/"
