local lm = require "luamake"
lm:required_version "1.11"
local fs = require "bee.filesystem"
lm.soluna_root = fs.absolute(fs.path(lm.soluna_source or "engine"))
lm:conf {
    c = "gnu11",
    android = { sys = "android28" },
}
lm:import "3rd/soluna-net/make.lua"
lm:import "3rd/soluna-sproto/make.lua"

lm:dll "snake_net" {
    deps = { "soluna_net_src", "soluna_sproto_src" },
    sources = { "client/extension.c", lm.soluna_root / "extlua/extlua.c" },
    includes = { lm.soluna_root / "3rd/lua" },
    flags = lm.os ~= "windows" and { "-fPIC" },
    emcc = { flags = { "-pthread", "-fwasm-exceptions" } },
}
lm:default "snake_net"
