-- Model each platform's font lookup without depending on the build machine.
local function resolve(platform,lookup,faces)
    local loaded
    local modules={
        soluna={platform=platform},
        ["soluna.font.system"]={ttfdata=lookup},
        ["soluna.font"]={
            import=function(data,index)
                loaded=data
                if index then
                    assert(platform=="android" and index==2)
                    return 42
                end
            end,
            name=function(name)
                if platform=="wasm" then
                    assert(name=="system-ui" and not loaded)
                    return 127
                end
                if loaded and faces[loaded]==name then return 7 end
            end,
        },
    }
    local env=setmetatable({require=function(name) return assert(modules[name],name) end},{__index=_G})
    return assert(loadfile("client/systemfont.lua","t",env))()
end

assert(resolve("wasm")==127)
assert(resolve("android",function(name,cp,locale)
    assert(name=="sans-serif" and cp==utf8.codepoint("中") and locale=="zh-CN")
    return "device.ttc",2
end)==42)
assert(resolve("linux",function(pattern)
    assert(pattern:find("zh%-cn") and pattern:find("4e2d"))
    return "chinese"
end,{chinese="Noto Sans CJK SC Regular"})==7)
assert(resolve("linux",function() return "local" end,{["local"]=""})==7)
assert(resolve("macos",function(name) return name end,{["PingFang SC"]="PingFang SC"})==7)
assert(resolve("windows",function(name)
    if name=="Microsoft YaHei" then error("unavailable") end
    return name
end,{DengXian="DengXian Regular"})==7)
assert(not pcall(resolve,"linux",function() return nil end,{}))
print("System font selection passed")
