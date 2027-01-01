local g={best=0, radius=900, halfWidth=400, halfHeight=550}
local step=1/60
local function distance(a,b)
    local x,y=a.x-b.x,a.y-b.y
    return x*x+y*y
end

local rules=require "shared.rules"
local snake=rules.snake
local function randomLength()
    local roll=math.random(100)
    if roll<=35 then return math.random(4,8) end
    if roll<=75 then return math.random(9,18) end
    if roll<=95 then return math.random(19,35) end
    return math.random(36,60)
end

local botSpacing=2*math.pi/(rules.defaultSnakes-1)
local function spawnBot(i)
    local h=g.player.body[1]
    -- Distribute the bot slots around the viewport. Aim inward so
    -- even a giant's entire starting trail extends away from the screen.
    local a=(i+(math.random()-.5)*.6)*botSpacing
    local dx,dy=math.cos(a),math.sin(a)
    local margin=math.random(80,160)
    local r=math.min((g.halfWidth+margin)/math.abs(dx),
                     (g.halfHeight+margin)/math.abs(dy))
    g.snakes[i]=snake(h.x+r*dx,h.y+r*dy,a+math.pi,randomLength())
end

g.foodTypes=rules.foodTypes

local function addFood(x,y)
    local tier=rules.foodTier(math.random(100))
    g.food[#g.food+1]={x=x,y=y,tier=tier}
end

local function replenish()
    local h=g.player.body[1]
    local r=g.radius
    for i=#g.food,1,-1 do
        local f=g.food[i]
        if distance(h,f)>r*r or (f.expires and f.expires<=g.time) then
            table.remove(g.food,i)
        end
    end
    while #g.food<math.ceil(r*r/6600) do
        local a,d=math.random()*2*math.pi,r*math.sqrt(math.random())
        if d>70 then
            local x,y=h.x+d*math.cos(a),h.y+d*math.sin(a)
            if d>135 and d<r-65 and math.random()<.06 then
                local count=math.random(3,5)
                for i=1,count do
                    local angle=a+i*2*math.pi/count
                    local offset=math.random(48,62)
                    addFood(x+offset*math.cos(angle),y+offset*math.sin(angle))
                end
            else
                addFood(x,y)
            end
        end
    end
end

function g.reset()
    g.player=snake(0,0,0,4)
    g.snakes={g.player}
    g.food={}
    addFood(176,0)
    g.time,g.accumulator,g.score=0,0,0
    g.state,g.death="ready",nil
    for i=2,rules.defaultSnakes do spawnBot(i) end
    replenish()
end

function g.viewport(halfWidth,halfHeight)
    g.halfWidth,g.halfHeight=halfWidth,halfHeight
    g.radius=math.max(900,math.sqrt(halfWidth^2+halfHeight^2)+100)
    if g.state=="ready" then g.reset() end
end

function g.toggle()
    if g.state=="over" then g.reset() end
    g.state=g.state=="run" and "paused" or "run"
end

function g.steer(x,y)
    local r=math.sqrt(x*x+y*y)
    if r==0 or g.state=="paused" or g.death then return end
    g.state="run"
    g.player.target=math.atan(y,x)
end

local function think(s)
    local h=s.body[1]
    local target=g.player.body[1]
    local angle=distance(h,target)<650^2 and rules.forage(s,g.food)
        or math.atan(target.y-h.y,target.x-h.x)
    local ahead={x=h.x+60*s.dx,y=h.y+60*s.dy}
    for _,other in ipairs(g.snakes) do
        if other~=s then
            local i=1
            while i<=#other.body do
                local p=other.body[i]
                local d=math.sqrt(distance(ahead,p))
                if d<58 then
                    angle=math.atan(h.y-p.y,h.x-p.x)
                    break
                end
                -- Each group of four samples spans at most 16 px. Jump
                -- over groups that cannot reach the avoidance radius.
                i=i+4*math.max(1,math.floor((d-58)/16))
            end
        end
    end
    s.target=angle
end

local function tick()
    g.time=g.time+1
    if g.time%6==1 then
        replenish()
        for i=2,#g.snakes do
            local s=g.snakes[i]
            if distance(s.body[1],g.player.body[1])>(g.radius+4*#s.body)^2 then
                spawnBot(i)
            end
            think(g.snakes[i])
        end
    end
    for _,s in ipairs(g.snakes) do
        local h=s.body[1]
        rules.turn(s,s==g.player)
        s.previousTail=s.body[#s.body]
        table.insert(s.body,1,{x=h.x+s.dx*4,y=h.y+s.dy*4})
        if #s.body>s.length then table.remove(s.body) end
    end
    -- Resolve all contacts against the same snapshot, including head-on ties.
    local dead={}
    for i,s in ipairs(g.snakes) do dead[i]=rules.crashed(s,g.snakes,distance) end
    local event
    for i,s in ipairs(g.snakes) do
        if not dead[i] then
            local head=s.body[1]
            local left,right=head.x-rules.maxReach,head.x+rules.maxReach
            for j=#g.food,1,-1 do
                local f=g.food[j]
                if f.x<left or f.x>right then goto continue end
                local kind=g.foodTypes[f.tier]
                if distance(head,f)<kind.reach2 then
                    table.remove(g.food,j)
                    -- Keep half-samples so two small bites grow one full segment.
                    s.length=s.length+11*kind.points/10
                    s.meal=g.time
                    if i==1 then
                        g.score=g.score+kind.points
                        g.best=math.max(g.best,g.score)
                        event="bite"
                    end
                end
                ::continue::
            end
        end
    end
    for i,s in ipairs(g.snakes) do
        if dead[i] then
            for j=1,#s.body,11 do
                local p=s.body[j]
                g.food[#g.food+1]={x=p.x,y=p.y,tier=math.random(2,3),expires=g.time+1800}
            end
            if i==1 then
                g.death,g.state,event=0,"over","burst"
            else
                spawnBot(i)
            end
        end
    end
    return event
end

function g.update(dt)
    if g.death then
        g.death=g.death+dt
        if g.death>=1.15 then g.reset() end
        return
    end
    if g.state~="run" then return end
    g.accumulator=g.accumulator+dt
    local event
    while g.accumulator>=step and not g.death do
        g.accumulator=g.accumulator-step
        event=tick() or event
    end
    return event
end
g.reset()
return g
