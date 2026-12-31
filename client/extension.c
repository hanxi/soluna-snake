#include <lua.h>
#include <lauxlib.h>
#include "../3rd/soluna-sproto/register.h"

void luaapi_init(lua_State *L);
#ifdef __EMSCRIPTEN__
int luaopen_soluna_netjs(lua_State *L);
#else
int luaopen_lsocket(lua_State *L);
int luaopen_tls(lua_State *L);
#endif

#ifdef _WIN32
__declspec(dllexport)
#else
__attribute__((visibility("default")))
#endif
int extlua_init(lua_State *L) {
    luaapi_init(L);
    luaL_Reg modules[] = {
        SOLUNA_SPROTO_MODULE,
#ifdef __EMSCRIPTEN__
        {"soluna.netjs", luaopen_soluna_netjs},
#else
        {"lsocket", luaopen_lsocket},
        {"soluna.tls", luaopen_tls},
#endif
        {NULL,NULL}
    };
    luaL_newlib(L, modules);
    return 1;
}
