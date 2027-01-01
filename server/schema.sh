#!/bin/sh
# Generate the runtime ORM directly with the pinned SkyExt tools (no formatter in the image).
set -eu
sky=3rd/skyext
out=server/build/lualib/game/orm
mkdir -p "$out"
export LUA_CPATH="$sky/skynet/luaclib/?.so;;"
"$sky/bin/lua" "$sky/scripts/tools/sproto_orm/sproto2lua.lua" "$out/schema_define.lua" server/schema/*.sproto "$sky/schema/entity_operations.sproto"
"$sky/bin/lua" "$sky/scripts/tools/sproto_orm/gen_schema.lua" "$out/schema.lua" "$out/schema_define.lua"
