local catalog=require "shared.catalog"
local M={}

function M.spawn(world,s,p,role)
    s.role=role
    if world.mode=="legacy" or world.mode=="classic" then return end
    local cfg=catalog.roles[role]
    if not p.skill then
        p.skill={level=0,uses=cfg.uses or 0,ready=0,ends=world.time+(cfg.duration or 0)*60}
    end
    s.skill=p.skill
    if p.revives>0 then s.shield=world.time+60*catalog.shield end
end

function M.berry(s,now)
    local skill=s.skill
    if not skill or s.role==9 or s.role==10 or s.role==11 then return end
    skill.level=skill.level+1
    if skill.level<catalog.skillLevels then return end
    skill.level=0
    local cfg=catalog.roles[s.role]
    if cfg.uses then
        skill.uses=skill.uses+1
    elseif cfg.duration then
        skill.ends=math.max(now,skill.ends)+cfg.duration*60
        M.status(s,now)
    else
        s.length=math.min(4096,s.length+11)
    end
end

function M.status(s,now)
    local active=s.skill and s.skill.ends>now
    s.mole=active and s.role==9
    s.ghost=active and s.role==7
    s.armored=active and s.role==2
    s.protected=(s.shield or 0)>now
    s.frozen=(s.thaw or 0)>now
    s.passable=s.flying or s.ghost or s.protected
end

local function move(w,p,x,y)
    p.x,p.y=(p.x+x)%w.size,(p.y+y)%w.size
end

local function blink(w,s,x,y,view)
    if not x or not y or x<0 or x>=w.size or y<0 or y>=w.size then return false end
    local dx,dy=w.delta(x-s.body[1].x),w.delta(y-s.body[1].y)
    if math.abs(dx)>view.x or math.abs(dy)>view.y or dx*dx+dy*dy<40^2 then return false end
    -- Check the translated trail, including the tail. Sample short blocks with
    -- a conservative broad phase and only inspect nearby points exactly.
    for _,other in ipairs(w.snakes) do
        if other~=s and not other.passable then
            local i=1
            while i<=#s.body do
                local a=s.body[i]
                local target={x=a.x+dx,y=a.y+dy}
                local j,closest=1,math.huge
                while j<=#other.body do
                    local d=math.sqrt(w.distance(target,other.body[j]))
                    if d<40 then return false end
                    local skip=math.max(1,math.floor((d-40)/8))
                    closest=math.min(closest,d-4*(skip-1))
                    j=j+skip
                end
                i=i+math.max(1,math.floor((closest-40)/4))
            end
        end
    end
    for _,point in ipairs(s.body) do move(w,point,dx,dy) end
    s.jump=s.jump+1
    return true
end

