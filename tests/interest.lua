local World=require "shared.world"
local interest=require "shared.interest"
local globe=require "client.globe"
local rules=require "shared.rules"
math.randomseed(88)
local w=World.new(0,16,"classic")
local me=w:spawn(1)
local other=w:spawn(2)
local remote=w:spawn(3)
local p=w.players[1]
local function place(s,x,y,a,n)
    local t=rules.snake(x,y,a or 0,n or 4)
    s.body,s.length,s.dx,s.dy=t.body,t.length,t.dx,t.dy
end
place(me,7994,7990)
place(other,6,13)
place(remote,3500,3720)
w:feed(10,14,3)
w:feed(1,7980,1)
w:feed(4000,13,4)
local first,base=w:snapshot(nil,p,w:index())
assert(#first.food==2 and #first.snakes==2 and first.snakes[2].id==other.id)
assert(w.units==8 and w.size==8000 and first.food[1].x%8==0)
local px,py=globe.project(6,13,me.body[1],w.size)
assert(px>0 and py>0 and px<4 and py<6)
assert(not globe.project(3995,13,me.body[1],w.size))
place(me,4000,5200)
local moved,base2=w:snapshot(base,p,w:index())
assert(#moved.removed==1 and moved.removed[1]==other.id and #moved.eaten==2)
assert(#moved.food==0 and #moved.snakes==1)
place(me,5,6)
local back,base3=w:snapshot(base2,p,w:index())
assert(#back.snakes==2 and back.snakes[2].fresh and #back.food==2)
-- A nearby tail is relevant even with the head outside the interest grid.
place(other,2010,30,0,49)
local trail=w:snapshot(nil,p,w:index())
assert(#trail.snakes==2 and #trail.snakes[2].points==#other.body*4)
-- Only the last point is in range. The preceding sample is at x=800
-- in the next grid cell, two pixels beyond the edge of the globe.
place(me,158,30)
place(other,928,30)
assert(other.body[#other.body].x==796)
assert(#w:snapshot(nil,p,w:index()).snakes==2)
local marks=0
globe.draw({layer=function() end},function(icon)
    if icon=="enemy" then marks=marks+1 end
end,{player=me,life=me.id,width=w.size,trails={[other.id]=other},items={}},800,800)
assert(marks==1)
place(me,5,6)
assert(interest.viewport(8000,400).x==1600 and interest.viewport(8000,8000).y==400)
place(other,1350,50)
local narrow=w:snapshot(base3,p,w:index())
assert(#narrow.snakes==1)
p.view=interest.viewport(1400,400)
local wide=w:snapshot(nil,p,w:index())
assert(#wide.snakes==2)
-- Sampling, wrapped cell keys and filtered full snapshots on a populated map.
w:step()
assert(#w.food>=5190)
local snap=w:snapshot(nil,p,w:index())
assert(#snap.food>100 and #snap.food<#w.food/6)
local seen={}
for _,food in ipairs(snap.food) do assert(not seen[food.id]) seen[food.id]=true end
print(("8000x8000 AOI, edges, globe, tail, re-entry and resize passed (%d of %d food)"):format(#snap.food,#w.food))
