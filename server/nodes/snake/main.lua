local skynet=require "skynet"
require "skynet.manager"
local launcher=require "skyext.launcher"

local function boot()
    launcher.node()
    local players=skynet.newservice("entity_agentmgr","player")
    assert(skynet.call(players,"lua","start"))
    skynet.newservice("gateway")
end
skynet.start(function()
    local ok,err=pcall(boot)
    if not ok then
        skynet.error("snake startup failed",err)
        skynet.abort()
    else skynet.exit() end
end)
