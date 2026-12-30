set -euo pipefail
out="$RUNNER_TEMP/dist"
mkdir -p "$out"
"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify "$APK"
for file in main.game main.lua game.lua; do
    unzip -p "$APK" "$file" | cmp - "$file"
done
cp "$APK" "$out/soluna-snake-android.apk"

bash .github/web.sh
(cd "$RUNNER_TEMP/game" && zip -qr "$out/soluna-snake-web.zip" .)
mkdir "$RUNNER_TEMP/desktop"
cp "$RUNNER_TEMP/game/main.zip" LICENSE "$RUNNER_TEMP/desktop/"
cp engine/LICENSE "$RUNNER_TEMP/desktop/LICENSE.soluna"
cd "$RUNNER_TEMP"
gh release view nightly -R cloudwu/soluna --json assets --jq '.assets[] | select(.name | test("^soluna-(windows|linux|macos)-")) | [.digest[7:],.name] | join("  ")' > engine.sha256
gh release download nightly -R cloudwu/soluna -p 'soluna-*-amd64*' -p 'soluna-macos-arm64'
sha256sum -c engine.sha256
for platform in windows-amd64 macos-arm64 linux-amd64; do
    dir="soluna-snake-$platform"
    cp -r desktop "$dir"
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
for archive in *.zip; do unzip -tq "$archive"; done
sha256sum *.zip *.apk > SHA256SUMS
