#!/usr/bin/env bash
set -euo pipefail
dest=$1
mkdir -p "$dest/shared" "$dest/client"
cp client/{menu,appearance,globe}.lua "$dest/client/"
cp -r main.game main.lua game.lua art "$dest/"
cp shared/{rules,nickname,catalog}.lua "$dest/shared/"
if [[ -n ${SNAKE_WS:-} ]]; then
    [[ "$SNAKE_WS" =~ ^wss?://[a-zA-Z0-9.:-]+/ws/v2$ ]] || exit 1
    proto=3rd/soluna-sproto/3rd/sproto
    mkdir -p "$dest/3rd/soluna-net" "$dest/3rd/soluna-sproto"
    cp -r 3rd/soluna-net/{net,net.lua,LICENSE*} "$dest/3rd/soluna-net/"
    cp "$proto/sproto.lua" 3rd/soluna-sproto/LICENSE "$dest/3rd/soluna-sproto/"
    cp "$proto/LICENSE" "$dest/3rd/soluna-sproto/LICENSE.upstream"
    cp client/*.lua "$dest/client/"
    cp -r client/fonts "$dest/client/"
    printf '%s' "$SNAKE_WS" > "$dest/endpoint.txt"
    LUA_PATH="$proto/?.lua;;" "${LUA:-lua}" tools/schema.lua "$dest/snake.spb"
    printf '\nextlua_preload : snake_net\nextlua_entry : extlua_init\n' >> "$dest/main.game"
    if [[ ${TARGET:-linux} != web ]]; then
        cp "${CA_BUNDLE:-/etc/ssl/certs/ca-certificates.crt}" "$dest/cacert.pem"
        cp 3rd/soluna-net/3rd/lsocket/doc/LICENSE "$dest/3rd/soluna-net/LICENSE.lsocket"
        cp 3rd/soluna-net/3rd/mbedtls/LICENSE "$dest/3rd/soluna-net/LICENSE.mbedtls"
    fi
fi
