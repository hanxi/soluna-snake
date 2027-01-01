#!/usr/bin/env bash
set -euo pipefail
: "${RUNNER_TEMP:?set build directory}"
if [[ -z ${ENGINE:-} ]]; then source tools/deps.sh; fi
out="$RUNNER_TEMP/wechat"
assets=$(mktemp -d "$RUNNER_TEMP/wx-assets-XXXXXX")
trap 'rm -rf -- "$assets"' EXIT
TARGET=web bash tools/assets.sh "$assets"
mkdir -p "$out"
cp wechat/{game.js,game.json,project.config.json} "$out/"
if [[ -n ${WECHAT_APPID:-} ]]; then
    [[ "$WECHAT_APPID" =~ ^wx[0-9a-zA-Z]+$ ]] || { echo "Invalid WECHAT_APPID" >&2; exit 1; }
    sed -i "s/touristappid/$WECHAT_APPID/" "$out/project.config.json"
fi
cp LICENSE "$out/LICENSE"
cp "$ENGINE/LICENSE" "$out/LICENSE.soluna"
cp -r "$assets/art" "$out/"
(cd "$out" && printf "module.exports=[" > images.js && printf '"%s", ' art/*.png >> images.js && echo "]" >> images.js)
# Share the contour renderer without importing DOM or browser scheduling code.
sed -n '/^const shadows=/,$p' web/lite/player.js | sed 's/^export function/function/' > "$out/trail.js"
echo 'module.exports=drawTrail' >> "$out/trail.js"
cp web/lite/canvas.lua "$assets/"
rm -r "$assets/art"
args=()
if [[ -n ${SNAKE_WS:-} ]]; then
    proto=3rd/soluna-sproto/3rd/sproto
    rm -r "$assets/client/fonts"
    args+=(-DONLINE "$proto"/{lsproto,sproto}.c 3rd/soluna-net/clibs/netjs/soluna_netjs.c
        --pre-js web/lite/pre.js -sEXPORTED_FUNCTIONS=_malloc,_free
        -sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE='$getWasmTableEntry')
fi
# The local copy keeps upstream-pinned CI builds independent of an unpublished fork.
target="$ENGINE/wechat"
if [[ ! -f "$target/compile.sh" ]]; then target=wechat; fi
ENGINE="$ENGINE" bash "$target/compile.sh" "$assets" "$out" web/lite/runtime.c "${args[@]}"