local function absorbGrapes(w,s)
    local grapes={}
    for _,f in ipairs(w.food) do
        if f.tier==3 and (not f.expires or f.expires>w.time) then
            grapes[#grapes+1]={food=f,d=w.distance(s.body[1],f)}
        end
    end
    table.sort(grapes,function(a,b) return a.d<b.d end)
    local taken={}
    for i=1,math.min(500,#grapes) do taken[grapes[i].food]=true end
    local n=0
    for _,f in ipairs(w.food) do
        if not taken[f] then
            n=n+1
            w.food[n]=f
        end
    end
    for i=#w.food,n+1,-1 do w.food[i]=nil end
end

function M.cast(w,s,target,view)
    local skill=s and s.skill
    if not skill or skill.uses==0 then return "EMPTY" end
    if s.frozen then return "FROZEN" end
    if s.protected then return "SHIELD" end
    if skill.ready>w.time then return "COOLDOWN" end
    if s.role==11 then
        if not s.flying then
            s.flying=true
            M.status(s,w.time)
            return
        end
        s.flying=false
        skill.uses=0
        for _,other in ipairs(w.snakes) do
            if other~=s then M.kill(w,other,s,"airstrike") end
        end
        w.shots={}
        s.shield=w.time+60
        M.status(s,w.time)
        return
    elseif s.role==10 then
        s.invincible=true
        return
    elseif s.role==9 then
        absorbGrapes(w,s)
        skill.ends=w.time+catalog.roles[s.role].cooldown*60
        M.status(s,w.time)
    elseif s.role==3 then
        if not blink(w,s,target.x,target.y,view) then return "TARGET" end
    else
        local h=s.body[1]
        w.shots[#w.shots+1]={id=w:id(),kind=s.role,owner=s,x=h.x,y=h.y,dx=s.dx,dy=s.dy,
            born=w.time,ends=w.time+(s.role==5 and 90 or 72)}
    end
    skill.uses=skill.uses-1
    skill.ready=w.time+catalog.roles[s.role].cooldown*60
end

-- AI uses the same validation, charges and cooldowns as a human.
function M.bot(w,s)
    if s.invincible or not s.skill or s.skill.uses==0 or s.skill.ready>w.time or math.random(4)~=1 then return end
    local h=s.body[1]
    for _,other in ipairs(w.snakes) do
        if other~=s and not other.passable then
            local o=other.body[1]
            local x,y=w.delta(o.x-h.x),w.delta(o.y-h.y)
            local forward=x*s.dx+y*s.dy
            if s.role==3 and x*x+y*y<160^2 then
                return M.cast(w,s,{x=(h.x+360*s.dx)%w.size,y=(h.y+360*s.dy)%w.size},{x=400,y=400})
            elseif s.role~=3 and forward>0 and forward<560 and math.abs(x*s.dy-y*s.dx)<70 then
                return M.cast(w,s)
            end
        end
    end
end

local function hits(w,shot,s,radius)
    local i=1
    while i<=#s.body do
        local d=math.sqrt(w.distance(shot,s.body[i]))
        if d<=radius then return true end
        i=i+math.max(1,math.floor((d-radius)/4))
    end
end

function M.kill(w,s,killer,cause)
    if s.cause or (s.invincible and cause~="duel") then return end
    s.cause=cause
    s.killer=killer and killer.role
    local p=killer and killer.player and w.players[killer.player]
    if p and p.snake==killer and killer~=s then p.kills=p.kills+1 end
end

-- Halve the angular offset each generation to spread the peas across a fan.
local function splitPea(w,b,generation)
    local angle=math.atan(b.dy,b.dx)
    local offset=0.6/2^(generation-1)
    b.dx,b.dy=math.cos(angle-offset),math.sin(angle-offset)
    w.shots[#w.shots+1]={id=w:id(),kind=b.kind,owner=b.owner,x=b.x,y=b.y,
        dx=math.cos(angle+offset),dy=math.sin(angle+offset),born=b.born,ends=b.ends}
end

function M.step(w)
    for i=#w.shots,1,-1 do
        local b=w.shots[i]
        local bomb=b.kind==5
        local age=w.time-b.born
        local remove=w.time>=b.ends
        if not bomb or age<=30 then
            local speed=bomb and 10 or 14
            move(w,b,b.dx*speed,b.dy*speed)
        end
        if not bomb or remove then
            for _,s in ipairs(w.snakes) do
                if s~=b.owner and (not b.owner.player or s.player~=b.owner.player)
                    and not s.passable and not s.mole and not s.invincible and not s.cause and hits(w,b,s,bomb and catalog.bombRadius+19 or 31) then
                    if b.kind==6 then
                        if (s.immune or 0)<=w.time then
                            s.thaw=w.time+catalog.freeze*60
                            s.immune=s.thaw+catalog.thaw*60
                            s.boost,s.frozen=false,true
                        end
                    else
                        M.kill(w,s,b.owner,bomb and "bomb" or b.kind==8 and "pea" or "fire")
                    end
                    if not bomb then remove=true break end
                end
            end
        end
        if not remove and b.kind==8 and age>0 and age%6==0 and age<=42 then
            splitPea(w,b,age//6)
        end
        if remove then
            if bomb then
                w.blasts[#w.blasts+1]={id=b.id,x=b.x,y=b.y,kind=catalog.blastKind,ends=w.time+18}
            end
            table.remove(w.shots,i)
        end
    end
    for i=#w.blasts,1,-1 do
        if w.blasts[i].ends<=w.time then table.remove(w.blasts,i) end
    end
end
return M
