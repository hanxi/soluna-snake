local file=require "soluna.file"
return function(url,name)
    if not pcall(require,"sproto.core") then
        local path=assert(package.searchpath("snake_net",package.cpath))
        local init=assert(package.loadlib(path,"extlua_init"))
        require("soluna.extlua").load(init)
    end
    local codec=require("sproto").new(assert(file.load("snake.spb")))
    return require("client.online")(url,codec,file.exist("cacert.pem") and file.load("cacert.pem"),name)
end
