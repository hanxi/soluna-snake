local skynet=require "skynet"
local socket=require "skynet.socket"
local socketdriver=require "skynet.socketdriver"
local serialized=require("skynet.queue")()
local ws=require "http.websocket"
local crypto=require "crypto"
local codec=require "server.codec"
local accounts=require "server.accounts"
local catalog=require "shared.catalog"
local nickname=require "shared.nickname"
local limit=tonumber(os.getenv("MAX_PLAYERS")) or 16
local maxrooms=tonumber(os.getenv("MAX_ROOMS")) or 8
assert(limit>=1 and limit<=16 and maxrooms>=1)
local rooms,connections,players,tokens={},{},{},{}
local nextid=0
local function uid() nextid=nextid+1 return nextid end

local function match(mode)
    local best,count,ties=nil,0,0
    for _,r in pairs(rooms) do
        count=count+1
        if r.mode==mode and r.count<r.capacity then
            if not best or r.count>best.count then
                best,ties=r,1
            elseif r.count==best.count then
                ties=ties+1
                if math.random(ties)==1 then best=r end
            end
        end
    end
    if best then return best end
    if count>=maxrooms then
        for id,r in pairs(rooms) do
            if r.count==0 then
                skynet.send(r.service,"lua","exit")
                rooms[id]=nil
                count=count-1
                break
            end
        end
        if count>=maxrooms then return end
    end
    local ok,service=pcall(skynet.newservice,"room",mode)
    if not ok then return end
    local r={id=uid(),count=0,service=service,mode=mode,capacity=mode=="trial" and 1 or limit}
    rooms[r.id]=r
    return r
end

local function send(fd,msg)
    ws.write(fd,codec:pencode("Server",msg),"binary")
end

-- Freeze a dead player's results before any yielding database operation.
-- Retain the receipt until the client leaves so a lost reply can be replayed.
local function finish(p,life)
    if p.result then return p.result end
    local s=skynet.call(p.room.service,"lua","summary",p.id,life)
    if not s then return nil,"LIFE" end
    -- A storage timeout can occur after committing the reward. Only retry
    -- settlement for this life, never allow a subsequent paid revival.
    p.settling=true
    if p.room.mode=="trial" then
        s.reward=0
        p.result={summary=s}
    else
        local reply,err=accounts.call(p.id,"settle",p.match,s)
        if not reply then return nil,err or "STORAGE" end
        p.result=reply
    end
    return p.result
end

local function release(p)
    if players[p.id]~=p then return end
    local r=p.room
    if r.mode=="classic" or r.mode=="battle" then
        local _,err=finish(p)
        if err and err~="LIFE" then
            p.expires=skynet.now()+500
            return false
        end
    end
    players[p.id],tokens[p.token]=nil,nil
    skynet.send(r.service,"lua","leave",p.id)
    r.count=r.count-1
    if r.count==0 then r.empty=skynet.now() end
    return true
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

