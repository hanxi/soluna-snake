#!/usr/bin/env bash
# Run from the repository root with a disposable work directory.
set -euo pipefail
: "${RUNNER_TEMP:?provide a clean build directory}"
source tools/deps.sh
export SKYNET=${SKYNET:-"$RUNNER_TEMP/skynet"}
fetch_dep "$SKYNET" cloudwu/skynet "$(sed -n 's/^ARG SKYNET_REV=//p' server/Dockerfile)"
git -C "$SKYNET" submodule update --init --recursive
make -C "$SKYNET" -j4 linux
export LUA_PATH="./?.lua;./3rd/soluna-net/?.lua;./3rd/soluna-sproto/3rd/sproto/?.lua;$SKYNET/lualib/?.lua;;"
export LUA_CPATH="$RUNNER_TEMP/?.so;$SKYNET/luaclib/?.so;;"
cc -fPIC -shared -O2 -I"$SKYNET/3rd/lua" 3rd/soluna-net/3rd/lsocket/lsocket.c -o "$RUNNER_TEMP/lsocket.so"
cc -fPIC -shared -O2 -I"$SKYNET/3rd/lua" 3rd/soluna-sproto/3rd/sproto/{sproto,lsproto}.c -o "$RUNNER_TEMP/sproto.so"
lua="$SKYNET/3rd/lua/lua"
"$lua" test.lua
"$lua" tests/world.lua
"$lua" tests/foraging.lua
"$lua" tests/ranking.lua
"$lua" tests/menu.lua
"$lua" tests/appearance.lua
"$lua" tests/steering.lua
"$lua" tests/network.lua
"$lua" 3rd/soluna-net/test.lua
runtime="$RUNNER_TEMP/runtime"
mkdir -p "$runtime"
cp -r "$SKYNET"/{skynet,lualib,service,cservice,luaclib} server shared "$runtime/"
export MAX_PLAYERS=16 BIND=127.0.0.1 PORT=${PORT:-18286}
(cd "$runtime"; sh server/prepare.sh; exec ./skynet server/config) &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true' EXIT
for attempt in {1..50}; do
    kill -0 "$pid"
    if curl -s --max-time 1 -o /dev/null "http://$BIND:$PORT/"; then break; fi
    sleep .1
done
"$lua" tests/online.lua "ws://$BIND:$PORT/ws/v2" "$MAX_PLAYERS"
"$lua" tests/client.lua "ws://$BIND:$PORT/ws/v2"
