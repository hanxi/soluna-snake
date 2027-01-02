#include <emscripten.h>
#include <lua.h>
#include <lauxlib.h>
#include "../../3rd/soluna-vg/register.h"

#ifdef ONLINE
int luaopen_sproto_core(lua_State *);
int luaopen_soluna_netjs(lua_State *);
#endif

// Pass one visible centerline across the WASM boundary per snake. The
// upvalue owns the scratch buffer, which grows only for longer trails.
static int trail(lua_State *s) {
    luaL_checktype(s,1,LUA_TTABLE);
    int n=luaL_checkinteger(s,2);
    int skin=luaL_checkinteger(s,3);
    luaL_argcheck(s,n>0 && n<=lua_rawlen(s,1),2,"invalid trail length");
    size_t size=(size_t)n*3*sizeof(float);
    if (lua_rawlen(s,lua_upvalueindex(1))<size) {
        lua_newuserdatauv(s,size*2,0);
        lua_replace(s,lua_upvalueindex(1));
    }
    float *points=lua_touserdata(s,lua_upvalueindex(1));
    for (int i=0;i<n;i++) {
        lua_rawgeti(s,1,i+1);
        lua_getfield(s,-1,"x");
        lua_getfield(s,-2,"y");
        lua_getfield(s,-3,"r");
        points[3*i]=lua_tonumber(s,-3);
        points[3*i+1]=lua_tonumber(s,-2);
        points[3*i+2]=lua_tonumber(s,-1);
        lua_pop(s,4);
    }
    EM_ASM({
        Module.canvasGame.trail(HEAPF32.subarray($0>>2,($0>>2)+3*$1),$2);
    },points,n,skin);
    return 0;
}

static int panel(lua_State *s) {
    if (!lua_gettop(s)) {
        EM_ASM({Module.canvasGame.panel();});
        return 0;
    }
    int draw=EM_ASM_INT({
        return Module.canvasGame.panel($0,$1,$2,$3,$4,$5,$6);
    },lua_tonumber(s,1),lua_tonumber(s,2),lua_tonumber(s,3),lua_tonumber(s,4),
      lua_tonumber(s,5),lua_tonumber(s,6),lua_tonumber(s,7));
    lua_pushboolean(s,draw);
    return 1;
}

static int begin(lua_State *s) {
    EM_ASM({Module.vgContext=Module.canvasGame.begin(UTF8ToString($0),$1,$2);},
        luaL_checkstring(s,1),(int)luaL_checkinteger(s,2),(int)luaL_checkinteger(s,3));
    return 0;
}

static int skin(lua_State *s) {
    size_t n;
    const unsigned char *rgb=(const unsigned char *)luaL_checklstring(s,2,&n);
    luaL_argcheck(s,n==3,2,"invalid RGB");
    EM_ASM({Module.canvasGame.skin($0,$1,$2,$3);},(int)luaL_checkinteger(s,1),rgb[0],rgb[1],rgb[2]);
    return 0;
}

// Soluna passes the canvas table as the only Lua argument.
int soluna_canvas_init(lua_State *L) {
    luaL_requiref(L,"ext.vg",luaopen_vg,0);
    luaL_requiref(L,"ext.vg.canvas",luaopen_vg_canvas,0);
    lua_pop(L,2);
#ifdef ONLINE
    luaL_requiref(L,"sproto.core",luaopen_sproto_core,0);
    luaL_requiref(L,"soluna.netjs",luaopen_soluna_netjs,0);
    lua_pop(L,2);
#endif
    static const luaL_Reg methods[]={
        {"panel",panel},{"begin",begin},{"skin",skin},{NULL,NULL}
    };
    luaL_setfuncs(L,methods,0);
    lua_pushnil(L);
    lua_pushcclosure(L,trail,1);
    lua_setfield(L,1,"trail");
    return 0;
}
