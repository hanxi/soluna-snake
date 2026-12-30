local g = {best=0}
function g.reset()
    g.body = {{7,6},{6,6},{5,6},{4,6}}
    g.tail=nil
    g.death=nil
    g.arrival=nil
    g.meals={}
    g.dx,g.dy,g.turns = 1,0,{}
    g.food,g.score,g.phase,g.state = {11,6},0,0,"ready"
end

function g.toggle()
    if g.state == "over" or g.state == "won" then g.reset() end
    if g.state=="ready" then g.phase=1 end
    if g.state=="run" then g.turns={} end
    g.state = g.state == "run" and "paused" or "run"
end

-- A continuous stick reports intent, while discrete keys can queue two corners.
function g.steer(x,y)
    if g.state=="paused" or g.state=="over" or g.state=="won" then return end
    if x*g.dx+y*g.dy==-1 then return end
    g.turns={}
    g.turn(x,y)
end

function g.axis(x,y,axis)
    local r2=x*x+y*y
    if r2<10*10 then return nil end
    if r2<19*19 then return axis end
    local ax,ay=math.abs(x),math.abs(y)
    if axis=="x" and ay<ax*1.32 then return axis end
    if axis=="y" and ax<ay*1.32 then return axis end
    return ax>ay and "x" or "y"
end

function g.turn(x,y)
    local last = g.turns[#g.turns] or {g.dx,g.dy}
    local dot = last[1]*x + last[2]*y
    if dot == -1 or #g.turns >= 2 then return end
    if g.state == "ready" then g.toggle() end
    if g.state == "run" and dot == 0 then
        table.insert(g.turns,{x,y})
    end
end

local function spawn()
    local used,free = {},{}
    for _,p in ipairs(g.body) do used[p[2]*15+p[1]]=true end
    for i=0,194 do
        if not used[i] then free[#free+1]=i end
    end
    if #free == 0 then g.state="won"; return end
    local i=free[math.random(#free)]
    return {i%15,i//15}
end

function g.update(dt)
    if g.death then
        g.death=g.death+dt
        if g.death>=1.15 then
            g.reset()
            g.arrival=0
        end
        return
    end
    if g.arrival then
        g.arrival=g.arrival+dt
        if g.arrival>=.42 or g.state=="run" then g.arrival=nil end
    end
    if g.state ~= "run" then return end
    g.phase = g.phase + dt * math.min(9,4.5+g.score/150)
    if g.phase < 1 then return end
    g.phase = g.phase-1
    local turn=table.remove(g.turns,1)
    if turn then g.dx,g.dy=turn[1],turn[2] end
    local b=g.body
    local x,y=b[1][1]+g.dx,b[1][2]+g.dy
    local eat=x==g.food[1] and y==g.food[2]
    local hit=x<0 or x>=15 or y<0 or y>=13
    for i=2,#b-(eat and 0 or 1) do
        if b[i][1]==x and b[i][2]==y then hit=true end
    end
    if hit then
        g.state,g.phase,g.death="over",1,0
        return "burst"
    end
    g.tail=b[#b]
    for i=#g.meals,1,-1 do
        local m=g.meals[i]
        m.age=m.age+1
        if m.age>#b then table.remove(g.meals,i) end
    end
    table.insert(b,1,{x,y})
    if eat then
        table.insert(g.meals,{x=x,y=y,age=0})
        g.score=g.score+10
        g.best=math.max(g.best,g.score)
        g.food=spawn()
        return "bite"
    else
        table.remove(b)
        if turn then return "tap" end
    end
end
g.reset()
return g
