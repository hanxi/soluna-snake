// A single-threaded Lua host for browsers without shared memory or WebGPU.
#include <emscripten.h>
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>

static lua_State *L;

#ifdef ONLINE
int luaopen_sproto_core(lua_State *);
int luaopen_soluna_netjs(lua_State *);
#endif

EM_JS(void, draw_sprite, (const char *id, double x, double y, double k), {
    Module.canvasGame.sprite(UTF8ToString(id), x, y, k);
})
static int sprite(lua_State *s) {
    draw_sprite(luaL_checkstring(s,1),lua_tonumber(s,2),lua_tonumber(s,3),lua_tonumber(s,4));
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

static int texture(lua_State *s) {
    const char *key=luaL_checkstring(s,1);
    if (lua_gettop(s)==1) {
        int w=EM_ASM_INT({return Module.canvasGame.images[UTF8ToString($0)].width;},key);
        int h=EM_ASM_INT({return Module.canvasGame.images[UTF8ToString($0)].height;},key);
        luaL_Buffer buf;
        char *dst=luaL_buffinitsize(s,&buf,w*h*4);
        EM_ASM({
            const c=Module.canvasGame.images[UTF8ToString($0)];
            HEAPU8.set(c.getContext('2d').getImageData(0,0,c.width,c.height).data,$1);
        },key,dst);
        luaL_pushresultsize(&buf,w*h*4);
        lua_pushinteger(s,w);
        lua_pushinteger(s,h);
        return 3;
    }
    size_t len;
    const char *rgba=luaL_checklstring(s,2,&len);
    int w=luaL_checkinteger(s,3),h=luaL_checkinteger(s,4);
    luaL_argcheck(s,len==(size_t)w*h*4,2,"invalid pixels");
    EM_ASM({
        Module.canvasGame.texture(UTF8ToString($0), HEAPU8.subarray($1,$1+$2),$3,$4);
    },key,rgba,len,w,h);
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
#ifdef ONLINE
    luaL_requiref(L,"sproto.core",luaopen_sproto_core,0);
    luaL_requiref(L,"soluna.netjs",luaopen_soluna_netjs,0);
    lua_pop(L,2);
#endif
    static const luaL_Reg methods[]={
        {"sprite",sprite},{"layer",layer},{"label",label},{"panel",panel},
        {"texture",texture},{"action",action},{NULL,NULL}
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
