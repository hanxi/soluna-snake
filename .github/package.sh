set -euo pipefail
root="$PWD"
out="$RUNNER_TEMP/dist"
mkdir -p "$out"
"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify "$APK"
files=(main.game main.lua game.lua shared/rules.lua shared/catalog.lua client/globe.lua client/vector.lua vg/paint.lua vg/gradient.lua vg/material/gradient.lua
    art/paths.lua art/shapes.lua lib/arm64-v8a/libsnake.so lib/x86_64/libsnake.so)
if [[ -n "$SNAKE_WS" ]]; then
    files+=(endpoint.txt snake.spb client/online.lua client/account.lua client/lobby.lua client/hud.lua client/systemfont.lua)
fi
for file in "${files[@]}"; do
    unzip -p "$APK" "$file" | cmp - "engine/test/android/sample/package/$file"
done
cp "$APK" "$out/soluna-snake-android.apk"

export ENGINE="$PWD/engine"
source tools/deps.sh
sudo apt-get install -y g++-mingw-w64-x86-64
TARGET=windows CC=x86_64-w64-mingw32-gcc OUT="$RUNNER_TEMP/native" bash tools/extension.sh
OUT="$RUNNER_TEMP/native" bash tools/extension.sh
python3 -m pip install --target "$RUNNER_TEMP/zig" ziglang==0.14.1
printf '%s\n' '#!/bin/sh' 'exec "$RUNNER_TEMP/zig/ziglang/zig" cc -target aarch64-macos -Wno-error=implicit-function-declaration "$@"' > "$RUNNER_TEMP/maccc"
chmod +x "$RUNNER_TEMP/maccc"
TARGET=macos CC="$RUNNER_TEMP/maccc" OUT="$RUNNER_TEMP/mac" bash tools/extension.sh
bash .github/web.sh
(cd "$RUNNER_TEMP/game" && zip -qr "$out/soluna-snake-web.zip" .)
bash tools/wechat.sh
node tests/wechat.cjs "$RUNNER_TEMP/wechat" ${SNAKE_WS:+online}
(cd "$RUNNER_TEMP" && zip -qr "$out/soluna-snake-wechat.zip" wechat)
(cd "$RUNNER_TEMP/game" && zip -q "$out/soluna-snake-wechat.zip" icons/512.png)
mkdir "$RUNNER_TEMP/desktop"
bash tools/assets.sh "$RUNNER_TEMP/native-package"
(cd "$RUNNER_TEMP/native-package" && zip -qr "$RUNNER_TEMP/desktop/main.zip" .)
cp LICENSE "$RUNNER_TEMP/desktop/"
cp engine/LICENSE "$RUNNER_TEMP/desktop/LICENSE.soluna"
cd "$RUNNER_TEMP"
gh release view nightly -R cloudwu/soluna --json assets --jq '.assets[] | select(.name | test("^soluna-(windows|linux|macos)-")) | [.digest[7:],.name] | join("  ")' > engine.sha256
gh release download nightly -R cloudwu/soluna -p 'soluna-*-amd64*' -p 'soluna-macos-arm64'
sha256sum -c engine.sha256
for platform in windows-amd64 macos-arm64 linux-amd64; do
    dir="soluna-snake-$platform"
    cp -r desktop "$dir"
    case $platform in
        windows-*) cp native/snake.dll "$dir/" ;;
        linux-*) cp native/snake.so "$dir/" ;;
        macos-*) cp mac/snake.so "$dir/snake.so" ;;
    esac
    if [[ $platform == windows-* ]]; then
        cp "soluna-$platform.exe" "$dir/Pebble.exe"
    else
        install -m755 "soluna-$platform" "$dir/soluna"
        printf '%s\n' '#!/bin/sh' 'cd "$(dirname "$0")" || exit 1' 'exec ./soluna main.zip' > "$dir/Pebble.command"
        chmod +x "$dir/Pebble.command"
    fi
    zip -qr "$out/$dir.zip" "$dir"
done
cd "$out"
python3 "$root/tests/packages.py" .
sha256sum *.zip *.apk > SHA256SUMS
