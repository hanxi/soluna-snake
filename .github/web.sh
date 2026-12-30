set -euo pipefail
mkdir -p "$RUNNER_TEMP/game"
cp web/{index.html,isolate.js,soluna.js,soluna.wasm,asset.zip,LICENSE} "$RUNNER_TEMP/game/"
sed -i "s/name + location.search/name + '?v=$GITHUB_SHA'/" "$RUNNER_TEMP/game/index.html"
zip -q -r "$RUNNER_TEMP/game/main.zip" main.game main.lua game.lua art
