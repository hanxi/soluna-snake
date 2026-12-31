local parser=require "sprotoparser"
local f=assert(io.open("shared/snake.sproto","r"))
local bytes=parser.parse(f:read("a"))
f:close()
local out=assert(io.open(assert(arg[1]),"wb"))
assert(out:write(bytes))
assert(out:close())
