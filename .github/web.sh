set -euo pipefail
game="$RUNNER_TEMP/game"
revision="$GITHUB_SHA-${GITHUB_RUN_ID:-local}-${GITHUB_RUN_ATTEMPT:-1}"
mkdir -p "$game/icons"
cp web/{index.html,frames.js,display.js,isolate.js,manifest.webmanifest,LICENSE} "$game/"
sed -i "s/const version=location.search/const version='?v=$revision'/" "$game/index.html"
for size in 180 192 512; do
    rsvg-convert -w "$size" -h "$size" -o "$game/icons/$size.png" web/icons/snake.svg
done

export TARGET=web
source tools/deps.sh
OUT="$RUNNER_TEMP/check" TARGET=test bash tools/extension.sh
"$RUNNER_TEMP/check/vectors"
OUT="$game" bash tools/extension.sh
# Re-link the WebGPU host with the exact exports needed by VG and libtess2.
(
    cd "$ENGINE"
    git submodule update --init --depth=1 --jobs=4
    luamake=${LUAMAKE:-"$ENGINE/bin/luamake-bin/bin/linux/luamake"}
    "$luamake" build -mode release -builddir build/host -j "${JOBS:-4}" lua
    "$luamake" -mode release -compiler emcc -builddir build/web \
        -wasm_side_module "$(realpath --relative-to=. "$game/snake.wasm")" -j "${JOBS:-4}" soluna
    cp bin/emcc/release/soluna.{js,wasm} "$game/"
)

# Never inherit old textures or online-only files from a previous build.
stage=$(mktemp -d "$RUNNER_TEMP/web-assets-XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
bash tools/assets.sh "$stage/files"
(cd "$stage/files" && zip -qr "$stage/main.zip" .)
mv "$stage/main.zip" "$game/"
bash tools/lite.sh "$stage/files"
# Publish the worker only after both renderers and optional networking are built.
sed -i "s/BUILD_REVISION/$revision/" "$game/isolate.js"
echo "$revision" > "$game/revision.txt"
node tests/pwa.mjs "$game"
