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

g.foodTypes={
    {scale=.70,points=5},
    {scale=1,points=10},
    {scale=1.35,points=20},
    {scale=1.70,points=40},
}

local function turn(s,human)
    if not s.target then return end
    local a=math.atan(s.dy,s.dx)
    local delta=(s.target-a+math.pi)%(2*math.pi)-math.pi
    local limit=human and .15 or .075+.075/(1+#s.body/180)
    a=a+math.max(-limit,math.min(limit,delta))
    s.dx,s.dy=math.cos(a),math.sin(a)
end

local function crashed(s,snakes,distance)
    local h=s.body[1]
    for _,other in ipairs(snakes) do
        if other~=s then
            -- Adjacent samples are four pixels apart. Skip only points
            -- that cannot reach even the widest part of the body.
            local i=1
            while i<=#other.body do
                local d=math.sqrt(distance(h,other.body[i]))
                if d<39 then
                    local radius=5+15*math.sqrt(math.min(1,(#other.body-i)/32))
                    if d<19+radius then return true end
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
