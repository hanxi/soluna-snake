local soluna = require "soluna"
local file = require "soluna.file"
local task = require "ltask"
local g = assert(load(assert(file.load "game.lua"),"@game.lua","t"))()
local args = ...
local batch = args.batch
local cb = {}
soluna.set_window_title "Pebble"
local names={"base","bead","beadShade","eye","fruit","fruitShade","stick","stickShade","play","pause","retry"}
names[#names+1]="glow"
for i=0,12 do names[#names+1]="silk"..i end
for i=0,9 do names[#names+1]=tostring(i) end
local assets={}
for i,n in ipairs(names) do
    assets[i]={name=n,filename="art/"..n..".png",x=-0.5,y=-0.5}
end
local sprites=soluna.load_sprites(assets)
local scale,left,top
function cb.window_resize(w,h)
    scale=math.min(w/800,h/1100)
    left,top=(w-scale*800)/2,(h-scale*1100)/2
end
cb.window_resize(args.width,args.height)

local keys={[262]={1,0},[263]={-1,0},[264]={0,1},[265]={0,-1}}
keys[87],keys[65],keys[83],keys[68]=keys[265],keys[263],keys[264],keys[262]
function cb.key(k,state)
    if state~=1 then return end
    if keys[k] then g.turn(table.unpack(keys[k]))
    elseif k==32 or k==257 then g.toggle()
    elseif k==82 then g.reset() end
end

local dragging,mx,my=false,0,0
local sx,sy=0,0
function cb.touch_moved(x,y)
    if not dragging then return end
    x,y=(x-left)/scale-582,(y-top)/scale-894
    local r=math.sqrt(x*x+y*y)
    local k=math.min(1,50/math.max(1,r))
    sx,sy=x*k,y*k
    if r<15 then return end
    if math.abs(x)>math.abs(y) then g.turn(x>0 and 1 or -1,0)
    else g.turn(0,y>0 and 1 or -1) end
end
function cb.touch_begin(x,y)
    local u,v=(x-left)/scale,(y-top)/scale
    if (u-668)^2+(v-94)^2<52^2 then g.toggle()
    elseif (u-582)^2+(v-894)^2<145^2 then
        dragging=true
        cb.touch_moved(x,y)
    end
end
function cb.touch_end() dragging=false end
cb.touch_cancelled=cb.touch_end
function cb.mouse_move(x,y)
    mx,my=x,y
    cb.touch_moved(x,y)
end
function cb.mouse_button(b,state)
    if b~=0 then return end
    if state==1 then cb.touch_begin(mx,my) else cb.touch_end() end
end

local function draw(n,x,y,s)
    batch:layer(s or 1,x,y)
    batch:add(sprites[n])
    batch:layer()
end
local function digits(value,x,y,s)
    local str=tostring(value)
    for i=1,#str do draw(str:sub(i,i),x+(i-1)*65*s,y,s) end
end
-- Position on the cell trail. A quadratic blend rounds each corner
-- without shortening straight sections or moving the tail on growth.
local function point(t)
    local b=g.body
    local i=math.floor(t+.5)+1
    local p=b[i] or g.tail
    local a=b[i-1] or p
    local c=b[i+1] or g.tail or p
    local u=t-i+1.5
    local l,r=.5*(1-u)^2,.5*u*u
    return 92+44*(p[1]+l*(a[1]-p[1])+r*(c[1]-p[1])),
           174+44*(p[2]+l*(a[2]-p[2])+r*(c[2]-p[2]))
end

local function snake()
    local start=g.tail and 1-g.phase or 0
    local length=#g.body-1
    local samples={}
    local steps=length*12
    for i=0,steps do
        local d=i/12
        local x,y=point(start+d)
        local taper=math.min(1,(length-d)/2.9)
        local radius=5+15*math.sqrt(taper)+2*math.exp(-d*d*2)
        for _,m in ipairs(g.meals) do
            local delta=d-(m.age+g.phase-1)
            radius=radius+6*math.exp(-delta*delta*4)
        end
        samples[i+1]={x,y,radius}
    end
    -- Shade the entire silhouette in layers, keeping highlights continuous.
    if args.ribbon then
        args.ribbon(samples)
    else
        for i=1,#samples,6 do
            local p=samples[i]
            draw("beadShade",p[1],p[2],p[3]/22)
        end
        for j=0,12 do
            local t=j/12
            for _,p in ipairs(samples) do
                local s=p[3]
                draw("silk"..j,p[1]-s*t*.26,p[2]-s*t*.44,s*(1-.67*t)/32)
            end
        end
    end
    for _,m in ipairs(g.meals) do
        local d=m.age+g.phase-1
        local x,y=92+44*m.x,174+44*m.y
        if d<-.52 then
            draw("fruitShade",x,y)
            draw("fruit",x,y-2)
        else
            local fade=math.max(0,math.min(1,(length-d)*1.6))
            if fade>0 then
                if args.glow then args.glow(x,y,fade)
                else draw("glow",x,y,.54*fade) end
            end
        end
    end
    local h=samples[1]
    local x,y=point(start+.22)
    local dx,dy=h[1]-x,h[2]-y
    local norm=math.max(.001,math.sqrt(dx*dx+dy*dy))
    dx,dy=dx/norm,dy/norm
    for side=-1,1,2 do
        draw("eye",h[1]+8*dx+side*8*dy,h[2]+8*dy-side*8*dx,.8)
    end
end

local _,last=task.now()
function cb.frame()
    local _,now=task.now()
    local dt=math.min(0.1,(now-last)/100)
    last=now
    g.update(dt)
    if not dragging then
        local k=math.exp(-18*dt)
        sx,sy=sx*k,sy*k
    end
    batch:layer(scale,left,top)
    draw("base",400,550)
    draw(({ready="play",paused="play",run="pause"})[g.state] or "retry",668,94)
    digits(g.score,133,899,1)
    digits(g.best,228,986,.27)
    draw("stickShade",582+sx,894+sy)
    draw("stick",582+sx,894+sy)
    if g.food then
        local x,y=92+44*g.food[1],174+44*g.food[2]
        draw("fruitShade",x,y)
        draw("fruit",x,y-2,1+.055*math.sin(now*.05))
    end
    snake()
    batch:layer()
end
return cb
