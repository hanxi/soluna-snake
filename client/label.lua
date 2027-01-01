local file=require "soluna.file"
local font=require "soluna.font"
local text=require "soluna.material.text"
local family="Noto Sans SC"
font.import(assert(file.load("client/fonts/NotoSansSC-Regular.ttf")))
local id=assert(font.name(family))
local fonts=font.cobj()
local blocks={}
local function label(batch,value,x,y,w,h,size,color,align)
    local key=size..":"..color..align
    if not blocks[key] then
        blocks[key]=text.block(fonts,id,size,color,align.."V")
    end
    local stream=blocks[key](tostring(value),w,h)
    batch:add(stream,x,y)
end

return label
