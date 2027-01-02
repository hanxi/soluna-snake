#!/usr/bin/env bash
# The target graph, source lists and linker options live in make.lua.
set -euo pipefail
: "${ENGINE:?Soluna checkout}" "${OUT:?output directory}" "${RUNNER_TEMP:?build workspace}"
target=${TARGET:-linux}
module=snake
case "$target" in
    canvas) module=snake_vg; args=(-compiler emcc -ar emar -canvas yes) ;;
    web) args=(-compiler emcc) ;;
    android) args=(-os android -compiler clang -ndk "${NDK:?}/" -arch "${ARCH:?}") ;;
    windows) args=(-os windows -compiler gcc -cc "${CC:-x86_64-w64-mingw32-gcc}") ;;
    macos) args=(-os macos -compiler clang -cc "${CC:-clang}") ;;
    test) module=vectors; args=(-os linux -compiler gcc -cc "${CC:-gcc}") ;;
    linux) args=(-os linux -compiler gcc -cc "${CC:-gcc}") ;;
    *) echo "Unsupported target $target" >&2; exit 2 ;;
esac
luamake=${LUAMAKE:-"$ENGINE/bin/luamake-bin/bin/linux/luamake"}
online=no
if [[ $module == snake && -n ${SNAKE_WS:-} ]]; then online=yes; fi
build="$RUNNER_TEMP/snake-build/$target-${ARCH:-default}-$online"
mkdir -p "$OUT" "$build"
relative() { python3 -c 'import os,sys;print(os.path.relpath(sys.argv[1]))' "$1"; }
"$luamake" -soluna_source "$(relative "$ENGINE")" \
    -online "$online" -builddir "$(relative "$build")" \
    -bindir "$(relative "$OUT")" -j "${JOBS:-4}" "${args[@]}" "$module"
