local sky = skyext_root
luaservice = sky .. "service/?.lua;" .. sky .. "service/?/main.lua;" .. sky .. "skynet/service/?.lua;" .. game_root .. "?.lua"
lualoader = sky .. "lualib/loader.lua"
lua_path = "./?.lua;" .. game_root .. "build/lualib/?.lua;" .. sky .. "lualib/?.lua;" .. sky .. "lualib/?/init.lua;" .. sky .. "skynet/lualib/?.lua"
lua_cpath = sky .. "luaclib/?.so;" .. sky .. "skynet/luaclib/?.so"
cpath = sky .. "cservice/?.so;" .. sky .. "skynet/cservice/?.so"
