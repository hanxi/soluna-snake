set -euo pipefail
project=engine/test/android/sample
export ENGINE="$PWD/engine"
source tools/deps.sh
ndk="$ANDROID_HOME/ndk/28.2.13676358"
if [[ ! -d "$ndk" ]]; then
    "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --install "ndk;28.2.13676358"
fi
llvm="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
sed -i '/<uses-feature/i\    <uses-permission android:name="android.permission.INTERNET" />' "$project/AndroidManifest.xml"
for abi in arm64-v8a x86_64; do
    arch=aarch64
    if [[ $abi == x86_64 ]]; then arch=x86_64; fi
    dir="$project/package/lib/$abi"
    OUT="$dir" TARGET=android CC="$llvm/$arch-linux-android28-clang" bash tools/extension.sh
    mv "$dir/snake_net.so" "$dir/libsnake_net.so"
done
