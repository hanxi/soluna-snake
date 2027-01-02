#!/usr/bin/env bash
# Keep the client engine pin in sync with the Nightly checkout.
set -euo pipefail
: "${RUNNER_TEMP:?set a build workspace}"
source tools/fetch.sh
export ENGINE=${ENGINE:-"$RUNNER_TEMP/soluna"}
fetch_dep "$ENGINE" hanxi/soluna 1a257e7e050d5839d7a2a010d6ba00c30910300e
git -C "$ENGINE" submodule update --init --depth=1 3rd/lua bin/luamake-bin 3rd/sokol bin/sokol-tools-bin
git submodule update --init --recursive 3rd/soluna-vg
