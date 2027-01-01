local rules=require "shared.rules"
local World={}
World.__index=World
local size=4000
local function delta(x) return (x+size/2)%size-size/2 end
local function distance(a,b)
    return delta(a.x-b.x)^2+delta(a.y-b.y)^2
end
local function quant(x) return math.floor(x*16+.5)%(size*16) end
local function pack(p) return string.pack(">I2I2",quant(p.x),quant(p.y)) end

function World.new(minimum,limit)
    return setmetatable({time=0,nextID=0,food={},snakes={},players={},
        minimum=minimum or 9,limit=limit or 16,size=size},World)
end

function World:id()
    self.nextID=self.nextID+1
    return self.nextID
end

function World:spawn(player)
    if #self.snakes>=self.limit then
        for i,s in ipairs(self.snakes) do
            if not s.player then table.remove(self.snakes,i) break end
        end
    end
    assert(#self.snakes<self.limit)
    local best,s=-1
    for attempt=1,24 do
        local candidate=rules.snake(math.random()*size,math.random()*size,math.random()*6.283,4)
        local d=math.huge
        for _,other in ipairs(self.snakes) do
            for j=1,#other.body,8 do
                d=math.min(d,distance(candidate.body[1],other.body[j]))
            end
        end
        if d>best then best,s=d,candidate end
        if d>360^2 then break end
    end
    s.id,s.player,s.score=self:id(),player,0
    self.snakes[#self.snakes+1]=s
    if player then self.players[player]={snake=s,life=s.id,score=0,ack=0,scored=self.time} end
    return s
end

function World:remove(id)
    self.players[id]=nil
    for i,s in ipairs(self.snakes) do
        if s.player==id then table.remove(self.snakes,i) break end
    end
end

-- Food is stationary. Index the few moving heads into the cells they can
-- reach, preserving snake order so ties still go to the same player.
local cell=100
local columns=size//cell
local reach=rules.maxReach
local function bucket(x,y)
    return (y%columns)*columns+x%columns
end
local function nearby(snakes,dead)
    local grid={}
    for _,s in ipairs(snakes) do
        if not dead[s] then
            local h=s.body[1]
            for y=(h.y-reach)//cell,(h.y+reach)//cell do
                for x=(h.x-reach)//cell,(h.x+reach)//cell do
                    local key=bucket(x,y)
                    local list=grid[key] or {}
                    list[#list+1]=s
                    grid[key]=list
                end
            end
        end
    end
    return grid
end

function World:feed(x,y,tier,expires)
    if #self.food<2048 then
        self.food[#self.food+1]={id=self:id(),x=x,y=y,tier=tier,expires=expires,cell=bucket(x//cell,y//cell)}
    end
end

function World:step()
    self.time=self.time+1
    if self.time%6==1 then
        while #self.snakes<self.minimum do self:spawn() end
        while #self.food<1300 do
            local r=math.random(100)
            self:feed(math.random()*size,math.random()*size,r<=55 and 1 or r<=85 and 2 or r<=97 and 3 or 4)
        end
        for _,s in ipairs(self.snakes) do
            if not s.player then
                s.target=rules.forage(s,self.food,delta)
            end
        end
    end
    for _,s in ipairs(self.snakes) do
        rules.turn(s,s.player~=nil)
        local h=s.body[1]
        table.insert(s.body,1,{x=(h.x+s.dx*4)%size,y=(h.y+s.dy*4)%size})
        if #s.body>s.length then table.remove(s.body) end
    end
    local dead={}
    for _,s in ipairs(self.snakes) do dead[s]=rules.crashed(s,self.snakes,distance) end
    local heads=nearby(self.snakes,dead)
    for i=#self.food,1,-1 do
        local f=self.food[i]
        local candidates=heads[f.cell]
        if f.expires and f.expires<=self.time then
            table.remove(self.food,i)
        elseif candidates then
            local kind=rules.foodTypes[f.tier]
            local best,winner=kind.reach2
            for _,s in ipairs(candidates) do
                local d=distance(s.body[1],f)
                if d<best then winner,best=s,d end
            end
            if winner then
                winner.score=winner.score+kind.points
                if winner.player then self.players[winner.player].scored=self.time end
                winner.length=math.min(4096,winner.length+11*kind.points/10)
                table.remove(self.food,i)
            end
        end
    end
    for i=#self.snakes,1,-1 do
        local s=self.snakes[i]
        if dead[s] then
            if s.player then
                local p=self.players[s.player]
                p.snake,p.score=nil,s.score
            end
            for j=1,#s.body,11 do
                local p=s.body[j]
                self:feed(p.x,p.y,math.random(2,3),self.time+1800)
            end
            table.remove(self.snakes,i)
        end
    end
end

-- One immutable baseline per broadcast, shared by all recipients.
function World:snapshot(old)
    local now={tick=self.time,snakes={},food={}}
    local msg={tick=self.time,base=old and old.tick,snakes={},removed={},food={},eaten={}}
    for _,s in ipairs(self.snakes) do
        now.snakes[s.id]=true
        local fresh=not old or not old.snakes[s.id] or self.time-old.tick>=#s.body
        local points={}
        for i=fresh and #s.body or self.time-old.tick,1,-1 do
            points[#points+1]=pack(s.body[i])
        end
        msg.snakes[#msg.snakes+1]={id=s.id,bot=not s.player,score=s.score,length2=s.length*2,
            angle=math.floor(math.atan(s.dy,s.dx)*32768/math.pi+.5)%65536,
            fresh=fresh,points=table.concat(points)}
    end
    for _,f in ipairs(self.food) do
        now.food[f.id]=true
        if not old or not old.food[f.id] then
            msg.food[#msg.food+1]={id=f.id,x=quant(f.x),y=quant(f.y),tier=f.tier}
        end
    end
    if old then
        for id in pairs(old.snakes) do if not now.snakes[id] then table.insert(msg.removed,id) end end
        for id in pairs(old.food) do if not now.food[id] then table.insert(msg.eaten,id) end end
    end
    return msg,now
end
return World
