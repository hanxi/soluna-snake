-- Run from the Soluna tree. MAIN_MODULE=2 only keeps symbols needed at
-- link time. Include our side module here, then let extlua load it in-game.
local lm = require "luamake"
local dir = assert(lm.snake_dir)
lm:phony "snake_wasm" { rootdir = dir, inputs = { "snake.wasm" } }
lm:source_set "soluna" {
    deps = { "snake_wasm" },
    ldflags = { "-s AUTOLOAD_DYLIBS=0", dir .. "/snake.wasm" },
}
dofile "make.lua"
