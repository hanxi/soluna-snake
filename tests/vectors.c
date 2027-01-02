// Run the asset checks with the same Lua and VG sources as the game.
#include <stdio.h>
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>

int luaopen_vg(lua_State *);

int main(void) {
    lua_State *L = luaL_newstate();
    if (!L) return 1;
    luaL_openlibs(L);
    luaL_requiref(L, "ext.vg", luaopen_vg, 0);
    lua_pop(L, 1);
    int failed = luaL_dofile(L, "tests/systemfont.lua") || luaL_dofile(L, "tests/vectors.lua");
    if (failed) fprintf(stderr, "%s\n", lua_tostring(L, -1));
    lua_close(L);
    return failed;
}
