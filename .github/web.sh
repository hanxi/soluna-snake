set -euo pipefail
game="$RUNNER_TEMP/game"
mkdir -p "$game"
cp web/{index.html,isolate.js,soluna.js,soluna.wasm,asset.zip,LICENSE} "$game/"
sed -i "s/name + location.search/name + '?v=$GITHUB_SHA'/" "$game/index.html"
sed -i "s/const version=location.search/const version='?v=$GITHUB_SHA'/" "$game/index.html"
export TARGET=web
source tools/deps.sh
if [[ -n ${SNAKE_WS:-} ]]; then
    OUT="$game" bash tools/extension.sh
    sed -i 's/"main.zip","asset.zip"/"main.zip","asset.zip","snake_net.wasm"/;s|arguments:\[|arguments:["cpath=/?.wasm",|' "$game/index.html"
fi
bash tools/assets.sh "$RUNNER_TEMP/web-package"
(cd "$RUNNER_TEMP/web-package" && zip -qr "$game/main.zip" .)
bash tools/lite.sh
