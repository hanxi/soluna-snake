local lm = require "luamake"
lm:required_version "1.11"
local fs = require "bee.filesystem"
local engine = fs.absolute(fs.path(lm.soluna_source or "engine"))
local online = lm.online == "yes"
local canvas = lm.canvas == "yes"

lm.soluna_root = engine
lm.soluna_vg_gradient = not canvas
lm:conf {
    c = "gnu11",
    android = { sys = "android28" },
    emcc = not canvas and {
        flags = { "-pthread", "-fwasm-exceptions" },
        ldflags = { "-pthread", "-fwasm-exceptions" },
    },
}
lm:import "3rd/soluna-vg/make.lua"

-- Canvas and WeChat embed VG in their single-threaded Lua host.
if canvas then
    lm:static_library "snake_vg" { deps = { "soluna_vg_src", "soluna_vg_canvas_src" } }
    lm:default "snake_vg"
    return
end

-- Exercise native and position-only tessellation without a window or GPU.
if lm.os == "linux" and lm.compiler ~= "emcc" then
    lm:exe "vectors" {
        deps = { "soluna_vg_src" },
        sources = { "tests/vectors.c", engine / "3rd/lua/onelua.c" },
        includes = { engine / "3rd/lua" },
        defines = { "MAKE_LIB", "LUA_USE_POSIX" },
    }
end

if online then
    lm:import "3rd/soluna-net/make.lua"
    lm:import "3rd/soluna-sproto/make.lua"
end

lm:dll "snake" {
    deps = { "soluna_vg_src", "soluna_vg_gradient_src", online and "soluna_net_src", online and "soluna_sproto_src" },
    defines = online and { "ONLINE" },
    sources = {
        "client/extension.c",
        engine / "extlua/extlua.c", engine / "extlua/materialapi.c",
    },
    includes = { engine / "3rd/lua", engine / "3rd", engine / "extlua" },
    flags = lm.os ~= "windows" and { "-fPIC" },
}
lm:default "snake"
