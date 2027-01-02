#include <lua.h>
#include <lauxlib.h>
#include "../3rd/soluna-vg/register.h"
#ifdef ONLINE
#include "../3rd/soluna-net/register.h"
#include "../3rd/soluna-sproto/register.h"
#endif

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
        SOLUNA_VG_MODULE,
        SOLUNA_VG_GRADIENT_MODULE,
#ifdef ONLINE
        SOLUNA_NET_MODULES,
        SOLUNA_SPROTO_MODULE,
#endif
        {NULL,NULL}
    };
    luaL_newlib(L, modules);
    return 1;
}
