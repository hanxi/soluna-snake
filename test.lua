local g=dofile("game.lua")
g.turn(-1,0)
assert(g.state=="ready")
g.toggle()
local function step()
    for i=1,10 do
        local head=g.body[1]
        g.update(.05)
        if head~=g.body[1] or g.state~="run" then return end
    end
    error("no movement")
end
for i=1,4 do step() end
assert(g.score==10 and #g.body==5)
g.toggle()
step()
assert(g.state=="paused" and g.body[1][1]==11)
g.toggle()
for i=1,4 do step() end
assert(g.state=="over")
g.toggle()
assert(g.score==0 and g.best>=10 and g.state=="run")
g.body={{2,2},{2,3},{1,3},{1,2},{0,2}}
g.dx,g.dy=0,-1
g.turn(-1,0)
step()
assert(g.state=="over")
print("OK")

g.reset()
g.toggle()
for i=1,4 do step() end
assert(#g.meals==1 and g.meals[1].x==11)
g.toggle()
g.update(.1)
assert(g.meals[1].age==0)
g.toggle()
g.food={0,0}
g.turn(0,-1)
for i=1,4 do step() end
assert(g.meals[1].age==4)
g.reset()
assert(#g.meals==0)
print("Swallow OK")

assert(g.axis(7,6)==nil)
assert(g.axis(40,41,"x")=="x")
assert(g.axis(40,56,"x")=="y")
assert(g.axis(41,40,"y")=="y")
g.steer(0,-1)
g.steer(0,1)
g.update(.01)
assert(g.body[1][2]==7 and #g.turns==0)
g.turn(-1,0)
g.turn(0,-1)
step()
assert(g.dx==-1)
step()
assert(g.dy==-1)
g.turn(-1,0)
g.toggle()
assert(#g.turns==0)
print("Controls OK")

g.reset()
g.toggle()
g.food={8,6}
assert(g.update(.01)=="bite")
g.food={0,0}
for i=1,6 do step() end
assert(g.body[1][1]==14 and g.score==10)
local cue
for i=1,10 do
    cue=g.update(.05)
    if cue then break end
end
assert(cue=="burst" and g.death==0)
for i=1,12 do assert(g.update(.1)==nil) end
assert(g.state=="ready" and g.score==0 and g.best>=10 and not g.death)
g.turn(0,-1)
assert(g.update(.01)=="tap" and not g.arrival)
print("Effects OK")
