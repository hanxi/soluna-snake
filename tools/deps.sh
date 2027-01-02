#!/usr/bin/env bash
# Source from the project root. Always use the same revision as server/Dockerfile.
set -euo pipefail
: "${RUNNER_TEMP:?set a build workspace}"
source tools/fetch.sh
export ENGINE=${ENGINE:-"$RUNNER_TEMP/soluna"}
fetch_dep "$ENGINE" cloudwu/soluna dd6bd83bcd5abd321475b2fce1d5e482106445a8
git -C "$ENGINE" submodule update --init --depth=1 3rd/lua bin/luamake-bin 3rd/sokol bin/sokol-tools-bin
git submodule update --init --recursive 3rd/soluna-vg
