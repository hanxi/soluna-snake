local skynet=require "skynet"
local codec=require "server.codec"
local ranking=require "server.ranking"
local interest=require "shared.interest"
local mode=(...) or "legacy"
local limit=tonumber(os.getenv("MAX_PLAYERS")) or 16
local world=require("shared.world").new(tonumber(os.getenv("MIN_SNAKES")),limit,mode)
-- Keep anonymous legacy rooms on their original cadence.
local interval=mode=="legacy" and 6 or 3
local clients={}
local roster,order
local changed=true

local function packet(c,id,msg)
    skynet.send(c.gateway,"lua","packet",id,c.generation,codec:pencode("Server",msg))
end

local function stats(p)
    return {mode=mode,role=p.role,score=p.snake and p.snake.score or p.score,peak=p.peak,
        kills=p.kills,rank=p.rank,revives=p.revives,duration=((p.death or world.time)-p.start)//60}
end

local function standings()
    local players,ranks=ranking(world,clients)
    for i,id in ipairs(ranks) do
        local p=world.players[id]
        if p.snake or not p.ranked then p.rank=i end
        p.ranked=not p.snake
    end
    return players,ranks
end

local function broadcast()
    local sampled=skynet.now()
    local grid=world:index()
    local scoresChanged=false
    for id,c in pairs(clients) do
        local snake=world.players[id].snake
        if c.alive~=(snake~=nil) then
            changed=true
            c.alive=snake~=nil
        end
        if snake and c.score~=snake.score then
            scoresChanged=true
            c.score=snake.score
        end
    end
    local reordered=false
    if changed or scoresChanged then
        local players,ranks=standings()
        reordered=not order or table.concat(order,",")~=table.concat(ranks,",")
        roster,order=players,ranks
    end
    for id,c in pairs(clients) do
        if c.online then
            local p=world.players[id]
            local state,baseline=world:snapshot(c.baseline,p,grid)
            state.sampled=sampled
            if not c.baseline or changed or scoresChanged then state.players=roster end
            if not c.baseline or changed or reordered then state.ranks=order end
            c.baseline=baseline
            for k,v in pairs(stats(p)) do state[k]=v end
            state.ack,state.life,state.dead=p.ack,p.life,not p.snake
            if p.snake and p.snake.target then
                state.target=math.floor(p.snake.target*32768/math.pi+.5)%65536
            end
            state.cause,state.killer=p.cause,p.killer
            if p.skill then
                state.level=p.skill.level
                state.uses=p.skill.uses
                state.cooldown=math.max(0,p.skill.ready-world.time)
            end
            packet(c,id,{state=state})
        end
    end
    changed=false
end

skynet.start(function()
    skynet.dispatch("lua",function(session,source,cmd,id,arg,details)
        local c=clients[id]
        local p=world.players[id]
        if cmd=="join" then
            if not c then world:spawn(id,details.role) p=world.players[id] end
            changed=true
            clients[id]={name=details.name,gateway=source,generation=arg,online=true}
            p.view=interest.viewport(details.halfWidth,details.halfHeight)
            p.ack=0
            if p.snake then p.snake.boost=false end
        elseif cmd=="exit" then skynet.exit()
        elseif not c then
            if session~=0 then skynet.retpack(false) end
        elseif cmd=="leave" then changed=true clients[id]=nil world:remove(id)
        elseif cmd=="offline" then
            changed=true c.online=false c.baseline=nil
            if p.snake then p.snake.boost=false end
        elseif cmd=="resync" then c.baseline=nil
        elseif cmd=="viewport" then p.view=interest.viewport(arg.halfWidth,arg.halfHeight)
        elseif cmd=="summary" then
            if p.snake or (arg and arg~=p.life) then return skynet.retpack(false) end
            skynet.retpack(stats(p))
        elseif cmd=="can_revive" then skynet.retpack(world:canRevive(id,arg))
        elseif cmd=="respawn" then
            if not p.snake and p.life==arg and (mode=="legacy" or world:canRevive(id,arg)) then
                world:spawn(id,p.role,mode~="legacy")
                changed,c.baseline=true,nil
            end
        elseif cmd=="cast" then
            local err=world:cast(id,arg)
            if err then packet(c,id,{notice=err}) end
        elseif cmd=="input" and p.snake and arg.seq>p.ack then
            p.ack=arg.seq
            p.snake.target=arg.angle*math.pi/32768
            p.snake.boost=mode~="legacy" and not p.snake.frozen and arg.boost==true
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
                    local died=world:step()
                    if died then changed=true end
                    if world.time%interval==0 then broadcast()
                    elseif died then
                        -- Freeze the award rank now, before other snakes can
                        -- score, disconnect or join on the next broadcast.
                        standings()
                    end
                    acc=acc-100
                end
            end
            last=now
        end
    end)
end)
