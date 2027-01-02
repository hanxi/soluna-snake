-- Soluna renders text blocks on all native platforms and in the WebGPU host.
-- Canvas and WeChat supply their own client.label before loading the game.
local platform=require("soluna").platform
local font=require "soluna.font"

if platform=="wasm" then
    return assert(font.name("system-ui"),"Browser system font unavailable")
end

local function import(data,names)
    if not data then return end
    font.import(data)
    -- A TTC can contain the same family for several regions and weights.
    for _,name in ipairs(names) do
        local id=font.name(name.." Regular") or font.name(name)
        if id then return id end
    end
end

local cjk={"Noto Sans CJK SC","Noto Sans SC","Source Han Sans SC","WenQuanYi Micro Hei","WenQuanYi Zen Hei"}
local function load()
    local system=require "soluna.font.system"
    if platform=="android" then
        local data,index=system.ttfdata("sans-serif",utf8.codepoint("中"),"zh-CN")
        if data then return font.import(data,index) end
        return
    end
    if platform=="linux" then
        -- Fontconfig matches the installed font, including user fonts.
        local ok,data=pcall(system.ttfdata,"sans-serif:lang=zh-cn:charset=4e2d")
        if ok then return import(data,cjk) end
        return
    end
    local names=platform=="macos" and {"PingFang SC","Heiti SC","Songti SC"}
        or {"Microsoft YaHei","Microsoft YaHei UI","DengXian","SimSun"}
    for _,name in ipairs(names) do
        -- Windows and CoreText can return a substitute for an unknown family.
        local ok,data=pcall(system.ttfdata,name)
        if ok then
            local id=import(data,names)
            if id then return id end
        end
    end
end

-- An OEM or user-installed font may use another, localized family name.
return assert(load() or font.name(""),"Cannot load a system font for Chinese text")
