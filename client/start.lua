local file=require "soluna.file"
local soluna=require "soluna"
local web=soluna.platform=="wasm"
local function path()
    return web and "/guest" or soluna.gamedir("PebbleSnake").."guest"
end
local function read()
    local f=io.open(path(),"rb")
    if f then
        local token=f:read(44)
        f:close()
        return token or ""
    end
end
local function save(token)
    local f=assert(io.open(path(),"wb"))
    assert(f:write(token))
    assert(f:close())
    if web then print("[Pebble] guest saved") end
end

return function(url)
    local codec=require("sproto").new(assert(file.load("snake.spb")))
    local ca=file.exist("cacert.pem") and file.load("cacert.pem")
    local account=require("client.account")(url,codec,ca,read(),save)
    function account.play(mode,role)
        return require("client.online")(url,codec,ca,account.profile.name,{
            mode=mode,role=role,guest=account.guest,account=account,
        })
    end
    return account
end