local function join(c,j,id,profile)
    local mode=j.mode or "legacy"
    local p
    if j.resume then
        p=tokens[j.resume]
        if not p or p.room.mode~=mode or (id and p.id~=id) or (p.expires and p.expires<=skynet.now()) then
            return "RESUME_EXPIRED"
        end
        if p.conn then
            local previous=p.conn
            previous.player=nil
            skynet.fork(ws.close,previous.fd)
        end
    elseif id and players[id] then
        local old=players[id]
        if old.conn then return "PLAYING" end
        if old.room.mode==mode and not old.result and old.expires>skynet.now() then p=old
        elseif not release(old) then return "STORAGE" end
    end
    local resumed=p~=nil
    if p then
        tokens[p.token]=nil
    else
        local r=match(mode)
        if not r then return "BUSY" end
        r.count=r.count+1
        r.empty=nil
        p={id=id or -uid(),room=r,name=profile and profile.name or j.name,
            role=mode=="trial" and j.role or profile and profile.equipped or 1,
            match=crypto.base64urlencode(crypto.random_bytes(18))}
        players[p.id]=p
    end
    p.token,p.conn,p.expires=crypto.random_bytes(32),c,nil
    tokens[p.token],c.player=p,p
    local size=mode=="legacy" and 4000 or 8000
    skynet.send(p.room.service,"lua","join",p.id,c.id,{name=p.name,role=p.role,
        halfWidth=j.halfWidth,halfHeight=j.halfHeight})
    send(c.fd,{welcome={player=p.id,room=p.room.id,resume=p.token,width=size,height=size,
        units=64000//size,capacity=p.room.capacity,mode=mode,role=p.role}})
    if p.result then send(c.fd,{result=p.result})
    elseif resumed and profile then
        -- A disconnection can hide the reply to a successful revival.
        send(c.fd,{profile=profile})
    end
end

local function enter(c,j)
    if j.version~=2 then return "VERSION" end
    if not j.mode and not j.guest then
        if not nickname.valid(j.name) then return "BAD_NAME" end
        return serialized(join,c,j)
    end
    if j.mode~="classic" and j.mode~="battle" and j.mode~="trial" then return "MODE" end
    if j.mode=="trial" and not catalog.roles[j.role] then return "PRODUCT" end
    local id,err=accounts.identify(j.guest)
    if not id then return err end
    local reply,reason=accounts.call(id,"profile")
    if not reply then return reason or "STORAGE" end
    return serialized(join,c,j,id,reply.profile)
end

local function action(c,p,k,life)
    if p.conn~=c then return end
    if k=="leave" then
        if not release(p) then send(c.fd,{notice="STORAGE"}) return end
        c.player=nil
        ws.close(c.fd,1000)
    elseif k=="finish" then
        if p.room.mode=="legacy" then return "MODE" end
        local reply,err=finish(p,life)
        send(c.fd,reply and {result=reply} or {notice=err})
    elseif k=="respawn" then
        if p.room.mode~="legacy" then
            if p.settling or not skynet.call(p.room.service,"lua","can_revive",p.id,life) then
                send(c.fd,{notice="LIFE"})
                return
            end
            local reply,err=accounts.call(p.id,"revive",p.match,life)
            if not reply then send(c.fd,{notice=err or "STORAGE"}) return end
            skynet.send(p.room.service,"lua","respawn",p.id,life)
            send(c.fd,{profile=reply.profile})
        else skynet.send(p.room.service,"lua","respawn",p.id,life) end
    end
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
    if k=="ping" and (p or c.account) then
        send(c.fd,{pong=v,received=now,replied=skynet.now()})
        return
    end
    if not p then
        if k=="join" and not c.account then return enter(c,v) end
        if k~="account" then return "BAD_PACKET" end
        local ok,reply,err=pcall(accounts.request,c.account,v)
        if not ok then reply,err=nil,"STORAGE" end
        reply=reply or {error=err or "STORAGE"}
        if reply.profile then c.account=reply.profile.id end
        reply.action,reply.request=v.action,v.request
        send(c.fd,{account=reply})
        return
    end
    if (k=="leave" and v) or k=="respawn" or k=="finish" then return serialized(action,c,p,k,v) end
    if p.result then return end
    if k=="resync" then
        if now-(c.resync or -100)<100 then return end
        c.resync=now
    elseif k=="input" then
        if not v.seq or v.seq<=0 or not v.angle or v.angle<0 or v.angle>=65536 then return "BAD_PACKET" end
    elseif k~="cast" and k~="viewport" then return "BAD_PACKET" end
    skynet.send(p.room.service,"lua",k,p.id,v)
end

local function accept(fd,addr)
    -- The WebSocket writer queues header and payload separately. Never
    -- hold a small payload waiting for the peer to ACK its header.
    socketdriver.nodelay(fd)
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
    serialized(leave,c)
end

local function expire(p)
    if p.expires and skynet.now()>=p.expires then release(p) end
end

skynet.start(function()
    skynet.dispatch("lua",function(_,_,cmd,id,generation,bytes)
        local p=players[id]
        local c=p and p.conn
        if cmd=="packet" and c and not p.result and generation==c.id then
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
                if now-c.last>((c.player or c.account) and 4500 or 500) then skynet.fork(ws.close,fd) end
            end
            for _,p in pairs(players) do
                if p.expires and now>=p.expires then skynet.fork(serialized,expire,p) end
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
