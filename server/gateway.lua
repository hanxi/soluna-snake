local skynet=require "skynet"
local socket=require "skynet.socket"
local serialized=require("skynet.queue")()
local ws=require "http.websocket"
local codec=require "server.codec"
local limit=tonumber(os.getenv("MAX_PLAYERS")) or 16
local maxrooms=tonumber(os.getenv("MAX_ROOMS")) or 8
assert(limit>=1 and limit<=16 and maxrooms>=1)
local rooms,connections,players,tokens={},{},{},{}
local random=assert(io.open("/dev/urandom","rb"))
local nextid=0
local function uid() nextid=nextid+1 return nextid end
local function match()
    local best,count,ties=nil,0,0
    for _,r in pairs(rooms) do
        count=count+1
        if r.count<limit then
            if not best or r.count>best.count then
                best,ties=r,1
            elseif r.count==best.count then
                ties=ties+1
                if math.random(ties)==1 then best=r end
            end
        end
    end
    if best then return best end
    if count>=maxrooms then return end
    local r={id=uid(),count=0}
    rooms[r.id]=r
    return r
end
local function send(fd,msg)
    ws.write(fd,codec:pencode("Server",msg),"binary")
end
local function release(p)
    players[p.id],tokens[p.token]=nil,nil
    local r=p.room
    skynet.send(r.service,"lua","leave",p.id)
    r.count=r.count-1
    if r.count==0 then r.empty=skynet.now() end
end

local function leave(c)
    connections[c.fd]=nil
    local p=c.player
    if p and p.conn==c then
        p.conn=nil
        p.expires=skynet.now()+1000
        skynet.send(p.room.service,"lua","offline",p.id)
    end
end
local nickname=require "shared.nickname"
local function join(c,j)
    if j.version~=2 then return "VERSION" end
    if not nickname.valid(j.name) then return "BAD_NAME" end
    local p
    if j.resume then
        p=tokens[j.resume]
        if not p or (p.expires and p.expires<=skynet.now()) then return "RESUME_EXPIRED" end
        tokens[p.token]=nil
        if p.conn then
            local previous=p.conn
            previous.player=nil
            skynet.fork(ws.close,previous.fd)
        end
    else
        local r=match()
        if not r then return "BUSY" end
        r.count=r.count+1
        r.empty=nil
        if not r.service then
            local ok,service=pcall(skynet.newservice,"room")
            if not ok then rooms[r.id]=nil return "BUSY" end
            r.service=service
        end
        p={id=uid(),room=r,name=j.name}
        players[p.id]=p
    end
    p.token,p.conn,p.expires=assert(random:read(32)),c,nil
    tokens[p.token],c.player=p,p
    skynet.send(p.room.service,"lua","join",p.id,c.id,p.name)
    send(c.fd,{welcome={player=p.id,room=p.room.id,resume=p.token,width=4000,height=4000,capacity=limit}})
end
local function message(c,data,kind)
    if kind~="binary" or #data>1024 then return "BAD_PACKET" end
    local now=skynet.now()
    if now-c.window>=100 then c.window,c.count=now,0 end
    c.count=c.count+1
    if c.count>32 then return "RATE" end
    local msg=codec:pdecode("Client",data)
    local k,v=next(msg)
    if not k or next(msg,k) then return "BAD_PACKET" end
    c.last=now
    local p=c.player
    if not p then
        if k~="join" then return "BAD_PACKET" end
        return serialized(join,c,v)
    end
    if k=="leave" and v then
        c.player=nil
        release(p)
        ws.close(c.fd,1000)
        return
    end
    if k=="ping" then send(c.fd,{pong=v}) return end
    if k=="resync" then
        if now-(c.resync or -100)<100 then return end
        c.resync=now
    elseif k=="input" then
        if not v.seq or v.seq<=0 or not v.angle or v.angle<0 or v.angle>=65536 then return "BAD_PACKET" end
    elseif k~="respawn" then return "BAD_PACKET" end
    skynet.send(p.room.service,"lua",k,p.id,v)
end

local function accept(fd,addr)
    local now=skynet.now()
    local c={fd=fd,id=uid(),last=now,window=now,count=0}
    connections[fd]=c
    local handler={}
    function handler.message(_,data,kind)
        local ok,err=pcall(message,c,data,kind)
        if not ok or err then
            send(fd,{error=ok and err or "BAD_PACKET"})
            ws.close(fd,1008)
        end
    end
    function handler.warning(_,kb)
        if kb>=1024 then skynet.fork(ws.close,fd) end
    end
    ws.accept(fd,handler,"ws",addr)
    leave(c)
end

skynet.start(function()
    skynet.dispatch("lua",function(_,_,cmd,id,generation,bytes)
        local p=players[id]
        local c=p and p.conn
        if cmd=="packet" and c and generation==c.id then
            if not pcall(ws.write,c.fd,bytes,"binary") then skynet.fork(ws.close,c.fd) end
        end
    end)
    local listener=socket.listen(os.getenv("BIND") or "0.0.0.0",tonumber(os.getenv("PORT")) or 8080)
    socket.start(listener,function(fd,addr) skynet.fork(accept,fd,addr) end)
    skynet.error("snake gateway ready")
    skynet.fork(function()
        while true do
            skynet.sleep(100)
            local now=skynet.now()
            for fd,c in pairs(connections) do
                if now-c.last>(c.player and 4500 or 500) then skynet.fork(ws.close,fd) end
            end
            for id,p in pairs(players) do
                if p.expires and now>=p.expires then
                    release(p)
                end
            end
            for id,r in pairs(rooms) do
                if r.empty and now-r.empty>=3000 then
                    skynet.send(r.service,"lua","exit")
                    rooms[id]=nil
                end
            end
        end
    end)
end)
