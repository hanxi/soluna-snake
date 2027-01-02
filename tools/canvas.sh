# Link the same single-threaded VG archive into the browser and WeChat hosts.
OUT="$RUNNER_TEMP/canvas" TARGET=canvas bash tools/extension.sh
args=(-I"$ENGINE/extlua" "$RUNNER_TEMP/canvas/libsnake_vg.a")
