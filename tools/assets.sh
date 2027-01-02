#!/usr/bin/env bash
set -euo pipefail
dest=$1
mkdir -p "$dest/shared" "$dest/client" "$dest/art" "$dest/vg"
cp 3rd/soluna-vg/vg/paint.lua "$dest/vg/"
if [[ ${CANVAS_ONLY:-no} != yes ]]; then
    cp -r 3rd/soluna-vg/vg/{gradient.lua,material} "$dest/vg/"
fi
cp client/{menu,appearance,globe,vector}.lua "$dest/client/"
cp main.game main.lua game.lua "$dest/"
cp art/{paths.lua,shapes.lua,*.wav,sounds.dl,LICENSE.*} "$dest/art/"
cp "3rd/soluna-vg/LICENSE" "$dest/art/LICENSE.soluna-vg"
cp "3rd/soluna-vg/LICENSE.playground" "$dest/art/"
cp "3rd/soluna-vg/3rd/libtess2/LICENSE.txt" "$dest/art/LICENSE.libtess2"
cp shared/{rules,nickname,catalog}.lua "$dest/shared/"
if [[ -n ${SNAKE_WS:-} ]]; then
    [[ "$SNAKE_WS" =~ ^wss?://[a-zA-Z0-9.:-]+/ws/v2$ ]] || exit 1
    proto=3rd/soluna-sproto/3rd/sproto
    mkdir -p "$dest/3rd/soluna-net" "$dest/3rd/soluna-sproto"
    cp -r 3rd/soluna-net/{net,net.lua,LICENSE*} "$dest/3rd/soluna-net/"
    cp "$proto/sproto.lua" 3rd/soluna-sproto/LICENSE "$dest/3rd/soluna-sproto/"
    cp "$proto/LICENSE" "$dest/3rd/soluna-sproto/LICENSE.upstream"
    cp client/*.lua "$dest/client/"
    printf '%s' "$SNAKE_WS" > "$dest/endpoint.txt"
    LUA_PATH="$proto/?.lua;;" "${LUA:-lua}" tools/schema.lua "$dest/snake.spb"
    if [[ ${TARGET:-linux} != web ]]; then
        cp "${CA_BUNDLE:-/etc/ssl/certs/ca-certificates.crt}" "$dest/cacert.pem"
        cp 3rd/soluna-net/3rd/lsocket/doc/LICENSE "$dest/3rd/soluna-net/LICENSE.lsocket"
        cp 3rd/soluna-net/3rd/mbedtls/LICENSE "$dest/3rd/soluna-net/LICENSE.mbedtls"
    fi
fi
