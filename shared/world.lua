local rules=require "shared.rules"
local combat=require "shared.combat"
local interest=require "shared.interest"
local catalog=require "shared.catalog"
local World={}
World.__index=World

function World.new(minimum,limit,mode)
    mode=mode or "legacy"
    local size=mode=="legacy" and 4000 or 8000
    local function delta(x) return (x+size/2)%size-size/2 end
    local function distance(a,b) return delta(a.x-b.x)^2+delta(a.y-b.y)^2 end
    local function bucket(x,y) return (y%(size//100))*(size//100)+x%(size//100) end
    return setmetatable({time=0,nextID=0,food={},snakes={},players={},shots={},blasts={},
        minimum=math.min(minimum or rules.defaultSnakes,limit or 16),limit=limit or 16,size=size,mode=mode,units=64000//size,
        distance=distance,delta=delta,bucket=bucket,foodTarget=1300*(size//4000)^2},World)
end

function World:id()
    self.nextID=self.nextID+1
    return self.nextID
end

local function fresh_player(now,role)
    return {role=role,score=0,ack=0,scored=now,start=now,peak=4,kills=0,revives=0,view=interest.viewport()}
end

function World:spawn(player,role,revive)
    if #self.snakes>=self.limit then
        for i,s in ipairs(self.snakes) do
            if not s.player then table.remove(self.snakes,i) break end
        end
    end
    assert(#self.snakes<self.limit)
    if not role then
        -- Reserve the global airstrike for human players.
        role=not player and self.mode=="battle" and math.random(1,#catalog.roles-1) or 1
    end
    local p=revive and self.players[player] or fresh_player(self.time,role)
    local size=self.size
    local best,s=-1
    for attempt=1,24 do
        local x,y=math.random()*size,math.random()*size
        -- Spawn close enough for encounters on the larger board.
        if self.mode~="legacy" and #self.snakes>0 and attempt<16 then
            local near=self.snakes[math.random(#self.snakes)].body[1]
            local a,d=math.random()*6.283,math.random(380,820)
            x,y=(near.x+d*math.cos(a))%size,(near.y+d*math.sin(a))%size
        end
        local candidate=rules.snake(x,y,math.random()*6.283,4)
        local d=math.huge
        for _,other in ipairs(self.snakes) do
            for j=1,#other.body,8 do d=math.min(d,self.distance(candidate.body[1],other.body[j])) end
        end
        if d>best then best,s=d,candidate end
        if d>360^2 then break end
    end
    if revive then
        p.revives=p.revives+1
        p.score=(p.score//10)*5
        p.scored=self.time
        local sizeAfter=math.max(34,p.length//2)
        local h=s.body[1]
        for i=#s.body+1,sizeAfter do
            s.body[i]={x=(h.x-(i-1)*4*s.dx)%size,y=(h.y-(i-1)*4*s.dy)%size}
        end
        s.length=sizeAfter
    end
    s.id,s.player,s.score,s.moved,s.jump=self:id(),player,p.score,0,0
    combat.spawn(self,s,p,p.role)
    combat.status(s,self.time)
    self.snakes[#self.snakes+1]=s
    if player then
        self.players[player]=p
        p.snake,p.life,p.cause,p.killer,p.death,p.rank=s,s.id,nil,nil,nil,nil
        p.ranked=false
    end
    return s
end

function World:canRevive(id,life)
    local p=self.players[id]
    return self.mode=="battle" and p and not p.snake and p.life==life and p.revives<catalog.maxRevives
end

function World:cast(id,request)
    local p=self.players[id]
    if not p or not p.snake or p.snake.cause or request.life~=p.life then return "LIFE" end
    -- Repeated takeoff taps before the flight snapshot are still takeoffs.
    if p.role==11 and request.orbit~=nil and request.orbit~=(p.snake.flying==true) then return end
    return combat.cast(self,p.snake,request,p.view)
end

function World:remove(id)
    self.players[id]=nil
    for i,s in ipairs(self.snakes) do
        if s.player==id then table.remove(self.snakes,i) break end
    end
    for i=#self.shots,1,-1 do
        if self.shots[i].owner.player==id then table.remove(self.shots,i) end
    end
end

-- Index heads into the cells they can reach. Ties retain snake order.
local reach=rules.maxReach
local function nearby(world)
    local grid={}
    for _,s in ipairs(world.snakes) do
        if not s.cause and not s.frozen and not s.flying then
            local h=s.body[1]
            for y=(h.y-reach)//100,(h.y+reach)//100 do
                for x=(h.x-reach)//100,(h.x+reach)//100 do
                    local key=world.bucket(x,y)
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
    if #self.food<self.foodTarget+748 then
        self.food[#self.food+1]={id=self:id(),x=x,y=y,tier=tier,expires=expires,cell=self.bucket(x//100,y//100)}
    end
end

local function move(w,s)
    if s.frozen or s.flying or s.cause then return end
    rules.turn(s,s.player~=nil)
    for _=1,s.boost and 2 or 1 do
        local h=s.body[1]
        table.insert(s.body,1,{x=(h.x+s.dx*4)%w.size,y=(h.y+s.dy*4)%w.size})
        s.moved=s.moved+1
        if #s.body>s.length then table.remove(s.body) end
    end
end

function World:step()
    self.time=self.time+1
    local tick=self.time
    local playerDied=false
    if tick%6==1 then
        while #self.snakes<self.minimum do self:spawn() end
        while #self.food<self.foodTarget do
            local r=math.random(100)
            self:feed(math.random()*self.size,math.random()*self.size,rules.foodTier(r))
        end
    end
    for _,s in ipairs(self.snakes) do
        combat.status(s,tick)
        if not s.player and not s.frozen and tick%6==1 then
            s.target=rules.forage(s,self.food,self.delta)
            if tick%30==1 then combat.bot(self,s) end
        end
        move(self,s)
    end
    combat.step(self)
    for _,s in ipairs(self.snakes) do
        if not s.flying and not s.protected and not s.armored and not s.frozen and not s.cause then
            local hit,other=rules.crashed(s,self.snakes,self.distance)
            if hit then
                if s.invincible then
                    combat.kill(self,s,other,"duel")
                    combat.kill(self,other,s,"duel")
                elseif s.mole then
                    if not other.mole then combat.kill(self,other,s,"mole") end
                else
                    combat.kill(self,s,other,"crash")
                end
            end
        end
    end
    local heads=nearby(self)
    for i=#self.food,1,-1 do
        local f=self.food[i]
        local candidates=heads[f.cell]
        if f.expires and f.expires<=tick then
            table.remove(self.food,i)
        elseif candidates then
            local kind=rules.foodTypes[f.tier]
            local best,winner=kind.reach2
            for _,s in ipairs(candidates) do
                local d=self.distance(s.body[1],f)
                if d<best then winner,best=s,d end
            end
            if winner then
                winner.score=winner.score+kind.points
                if winner.player then self.players[winner.player].scored=tick end
                winner.length=math.min(4096,winner.length+11*kind.points/10)
                if f.tier==4 then combat.berry(winner,tick) end
                table.remove(self.food,i)
            end
        end
    end
    for i=#self.snakes,1,-1 do
        local s=self.snakes[i]
        local p=s.player and self.players[s.player]
        if p then p.peak=math.max(p.peak,1+(#s.body-1)//11) end
        if s.cause then
            if p then
                playerDied=true
                p.snake,p.score,p.death,p.length,p.last=nil,s.score,tick,#s.body,s.body[1]
                p.cause,p.killer=s.cause,s.killer
            end
            for j=1,#s.body,11 do
                local pos=s.body[j]
                self:feed(pos.x,pos.y,math.random(2,3),tick+1800)
            end
            table.remove(self.snakes,i)
        end
    end
    return playerDied
end

function World:index()
    return self.mode~="legacy" and interest.index(self) or nil
end

-- Each viewer has a baseline. A jump or re-entry always replaces the trail;
-- the sample count can differ from elapsed ticks during boosts and freezes.
function World:snapshot(old,viewer,grid)
    local visible,food,shots
    if viewer and self.mode~="legacy" then
        visible,food,shots=interest.query(self,grid or self:index(),viewer)
    else food=self.food end
    local function quant(x) return math.floor(x*self.units+.5)%64000 end
    local function left(deadline) return deadline and math.max(0,deadline-self.time) or 0 end
    local now={tick=self.time,snakes={},food={}}
    local msg={tick=self.time,base=old and old.tick,snakes={},removed={},food={},eaten={},shots={}}
    -- Send only head positions outside the pilot's normal view.
    if viewer and viewer.snake and viewer.snake.flying then
        local markers={}
        for _,s in ipairs(self.snakes) do
            if s~=viewer.snake and not s.ghost then
                local h=s.body[1]
                markers[#markers+1]=string.pack(">I2I2",quant(h.x),quant(h.y))
            end
        end
        msg.orbit=table.concat(markers)
    end
    for _,s in ipairs(self.snakes) do
        if not visible or visible[s.id] then
            now.snakes[s.id]={moved=s.moved,jump=s.jump}
            local prev=old and old.snakes[s.id]
            local count=prev and s.moved-prev.moved or #s.body
            local fresh=not prev or prev.jump~=s.jump or count>=#s.body
            local points={}
            for i=fresh and #s.body or count,1,-1 do
                local p=s.body[i]
                points[#points+1]=string.pack(">I2I2",quant(p.x),quant(p.y))
            end
            msg.snakes[#msg.snakes+1]={id=s.id,bot=not s.player,score=s.score,length2=s.length*2,
                angle=math.floor(math.atan(s.dy,s.dx)*32768/math.pi+.5)%65536,
                role=s.role,boost=s.boost or false,jump=s.jump,frozen=left(s.thaw),shield=left(s.shield),
                passive=s.invincible and 1 or s.skill and left(s.skill.ends),immune=left(s.immune),
                fresh=fresh,points=table.concat(points)}
        end
    end
    for _,b in ipairs(shots or {}) do
        msg.shots[#msg.shots+1]={id=b.id,x=quant(b.x),y=quant(b.y),kind=b.kind,left=left(b.ends),
            angle=b.dx and math.floor(math.atan(b.dy,b.dx)*32768/math.pi+.5)%65536}
    end
    for _,f in ipairs(food) do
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
