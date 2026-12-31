local skynet=require "skynet"
local codec=require "server.codec"
local limit=tonumber(os.getenv("MAX_PLAYERS")) or 16
local world=require("shared.world").new(math.min(limit,tonumber(os.getenv("MIN_SNAKES")) or 9),limit)
local clients={}
local baseline

local function broadcast()
    local delta,now=world:snapshot(baseline)
    local full
    for id,c in pairs(clients) do
        if c.online then
            local p=world.players[id]
            local state=delta
            if c.full and baseline then
                full=full or world:snapshot()
                state=full
            end
            c.full=false
            state.ack,state.life,state.dead=p.ack,p.life,not p.snake
            state.score=p.snake and p.snake.score or p.score
            skynet.send(c.gateway,"lua","packet",id,c.generation,codec:pencode("Server",{state=state}))
        end
    end
    baseline=now
end

skynet.start(function()
    skynet.dispatch("lua",function(_,source,cmd,id,arg)
        local c=clients[id]
        if cmd=="join" then
            if not c then world:spawn(id) end
            clients[id]={gateway=source,generation=arg,full=true,online=true}
            world.players[id].ack=0
        elseif cmd=="exit" then skynet.exit()
        elseif not c then return
        elseif cmd=="leave" then clients[id]=nil world:remove(id)
        elseif cmd=="offline" then c.online=false
        elseif cmd=="resync" then c.full=true
        elseif cmd=="respawn" then
            local p=world.players[id]
            if not p.snake and p.life==arg then world:spawn(id) c.full=true end
        elseif cmd=="input" then
            local p=world.players[id]
            if p.snake and arg.seq>p.ack then
                p.ack=arg.seq
                p.snake.target=arg.angle*math.pi/32768
            end
        end
    end)
    local last,acc=skynet.now(),0
    skynet.fork(function()
        while true do
            skynet.sleep(1)
            local now=skynet.now()
            if next(clients) then
                acc=math.min(400,acc+(now-last)*60)
                while acc>=100 do
                    world:step()
                    if world.time%6==0 then broadcast() end
                    acc=acc-100
                end
            else baseline=nil end
            last=now
        end
    end)
end)
