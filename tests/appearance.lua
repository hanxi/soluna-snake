local look=require "client.appearance"

-- Record draw calls without opening a window. Include the menu's denser
-- sampling and gaps in online trails whose head isn't on screen.
local batch,shown,depth={},{},0
function batch:layer(scale,angle,x,y)
    if not scale then depth=depth-1 return end
    assert(scale>0 and angle==angle)
    depth=depth+1
    self.x,self.y,self.angle=x,y,angle
end
local function draw(name,x,y,scale)
    local list=shown[name] or {}
    shown[name]=list
    list[#list+1]={x=depth>0 and batch.x or x,y=depth>0 and batch.y or y,scale=scale}
end
local function pattern(skin,step,include)
    local points={}
    for i=0,60*step do
        if not include or include(i) then
            points[#points+1]={index=i+1,x=-4*i/step,y=0,r=20}
        end
    end
    shown={}
    look.pattern(batch,draw,points,#points,skin,step)
    assert(depth==0)
    return shown
end
local player=pattern(1,1)
local menu=pattern(1,2)
assert(#player.scarf==1 and player.scarf[1].x==menu.scarf[1].x)
assert(#player.lagoon>=2 and #menu.lagoon==#player.lagoon)
for i,p in ipairs(player.lagoon) do
    assert(p.x<player.scarf[1].x and p.x==menu.lagoon[i].x)
end

local other=pattern(3,1)
local function include(i) return i>=10 and (i<=16 or i>=38) end
local clipped=pattern(3,1,include)
assert(not clipped.scarf and not clipped.lagoon)
local n=0
for _,spot in ipairs(other.spots) do
    if include(-spot.x/4) then
        n=n+1
        assert(clipped.spots[n].x==spot.x)
    end
end
assert(n>=2 and n==#clipped.spots)

-- A single visible point is enough for a face, never a detached scarf.
local point={index=1,x=16,y=4,r=look.head[1]}
shown={}
look.pattern(batch,draw,{point},1,1,1)
assert(not next(shown))
for _,a in ipairs{0,math.pi/2,math.pi,-math.pi/2} do
    local s={dx=math.cos(a),dy=math.sin(a)}
    look.face(batch,draw,point,s,0,1,false)
    assert(math.abs(batch.angle-a)<1e-6 and depth==0)
end
assert(#shown.face==4 and #shown.tongue==4)
print("snake markings, clipped trails, scarf and face orientation passed")
