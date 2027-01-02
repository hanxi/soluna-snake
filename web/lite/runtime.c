// A single-threaded Lua host for browsers without shared memory or WebGPU.
#include <emscripten.h>
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
#include <string.h>
#include "shape_geo.h"

int luaopen_vg(lua_State *);

static lua_State *L;

#ifdef ONLINE
int luaopen_sproto_core(lua_State *);
int luaopen_soluna_netjs(lua_State *);
#endif

EM_JS(void, draw_sprite, (const char *id, double x, double y, double k), {
    Module.canvasGame.sprite(UTF8ToString(id), x, y, k);
})
static int sprite(lua_State *s) {
    draw_sprite(luaL_checkstring(s,1),lua_tonumber(s,2),lua_tonumber(s,3),luaL_optnumber(s,4,1));
    return 0;
}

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

EM_JS(void, draw_layer, (int push, double k, double angle, double x, double y), {
    Module.canvasGame.layer(push,k,angle,x,y);
})
static int layer(lua_State *s) {
    int n=lua_gettop(s);
    if (!n) { draw_layer(0,0,0,0,0); return 0; }
    draw_layer(n,lua_tonumber(s,1),n==4 ? lua_tonumber(s,2) : 0,
               lua_tonumber(s,n-1),lua_tonumber(s,n));
    return 0;
}

EM_JS(void, draw_label, (const char *text, double x, double y, int w, int h, int size, int color, const char *align), {
    Module.canvasGame.label(UTF8ToString(text),x,y,w,h,size,color,UTF8ToString(align));
})
static int label(lua_State *s) {
    draw_label(luaL_checkstring(s,1),lua_tonumber(s,2),lua_tonumber(s,3),
        lua_tointeger(s,4),lua_tointeger(s,5),lua_tointeger(s,6),
        (int)lua_tointeger(s,7),luaL_checkstring(s,8));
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
    EM_ASM({Module.canvasGame.begin(UTF8ToString($0),$1,$2);},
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

static int gradient(lua_State *s) {
    EM_ASM({Module.canvasGame.gradient($0,$1,$2,$3,$4,$5,$6);},
        lua_toboolean(s,1),luaL_checknumber(s,2),luaL_checknumber(s,3),luaL_checknumber(s,4),
        luaL_checknumber(s,5),luaL_checknumber(s,6),luaL_checknumber(s,7));
    return 0;
}

static int stop(lua_State *s) {
    EM_ASM({Module.canvasGame.stop($0,$1);},luaL_checknumber(s,1),(int)luaL_checkinteger(s,2));
    return 0;
}

static int mesh(lua_State *s) {
    size_t len;
    const char *data=luaL_checklstring(s,1,&len);
    struct shape_geo_header h;
    luaL_argcheck(s,len>=sizeof(h),1,"missing VG header");
    memcpy(&h,data,sizeof(h));
    len-=sizeof(h);
    luaL_argcheck(s,h.version==SHAPE_GEO_VERSION && h.format==SHAPE_GEO_POSITION &&
        len%sizeof(struct shape_geo_position)==0 && len/sizeof(struct shape_geo_position)==h.count &&
        h.count%3==0,1,"invalid VG positions");
    EM_ASM({Module.canvasGame.mesh(new DataView(HEAPU8.buffer,$0,$1),$2);},
        data+sizeof(h),len,(int)luaL_checkinteger(s,2));
    return 0;
}

static int action(lua_State *s) {
    EM_ASM({Module.canvasGame.action(UTF8ToString($0),UTF8ToString($1));},
        luaL_checkstring(s,1),luaL_checkstring(s,2));
    return 0;
}

static int check(int status) {
    if (status==LUA_OK) return 1;
    EM_ASM({console.error(UTF8ToString($0));},lua_tostring(L,-1));
    lua_pop(L,1);
    return 0;
}

EMSCRIPTEN_KEEPALIVE int boot(int width,int height) {
    L=luaL_newstate();
    luaL_openlibs(L);
    luaL_requiref(L,"ext.vg",luaopen_vg,0);
    lua_pop(L,1);
#ifdef ONLINE
    luaL_requiref(L,"sproto.core",luaopen_sproto_core,0);
    luaL_requiref(L,"soluna.netjs",luaopen_soluna_netjs,0);
    lua_pop(L,2);
#endif
    static const luaL_Reg methods[]={
        {"sprite",sprite},{"layer",layer},{"label",label},{"panel",panel},
        {"begin",begin},{"mesh",mesh},{"skin",skin},{"gradient",gradient},{"stop",stop},
        {"action",action},{NULL,NULL}
    };
    luaL_newlib(L,methods);
    lua_pushnil(L);
    lua_pushcclosure(L,trail,1);
    lua_setfield(L,-2,"trail");
    lua_setglobal(L,"canvas");
    if (!check(luaL_loadfile(L,"canvas.lua"))) return 0;
    lua_pushinteger(L,width);
    lua_pushinteger(L,height);
    return check(lua_pcall(L,2,0,0));
}

EMSCRIPTEN_KEEPALIVE int event(const char *type,double x,double y,const char *str) {
    lua_getglobal(L,"callbacks");
    lua_getfield(L,-1,type);
    lua_remove(L,-2);
    lua_pushnumber(L,x);
    lua_pushnumber(L,y);
    lua_pushstring(L,str);
    return check(lua_pcall(L,3,0,0));
}
