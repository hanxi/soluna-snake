#!/usr/bin/env bash
# Run from the repository root. MONGO_HOST/MONGO_PORT must point to a test DB
# when supplied. Otherwise start a disposable loopback-only MongoDB.
set -euo pipefail
: "${RUNNER_TEMP:?provide a clean build directory}"
export TMPDIR="$RUNNER_TEMP" TMP="$RUNNER_TEMP" TEMP="$RUNNER_TEMP"
runtime="$RUNNER_TEMP/snake-test"
mkdir -p "$runtime/3rd"
cp -r server shared skyext.project.lua "$runtime/"
tar --exclude=.git --exclude='example/tools' -cf - 3rd/skyext | tar -C "$runtime" -xf -
sky="$runtime/3rd/skyext"
net="$sky/skynet"
make -C "$sky/example" -j"${JOBS:-4}" skyext_build
(cd "$runtime"; sh server/schema.sh; sh server/prepare.sh; ./3rd/skyext/bin/skyext schema check)
export LUA_PATH="./?.lua;./3rd/soluna-net/?.lua;./3rd/soluna-sproto/3rd/sproto/?.lua;$net/lualib/?.lua;;"
export LUA_CPATH="$runtime/?.so;$net/luaclib/?.so;;"
cc -fPIC -shared -O2 -I"$net/3rd/lua" 3rd/soluna-net/3rd/lsocket/lsocket.c -o "$runtime/lsocket.so"
cc -fPIC -shared -O2 -I"$net/3rd/lua" 3rd/soluna-sproto/3rd/sproto/{sproto,lsproto}.c -o "$runtime/sproto.so"
lua="$sky/bin/lua"
for test in test.lua tests/{world,foraging,ranking,menu,appearance,steering,network,routes,hud,interest,combat,account_client}.lua 3rd/soluna-net/test.lua; do
    "$lua" "$test"
done

pid= mongo=
cleanup() {
    if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    if [[ -n $mongo ]]; then docker stop "$mongo" >/dev/null; fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
if [[ -z ${MONGO_PORT:-} ]]; then
    run=${RUNNER_TEMP##*/}
    run=${run#agent-}
    mongo=$(docker run -d --rm --name "codex-tmp-$run-mongo" \
        --label com.openai.codex.managed=true --label "com.openai.codex.run=$run" \
        --tmpfs /data/db --tmpfs /data/configdb -p 127.0.0.1::27017 mongo:7.0)
    MONGO_PORT=$(docker port "$mongo" 27017/tcp | cut -d: -f2)
    for attempt in {1..30}; do
        if docker exec "$mongo" mongosh --quiet --eval 'quit(db.adminCommand({ping:1}).ok ? 0 : 1)' &>/dev/null; then break; fi
        sleep .2
    done
fi
export MONGO_HOST=${MONGO_HOST:-127.0.0.1} MONGO_PORT
export MAX_PLAYERS=16 MIN_SNAKES=0 MOCK_RECHARGE=1 BIND=127.0.0.1 PORT=${PORT:-18286}
export WEB_ORIGIN=http://127.0.0.1:8000
(cd "$runtime"; exec ./3rd/skyext/bin/skynet server/config) &
pid=$!
for attempt in {1..120}; do
    kill -0 "$pid"
    if curl -s --max-time 1 -o /dev/null "http://$BIND:$PORT/"; then break; fi
    sleep .1
done
kill -0 "$pid"
check_http() {
    local expected=$1 path=$2 origin=$3 status
    status=$(curl -sS --max-time 2 -o /dev/null -w '%{http_code}' -H "Origin: $origin" "http://$BIND:$PORT$path")
    [[ $status == "$expected" ]] || { echo "$path returned HTTP $status, expected $expected" >&2; exit 1; }
}
check_http 404 / "$WEB_ORIGIN"
check_http 404 /ws/v1 "$WEB_ORIGIN"
check_http 403 /ws/v2 http://other.invalid
check_http 426 /ws/v2 "$WEB_ORIGIN"
echo 'gateway path, origin and WebSocket upgrade checks passed'
url="ws://$BIND:$PORT/ws/v2"
"$lua" tests/online.lua "$url" "$MAX_PLAYERS"
"$lua" tests/client.lua "$url"
"$lua" tests/accounts.lua "$url"
"$lua" tests/match.lua "$url"
"$lua" tests/concurrent.lua "$url" "$MAX_PLAYERS"
