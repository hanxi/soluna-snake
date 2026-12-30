local soluna = require "soluna"
local file = require "soluna.file"
local task = require "ltask"
local g = assert(load(assert(file.load "game.lua"),"@game.lua","t"))()
local args = ...
local batch = args.batch
local cb = {}
soluna.set_window_title "Pebble"
local audioOK=pcall(soluna.load_sounds,"art/sounds.dl")
local function sound(name)
    if name and audioOK then soluna.play_sound(name) end
end
local function toggle()
    g.toggle()
    sound("tap")
end
local names={"base","bead","beadShade","eye","fruit","fruitShade","play","pause","retry"}
names[#names+1]="glow"
for i=0,12 do names[#names+1]="silk"..i end
for i=0,9 do names[#names+1]=tostring(i) end
local image=require "soluna.image"
local padded={}
local assets={}
for i,n in ipairs(names) do
    local path="art/"..n..".png"
    if n:match("^silk") then
        local data,w,h=image.load(assert(file.load(path)))
        -- Keep the transparent sampling margin when Soluna crops the atlas.
        -- Two opposite corner pixels at 1/255 alpha preserve the full bounds.
        data=data:sub(1,3).."\1"..data:sub(5,-2).."\1"
        path="@"..n
        padded[#padded+1]={filename=path,content=data,w=w,h=h}
    end
    assets[i]={name=n,filename=path,x=-0.5,y=-0.5}
end
-- Overlap low-opacity shadows along the centerline instead of stamping
-- full-strength bead shadows at half-cell intervals.
local shade,w,h=image.load(assert(file.load("art/beadShade.png")))
local pixels={}
for i=1,#shade,4 do
    pixels[#pixels+1]=string.char(52,72,109,math.floor(shade:byte(i+3)*.26+.5))
end
padded[#padded+1]={filename="@shadow",content=table.concat(pixels),w=w,h=h}
assets[#assets+1]={name="shadow",filename="@shadow",x=-.5,y=-.5}
-- Flat annular thumb pad. Leave the middle transparent so the well
-- remains stationary while the rim and its cast shadow move together.
local function texture(name,size,pixel)
    local rows={}
    for y=1,size do
        local row={}
        for x=1,size do
            row[x]=pixel(x-(size+1)/2,y-(size+1)/2)
        end
        rows[y]=table.concat(row)
    end
    padded[#padded+1]={filename="@"..name,content=table.concat(rows),w=size,h=size}
    assets[#assets+1]={name=name,filename="@"..name,x=-.5,y=-.5}
end
local function byte(x)
    return math.min(255,math.max(0,math.floor(x+.5)))
end
texture("padShadow",224,function(x,y)
    local d=math.sqrt((x-7)^2+(y-10)^2)
    local a=108*math.exp(-.5*((d-59)/13)^2)
    return string.char(49,67,102,byte(a))
end)
texture("pad",156,function(x,y)
    local r=math.sqrt(x*x+y*y)
    local edge=math.min(73-r,r-46)
    local light=-(x*.6+y*.8)/73
    local bevel=light*(r>59 and 32 or -32)*math.exp(-math.abs(edge)/1.4)
    local tint=light*13+bevel
    return string.char(byte(230+tint),byte(235+tint),byte(244+tint),byte(255*(edge+.5)))
end)
texture("direction",24,function(x,y)
    local edge=math.min(x+6.5,7.5-x-1.42*math.abs(y))
    return string.char(255,122,72,byte(255*(edge+.5)))
end)
soluna.preload(padded)
local sprites=soluna.load_sprites(assets)
local scale,left,top
function cb.window_resize(w,h)
    scale=math.min(w/800,h/1100)
    left,top=(w-scale*800)/2,(h-scale*1100)/2
end
cb.window_resize(args.width,args.height)

local keys={[262]={1,0},[263]={-1,0},[264]={0,1},[265]={0,-1}}
keys[87],keys[65],keys[83],keys[68]=keys[265],keys[263],keys[264],keys[262]
local held={}
function cb.key(k,state)
    if state~=1 then held[k]=nil; return end
    if held[k] then return end
    held[k]=true
    if keys[k] then g.turn(table.unpack(keys[k]))
    elseif k==32 or k==257 then toggle()
    elseif k==82 then g.reset() end
end

local dragging,mx,my=false,0,0
local sx,sy=0,0
local axis,stickX,stickY,swipeX,swipeY
function cb.touch_moved(x,y)
    if swipeX then
        local dx,dy=(x-swipeX)/scale,(y-swipeY)/scale
        if math.max(math.abs(dx),math.abs(dy))>=32 then
            if math.abs(dx)>math.abs(dy) then g.turn(dx>0 and 1 or -1,0)
            else g.turn(0,dy>0 and 1 or -1) end
            swipeX,swipeY=x,y
        end
        return
    end
    if not dragging then return end
    x,y=(x-left)/scale-582,(y-top)/scale-894
    local r=math.sqrt(x*x+y*y)
    local k=math.min(1,20/math.max(1,r))
    sx,sy=x*k,y*k
    axis=g.axis(x,y,axis)
    if not axis then stickX,stickY=nil,nil; return end
    local dx=axis=="x" and (x>0 and 1 or -1) or 0
    local dy=axis=="y" and (y>0 and 1 or -1) or 0
    if dx==stickX and dy==stickY then return end
    stickX,stickY=dx,dy
    g.steer(dx,dy)
end
function cb.touch_begin(x,y)
    local u,v=(x-left)/scale,(y-top)/scale
    if (u-668)^2+(v-94)^2<52^2 then toggle()
    elseif u>66 and u<734 and v>148 and v<728 then swipeX,swipeY=x,y
    elseif (u-582)^2+(v-894)^2<145^2 then
        dragging=true
        cb.touch_moved(x,y)
    end
end
function cb.touch_end()
    dragging=false
    axis,stickX,stickY,swipeX,swipeY=nil,nil,nil,nil,nil
end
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
    for i=1,#samples,2 do
        local p=samples[i]
        draw("shadow",p[1],p[2]+1,p[3]/21)
    end
    for j=0,12 do
        local t=j/12
        for _,p in ipairs(samples) do
            local s=p[3]
            draw("silk"..j,p[1]-s*t*.26,p[2]-s*t*.44,s*(1-.67*t)/32)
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
                draw("glow",x,y,.54*fade)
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

local function clamp(t)
    return math.min(1,math.max(0,t))
end

-- Send a ripple down the trail. Each bead hops away from its own
-- position, lands with a shorter bounce, then shrinks into the board.
local function scatter()
    local count=#g.body
    for pass=1,2 do
        for i=1,count do
            local u=(i-1)/(count-1)
            local age=math.max(0,g.death-.13*u)
            local t=clamp(age/.86)
            local x,y=point(i-1)
            local angle=i*2.4
            local travel=1-(1-t)^3
            x=math.max(92,math.min(708,x+math.cos(angle)*16*travel))
            y=math.max(174,math.min(702,y+math.sin(angle)*14*travel))
            local hop=math.abs(math.sin(t*math.pi*2.4))*(1-t)^2*28
            local size=(1-.24*u)*(1-clamp((t-.44+.22*u)/.55)^2)
            if size>.01 then
                if pass==1 then
                    draw("beadShade",x,y,size*(1-hop/65))
                else
                    draw("bead",x,y-hop,size)
                end
            end
        end
    end
end

local _,last=task.now()
function cb.frame()
    local _,now=task.now()
    local dt=math.min(0.1,(now-last)/100)
    last=now
    sound(g.update(dt))
    if not dragging then
        local k=math.exp(-18*dt)
        sx,sy=sx*k,sy*k
    end
    batch:layer(scale,left,top)
    draw("base",400,550)
    draw(({ready="play",paused="play",run="pause"})[g.state] or "retry",668,94)
    local score=g.score
    if g.death then
        local t=clamp((g.death-.16)/.82)
        score=math.floor(score*(1-t*t*(3-2*t))+.5)
    end
    digits(score,133,899,1)
    digits(g.best,228,986,.27)
    if stickX then
        batch:layer(1,math.atan(stickY,stickX),582+102*stickX,894+102*stickY)
        batch:add(sprites.direction)
        batch:layer()
    end
    draw("padShadow",582+sx,894+sy)
    draw("pad",582+sx,894+sy)
    if g.food then
        local x,y=92+44*g.food[1],174+44*g.food[2]
        local size=g.death and clamp(1-g.death*5) or 1
        if g.arrival then size=clamp((g.arrival-.16)/.26) end
        if size>0 then
            draw("fruitShade",x,y,size)
            draw("fruit",x,y-2,size*(1+.055*math.sin(now*.05)))
        end
    end
    if g.death and g.death>.07 then
        scatter()
    elseif g.arrival then
        local s=1-(1-clamp(g.arrival/.28))^3
        if s>0 then
            batch:layer(s,400*(1-s),438*(1-s))
            snake()
            batch:layer()
        end
    else
        snake()
    end
    batch:layer()
end
return cb
