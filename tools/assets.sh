#!/usr/bin/env bash
set -euo pipefail
dest=$1
mkdir -p "$dest/shared"
cp -r main.game main.lua game.lua art "$dest/"
cp shared/rules.lua "$dest/shared/"
if [[ -n ${SNAKE_WS:-} ]]; then
    [[ "$SNAKE_WS" =~ ^wss?://[a-zA-Z0-9.:-]+/ws/v1$ ]] || exit 1
    : "${SKYNET:?Skynet checkout}"
    mkdir -p "$dest/3rd/soluna-net" "$dest/3rd/soluna-sproto"
    cp -r 3rd/soluna-net/{net,net.lua,LICENSE*} "$dest/3rd/soluna-net/"
    cp 3rd/soluna-sproto/{sproto.lua,LICENSE} "$dest/3rd/soluna-sproto/"
    mkdir -p "$dest/client"
    cp client/*.lua "$dest/client/"
    printf '%s' "$SNAKE_WS" > "$dest/endpoint.txt"
    LUA_PATH="$SKYNET/lualib/?.lua;;" "${LUA:-lua}" tools/schema.lua "$dest/snake.spb"
    printf '\nextlua_preload : snake_net\nextlua_entry : extlua_init\n' >> "$dest/main.game"
    if [[ ${TARGET:-linux} != web ]]; then
        cp "${CA_BUNDLE:-/etc/ssl/certs/ca-certificates.crt}" "$dest/cacert.pem"
    fi
fi
