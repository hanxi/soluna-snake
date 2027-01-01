local soluna=require "soluna"
local app=require "soluna.app"
local label=require "client.label"
local quad=require "soluna.material.quad"
local nickname=require "shared.nickname"

local ink,orange,muted=0xff405777,0xffdf602b,0xff7486a2
local M={}
local web=soluna.platform=="wasm"
local function path()
    return web and "/nickname" or soluna.gamedir("PebbleSnake").."nickname"
end
local function read()
    local f=io.open(path(),"rb")
    if f then
        local s=f:read(37)
        f:close()
        return s
    end
end
local function save(s)
    local f=assert(io.open(path(),"wb"))
    assert(f:write(s))
    f:close()
    if web then print("[Pebble] nickname saved") end
end
local ok,saved=pcall(read)
if ok and nickname.valid(saved) then M.name=saved
else
    M.name="小蛇"..math.random(1000,9999)
    pcall(save,M.name)
end

local draft,selected,suppress
function M.edit()
    draft,selected,suppress=M.name,true,nil
end
function M.finish(cancel)
    if not draft then return end
    if not cancel and nickname.valid(draft) and draft~=M.name then
        M.name=draft
        pcall(save,M.name)
    end
    draft=nil
    app.set_ime_rect(nil)
end
local function erase()
    if selected then draft=""
    elseif #draft>0 then draft=draft:sub(1,utf8.offset(draft,-1)-1) end
    selected=false
end
function M.key(k,state)
    if not draft then return false end
    if state==1 then
        if k==257 or k==335 then M.finish()
        elseif k==256 then M.finish(true)
        elseif k==259 or k==261 then erase() suppress=true end
    elseif state==0 then suppress=nil end
    return true
end
function M.char(value)
    if not draft then return end
    if type(value)=="number" then value=utf8.char(value) end
    if type(value)~="string" or not utf8.len(value) then return end
    for _,cp in utf8.codes(value) do
        if cp==8 or cp==127 then
            if not suppress then erase() end
        elseif nickname.allowed(cp) then
            if selected then draft="" selected=false end
            if utf8.len(draft)<nickname.limit then draft=draft..utf8.char(cp) end
        end
        suppress=nil
    end
end
function M.field(batch,draw,t,scale,x,y)
    draw("nickname",0,0,.5)
    local value=draft or M.name
    if draft then
        app.set_ime_rect{x=x-154*scale,y=y-18*scale,width=300*scale,height=36*scale,text_color=ink}
        if not selected and t%1<.55 then value=value.."|" end
    end
    local size=utf8.len(value)>10 and 24 or 30
    label(batch,value=="" and "输入昵称" or value,-182,-25,322,50,size,draft and orange or ink,"C")
end

local medals={0xffb77a16,0xff73839d,0xffb4714d}
local function short(s,n)
    if utf8.len(s)<=n then return s end
    return s:sub(1,utf8.offset(s,n)-1).."…"
end
local function card(batch,x,y,w,h,color)
    local radius=16
    for i=0,radius-1 do
        local inset=math.floor(radius-math.sqrt(radius^2-(radius-i-.5)^2)+.5)
        local strip=quad.quad(w-2*inset,1,color)
        batch:add(strip,x+inset,y+i)
        batch:add(strip,x+inset,y+h-1-i)
    end
    batch:add(quad.quad(w,h-2*radius,color),x,y+radius)
end
local function layout(g,w,h)
    if not g.ranks or g.state=="connecting" then return end
    local full=g.expanded
    local count=math.min(#g.ranks,full and #g.ranks or (w<=850 and 3 or 5))
    local rows={}
    for rank,id in ipairs(g.ranks) do
        if rank<=count or id==g.id then rows[#rows+1]=rank end
    end
    -- Leave the center clear even with the tongue fully extended.
    local width=full and math.min(416,w/2-74) or 300
    width=math.floor(width)
    -- Leave room for the card shadow even in a full landscape room.
    local row=full and math.min(46,math.floor((h-224)/#rows)) or 40
    return w-width-28,146,width,62+row*#rows,row,rows
end
function M.hit(g,x,y,w,h)
    local left,top,width,height=layout(g,w,h)
    return left and x>=left and x<=left+width and y>=top and y<=top+height
end
function M.board(batch,g,w,h,panel)
    if g.tick and (g.state=="connecting" or g.age>=.6) then
        local status=g.state=="connecting" and "正在重连" or "等待同步"
        card(batch,w/2-62,51,168,50,0xf5edf2fa)
        label(batch,status,w/2-62,51,168,50,25,orange,"C")
    end
    local x,y,width,height,row,rows=layout(g,w,h)
    if not x then return end
    if panel and not panel(x,y,width+4,height+6,w,h,g.tick) then return end
    card(batch,x+3,y+5,width,height,0x27506888)
    card(batch,x,y,width,height,g.expanded and 0xfaedf2fa or 0xe9edf2fa)
    label(batch,"排行榜",x+16,y+3,112,46,26,ink,"L")
    label(batch,g.count.."/"..g.capacity.." 在线",x+width-173,y+4,126,44,22,muted,"R")
    label(batch,g.expanded and "−" or "+",x+width-44,y+3,40,44,30,orange,"C")
    batch:add(quad.quad(width-32,2,0x4090a1b8),x+16,y+48)
    for i,rank in ipairs(rows) do
        local p=g.players[g.ranks[rank]]
        local score=p.final or g.trails[p.life].score
        local color=p.id==g.id and orange or ink
        local top=y+52+(i-1)*row
        local state=not p.online and "离线" or p.final and "阵亡" or ""
        local n=(g.expanded and 12 or 6)-(state~="" and 3 or 0)
        local name=short(p.name,n)..(state~="" and "·"..state or "")
        local size=math.min(23,math.floor((width-142)/utf8.len(name)))
        label(batch,rank,x+6,top,42,row,22,medals[rank] or muted,"C")
        label(batch,name,x+52,top,width-138,row,size,color,"L")
        label(batch,score,x+width-99,top,84,row,#tostring(score)>5 and 17 or 22,color,"R")
    end
    if panel then panel() end
end
function M.tags(batch,g,head,cx,cy)
    local shown={}
    for i=2,#g.snakes do
        local s=g.snakes[i]
        local p=s.body[1]
        -- Leave room for an upward-facing snake's extended tongue.
        if s.name and math.abs(p.x-head.x)<cx+100 and math.abs(p.y-head.y)<cy+76 then
            local x,y=p.x-160,p.y-76
            local faint=false
            for _,q in ipairs(shown) do
                if math.abs(p.x-q.x)<150 and math.abs(p.y-q.y)<32 then faint=true break end
            end
            shown[#shown+1]=p
            local edge=faint and 0x70ffffff or 0xffffffff
            label(batch,s.name,x-1,y-1,320,38,25,edge,"C")
            label(batch,s.name,x+1,y+1,320,38,25,edge,"C")
            label(batch,s.name,x,y,320,38,25,faint and 0x80405777 or ink,"C")
        end
    end
end
return M
