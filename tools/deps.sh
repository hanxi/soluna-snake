#!/usr/bin/env bash
# Source from the project root. Always use the same revision as server/Dockerfile.
set -euo pipefail
: "${RUNNER_TEMP:?set a build workspace}"
fetch_dep() {
    local path=$1 repo=$2 rev=$3
    if [[ ! -e "$path/.git" ]]; then
        git init -q "$path"
        git -C "$path" fetch -q --depth=1 "https://github.com/$repo.git" "$rev"
        git -C "$path" checkout -q --detach FETCH_HEAD
    fi
    test "$(git -C "$path" rev-parse HEAD)" = "$rev"
}
export ENGINE=${ENGINE:-"$RUNNER_TEMP/soluna"}
export SKYNET=${SKYNET:-"$RUNNER_TEMP/skynet"}
export LSOCKET=${LSOCKET:-"$RUNNER_TEMP/lsocket"}
export MBEDTLS=${MBEDTLS:-"$RUNNER_TEMP/mbedtls"}
fetch_dep "$ENGINE" cloudwu/soluna dd6bd83bcd5abd321475b2fce1d5e482106445a8
git -C "$ENGINE" submodule update --init --depth=1 3rd/lua
fetch_dep "$SKYNET" cloudwu/skynet "$(sed -n 's/^ARG SKYNET_REV=//p' server/Dockerfile)"
if [[ ${TARGET:-linux} != web ]]; then
    fetch_dep "$LSOCKET" cloudwu/lsocket 8e7752c5b06b889e2d7f91ebff769e0b2b70574d
    fetch_dep "$MBEDTLS" Mbed-TLS/mbedtls 82e69999f91126589a28b70dd75b69fbcabe2711
fi
