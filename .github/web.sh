set -euo pipefail
game="$RUNNER_TEMP/game"
mkdir -p "$game"
cp web/{index.html,frames.js,display.js,isolate.js,soluna.js,soluna.wasm,asset.zip,LICENSE} "$game/"
sed -i "s/const version=location.search/const version='?v=$GITHUB_SHA'/" "$game/index.html"
# Scope frame pacing and DPI to Soluna without patching the vendored engine.
printf '\nimport {requestFrame as requestAnimationFrame, pixelRatio as devicePixelRatio} from "./frames.js?v=%s"\n' "$GITHUB_SHA" >> "$game/soluna.js"
export TARGET=web
source tools/deps.sh
if [[ -n ${SNAKE_WS:-} ]]; then
    OUT="$game" bash tools/extension.sh
    sed -i 's/"main.zip","asset.zip"/"main.zip","asset.zip","snake_net.wasm"/;s|arguments:\[|arguments:["cpath=/?.wasm",|' "$game/index.html"
fi
bash tools/assets.sh "$RUNNER_TEMP/web-package"
(cd "$RUNNER_TEMP/web-package" && zip -qr "$game/main.zip" .)
bash tools/lite.sh
