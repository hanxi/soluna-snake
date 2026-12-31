#!/usr/bin/env bash
set -euo pipefail
: "${ENGINE:?Soluna checkout}" "${SKYNET:?Skynet checkout}" "${OUT:?output directory}"
mkdir -p "$OUT"
net=3rd/soluna-net/clibs
proto="$SKYNET/lualib-src/sproto"
sources=(client/extension.c "$ENGINE/extlua/extlua.c" "$proto"/{lsproto,sproto}.c)
flags=(-O2 -fPIC -I"$ENGINE/3rd/lua")
libs=()
case "${TARGET:-linux}" in
web)
    flags+=(-pthread -fwasm-exceptions -sSIDE_MODULE=1 -Dstrcmp=sproto_strcmp)
    sources+=("$net/netjs/soluna_netjs.c" 3rd/soluna-sproto/web.c)
    ext=wasm
    CC=emcc
    ;;
*)
    : "${LSOCKET:?lsocket checkout}" "${MBEDTLS:?mbedtls checkout}"
    sources+=("$LSOCKET/lsocket.c" "$net/tls/tls.c" "$MBEDTLS"/library/*.c)
    flags+=(-shared -I"$MBEDTLS/include" -I"$LSOCKET")
    ext=so
    case "${TARGET:-linux}" in
    windows)
        flags+=(-I"$net/mingw" -D_WIN32_WINNT=0x0502 -static-libgcc)
        sources+=("$LSOCKET/win_compat.c")
        libs+=(-lbcrypt -lws2_32 -liphlpapi)
        ext=dll ;;
    macos) libs+=(-lm); ext=dylib ;;
    android) libs+=(-llog) ;;
    linux) libs+=(-lm) ;;
    *) exit 2 ;;
    esac
esac
"${CC:-cc}" "${flags[@]}" "${sources[@]}" "${libs[@]}" -o "$OUT/snake_net.$ext"
