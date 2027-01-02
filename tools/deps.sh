#!/usr/bin/env bash
# Keep the client engine pin in sync with the Nightly checkout.
set -euo pipefail
: "${RUNNER_TEMP:?set a build workspace}"
source tools/fetch.sh
export ENGINE=${ENGINE:-"$RUNNER_TEMP/soluna"}
fetch_dep "$ENGINE" hanxi/soluna c1b2ef1c7651d6a16cf41ff26f07e2a2b079292b
git -C "$ENGINE" submodule update --init --depth=1 3rd/lua bin/luamake-bin 3rd/sokol bin/sokol-tools-bin
git submodule update --init --recursive 3rd/soluna-vg
