local lm = require "luamake"
lm:required_version "1.11"
local fs = require "bee.filesystem"
local engine = fs.absolute(fs.path(lm.soluna_source or "engine"))
local online = lm.online == "yes"
local canvas = lm.canvas == "yes"

lm.soluna_root = engine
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
    lm:static_library "snake_vg" { deps = { "soluna_vg_src" } }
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

local platform = require "bee.platform"
local host = ({ windows="win32", linux="linux",
    macos=platform.Arch == "arm64" and "osx_arm64" or "osx" })[platform.os]
local shdc = engine / "bin/sokol-tools-bin/bin" / host /
    (platform.os == "windows" and "sokol-shdc.exe" or "sokol-shdc")
local lang = lm.compiler == "emcc" and "wgsl" or
    ({linux="glsl430", android="glsl310es", macos="metal_macos", windows="hlsl4"})[lm.os]
local src = lm:path "." / "client/material/gradient.glsl"
lm:runlua "gradient_shader" {
    script = engine / "clibs/soluna/shader2c.lua",
    inputs = { src, shdc },
    outputs = lm:path "." / lm.builddir / "gradient.glsl.h",
    args = { shdc, src, "$out", assert(lang) },
}

lm:dll "snake" {
    deps = { "soluna_vg_src", online and "soluna_net_src", online and "soluna_sproto_src" },
    objdeps = { "gradient_shader" },
    defines = online and { "ONLINE" },
    sources = {
        "client/extension.c", "client/material/gradient.c",
        engine / "extlua/extlua.c", engine / "extlua/materialapi.c",
    },
    includes = { engine / "3rd/lua", engine / "3rd", engine / "extlua", lm.builddir },
    flags = lm.os ~= "windows" and { "-fPIC" },
}
lm:default "snake"
