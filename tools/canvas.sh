# Both Canvas targets use the same Soluna runtime and statically linked modules.
OUT="$RUNNER_TEMP/canvas" TARGET=canvas bash tools/extension.sh
args=(canvas web/lite/extension.c --pre-js web/lite/vectors.js
    -I"$ENGINE/extlua" "$RUNNER_TEMP/canvas/libsnake_vg.a")
if [[ -n ${SNAKE_WS:-} ]]; then
    proto=3rd/soluna-sproto/3rd/sproto
    args+=(-DONLINE "$proto"/{lsproto,sproto}.c 3rd/soluna-net/clibs/netjs/soluna_netjs.c
        -sEXPORTED_FUNCTIONS=_malloc,_free -sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE='$getWasmTableEntry')
fi
