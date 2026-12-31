local f=assert(io.open("shared/snake.sproto"))
local schema=f:read("a")
f:close()
return require("sproto").parse(schema)
