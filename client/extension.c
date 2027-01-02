#include <lua.h>
#include <lauxlib.h>
#ifdef ONLINE
#include "../3rd/soluna-net/register.h"
#include "../3rd/soluna-sproto/register.h"
#endif

int luaopen_vg(lua_State *L);
int luaopen_snake_material_gradient(lua_State *L);
void materialapi_init(lua_State *L);
void luaapi_init(lua_State *L);

#ifdef _WIN32
__declspec(dllexport)
#else
__attribute__((visibility("default")))
#endif
int extlua_init(lua_State *L) {
    luaapi_init(L);
    materialapi_init(L);
    luaL_Reg modules[] = {
        {"ext.vg",luaopen_vg},
        {"snake.material.gradient",luaopen_snake_material_gradient},
#ifdef ONLINE
        SOLUNA_NET_MODULES,
        SOLUNA_SPROTO_MODULE,
#endif
        {NULL,NULL}
    };
    luaL_newlib(L, modules);
    return 1;
}
