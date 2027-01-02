set -euo pipefail
export ENGINE=${ENGINE:-"$PWD/engine"}
project="$ENGINE/test/android/sample"
source tools/deps.sh
ndk="$ANDROID_HOME/ndk/28.2.13676358"
if [[ ! -d "$ndk" ]]; then
    "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --install "ndk;28.2.13676358"
fi
if [[ -n ${SNAKE_WS:-} ]] && ! grep -q android.permission.INTERNET "$project/AndroidManifest.xml"; then
    sed -i '/<uses-feature/i\    <uses-permission android:name="android.permission.INTERNET" />' "$project/AndroidManifest.xml"
fi
for abi in arm64-v8a x86_64; do
    arch=aarch64
    if [[ $abi == x86_64 ]]; then arch=x86_64; fi
    dir="$project/package/lib/$abi"
    OUT="$dir" TARGET=android NDK="$ndk" ARCH="$arch" bash tools/extension.sh
    mv "$dir/snake.so" "$dir/libsnake.so"
done
