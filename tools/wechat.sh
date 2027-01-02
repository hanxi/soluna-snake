#!/usr/bin/env bash
set -euo pipefail
: "${RUNNER_TEMP:?set build directory}"
if [[ -z ${ENGINE:-} ]]; then source tools/deps.sh; fi
if [[ ! -f "$ENGINE/wechat/compile.sh" || ! -f "$ENGINE/canvas/compile.sh" ]]; then
    echo "WeChat requires a Soluna checkout with the Canvas and WeChat targets. Unset ENGINE to use the pinned fork." >&2
    exit 1
fi
out="$RUNNER_TEMP/wechat"
assets=$(mktemp -d "$RUNNER_TEMP/wx-assets-XXXXXX")
trap 'rm -rf -- "$assets"' EXIT
TARGET=web CANVAS_ONLY=yes bash tools/assets.sh "$assets"
mkdir -p "$out"
cp wechat/{game.js,game.json,project.config.json} "$out/"
if [[ -n ${WECHAT_APPID:-} ]]; then
    [[ "$WECHAT_APPID" =~ ^wx[0-9a-zA-Z]+$ ]] || { echo "Invalid WECHAT_APPID" >&2; exit 1; }
    sed -i "s/touristappid/$WECHAT_APPID/" "$out/project.config.json"
fi
cp LICENSE "$out/LICENSE"
cp "$ENGINE/LICENSE" "$out/LICENSE.soluna"
mkdir -p "$out/art"
mv "$assets/art/"{*.wav,LICENSE.*} "$out/art/"
cp web/lite/canvas.lua "$assets/"
source tools/canvas.sh
bash "$ENGINE/wechat/compile.sh" "$assets" "$out" "${args[@]}"
