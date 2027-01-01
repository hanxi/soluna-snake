local g={}
-- Each sample records four world pixels of travel.
local function snake(x,y,angle,segments)
    local dx,dy=math.cos(angle),math.sin(angle)
    local s={dx=dx,dy=dy,body={},length=1+(segments-1)*11}
    for i=0,s.length-1 do
        s.body[i+1]={x=x-i*4*dx,y=y-i*4*dy}
    end
    return s
end

g.defaultSnakes=11

function g.foodTier(roll)
    return roll<=50 and 1 or roll<=78 and 2 or roll<=90 and 3 or 4
end

g.foodTypes={
    {scale=.70,points=5},
    {scale=1,points=10},
    {scale=1.35,points=20},
    {scale=1.70,points=40},
}
g.maxReach=0
for _,kind in ipairs(g.foodTypes) do
    kind.reach=25+13*kind.scale
    kind.reach2=kind.reach*kind.reach
    g.maxReach=math.max(g.maxReach,kind.reach)
end

local function turnLimit(s)
    return .075+.075/(1+#s.body/180)
end

-- At full lock the head traces a polygon with four-pixel sides. A fruit
-- deep inside that turn cannot be reached by continuing to steer at it.
function g.forage(s,food,wrap)
    local h=s.body[1]
    local radius=2/math.sin(turnLimit(s)/2)
    local best,angle=math.huge,nil
    for _,f in ipairs(food) do
        local kind=g.foodTypes[f.tier]
        local limit=best*kind.scale
        local x=f.x-h.x
        if wrap then x=wrap(x) end
        -- Steering penalties are nonnegative. Most fruit can be rejected
        -- on the first axis without even wrapping the second coordinate.
        if x*x>=limit then goto continue end
        local y=f.y-h.y
        if wrap then y=wrap(y) end
        local d=x*x+y*y
        if d>=limit then goto continue end
        local ahead=x*s.dx+y*s.dy
        local side=math.abs(x*s.dy-y*s.dx)
        -- Leave space to approach a missed bite from a different angle.
        local inner=math.max(0,radius-kind.reach+6)
        if (ahead+2)^2+(side-radius)^2>=inner^2 and (ahead>=0 or d>(2*radius)^2) then
            local cost=(d+math.max(0,-ahead)*radius*4+side*radius)/kind.scale
            if cost<best then best,angle=cost,math.atan(y,x) end
        end
        ::continue::
    end
    return angle or math.atan(s.dy,s.dx)
end

local function turn(s,human)
    if not s.target then return end
    local a=math.atan(s.dy,s.dx)
    local delta=(s.target-a+math.pi)%(2*math.pi)-math.pi
    local limit=human and .15 or turnLimit(s)
    a=a+math.max(-limit,math.min(limit,delta))
    s.dx,s.dy=math.cos(a),math.sin(a)
end

local function crashed(s,snakes,distance)
    local h=s.body[1]
    for _,other in ipairs(snakes) do
        if other~=s and not other.passable and (not s.invincible or other.invincible) then
            -- Adjacent samples are four pixels apart. Skip only points
            -- that cannot reach even the widest part of the body.
            local i=1
            while i<=#other.body do
                local d=math.sqrt(distance(h,other.body[i]))
                if d<39 then
                    local radius=5+15*math.sqrt(math.min(1,(#other.body-i)/32))
                    if d<19+radius then return true,other end
                end
                i=i+math.max(1,math.floor((d-39)/4))
            end
        end
    end
end

g.snake=snake
g.turn=turn
g.crashed=crashed
return g
