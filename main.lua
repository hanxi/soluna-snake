local soluna = require "soluna"
local file = require "soluna.file"
local task = require "ltask"
package.path="./?.lua;./3rd/soluna-net/?.lua;./3rd/soluna-sproto/?.lua;"..package.path
local offline=assert(load(assert(file.load "game.lua"),"@game.lua","t"))()
local g=offline
local endpoint=os.getenv("SNAKE_WS") or (file.exist("endpoint.txt") and file.load("endpoint.txt"))
local menu=require "client.menu"
local globe=require "client.globe"
local appearance=require "client.appearance"
local social=endpoint and require "client.social"
local account,lobby,ui,hud
local choosing,failure=true,0
if endpoint then
    local ok,result=pcall(require("client.start"),endpoint)
    if ok then
        account=result
        ui=require "client.ui"
        lobby=require("client.lobby")(account)
        hud=require "client.hud"
    else
        endpoint,failure=nil,4
    end
end
local args = ...
local batch = args.batch
local cb = {}
soluna.set_window_title "贪吃蛇大冒险"
local audioOK=pcall(soluna.load_sounds,"art/sounds.dl")
local function sound(name)
    if name and audioOK then soluna.play_sound(name) end
end
local function toggle()
    g.toggle()
    sound("tap")
end
local fruits={"orange","pear","grapes","berry"}
local names={
    "bead","beadShade","fruitShade","face","blink","grin","wink","tongue","scarf","lagoon","spots",
    "globe","enemy","morsel","pointer",
    "play","pause","retry","online","offline","nickname","home","button","github","score","joining","unavailable","wordmark",
}
for _,name in ipairs(fruits) do names[#names+1]=name end
if endpoint then
    for _,n in ipairs{"coin","plus","chev","book","cup","spark","vs","classic","padIcon","boost","aura",
        "mole","bubble","frost","warning","nova"} do
        names[#names+1]=n
    end
    for i=1,#require("shared.catalog").roles do
        names[#names+1]="power"..i
        if i>1 then names[#names+1]="hat"..i end
    end
end
for i=0,9 do names[#names+1]=tostring(i) end
local image=require "soluna.image"
local padded={}
local assets={}
local small={}
for i,n in ipairs(names) do
    local path="art/"..n..".png"
    assets[i]={name=n,filename=path,x=-0.5,y=-0.5}
end
-- The atlas uses bilinear sampling without mipmaps. Filter the 3x artwork
-- once before packing it, so the small eyes and markings don't shimmer.
if not args.trail and image.resize then
    local function downsample(name,factor)
        local data,w,h=image.load(assert(file.load("art/"..name..".png")))
        data,w,h=image.resize(data,w,h,1/factor)
        local id="small_"..name
        small[name]={id=id,factor=factor}
        padded[#padded+1]={filename="@"..id,content=data,w=w,h=h}
        assets[#assets+1]={name=id,filename="@"..id,x=-.5,y=-.5}
    end
    for _,n in ipairs{"face","blink","tongue","scarf","lagoon","spots"} do downsample(n,3) end
    for _,n in ipairs{"wordmark","online","offline","home","github","score"} do downsample(n,2) end
    for _,name in ipairs(fruits) do downsample(name,2) end
    for i=0,9 do downsample(tostring(i),2) end
end
-- Overlap low-opacity shadows along the centerline instead of stamping
-- full-strength bead shadows at half-cell intervals.
if not args.trail then
    local shade,w,h=image.load(assert(file.load("art/beadShade.png")))
    local pixels={}
    for i=1,#shade,4 do
        pixels[#pixels+1]=string.char(52,72,109,math.floor(shade:byte(i+3)*.26+.5))
    end
    padded[#padded+1]={filename="@shadow",content=table.concat(pixels),w=w,h=h}
    assets[#assets+1]={name="shadow",filename="@shadow",x=-.5,y=-.5}
end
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
-- All pearl layers share one alpha mask. Canvas only needs their colors.
local skins,smallSkins={},{}
local silkMask,mw,mh
if not args.trail then
    silkMask,mw,mh=image.load(assert(file.load("art/silk.png")))
end
local function pearls(list,prefix,mask,w,h)
    -- Preserve the sampling margin when the atlas trims transparency.
    if mask then mask=mask:sub(1,3).."\1"..mask:sub(5,-2).."\1" end
    for id,palette in ipairs(appearance.palette) do
        local skin={}
        list[id]=skin
        for layer=0,12,id==1 and 1 or 2 do
            local name=prefix..id.."_"..layer
            local rgb=appearance.color(palette,layer/12)
            local content=mask and mask:gsub("...(.)",function(alpha) return rgb..alpha end) or rgb.."\255"
            padded[#padded+1]={filename="@"..name,content=content,w=w or 1,h=h or 1}
            assets[#assets+1]={name=name,filename="@"..name,x=-.5,y=-.5}
            skin[#skin+1]=name
        end
    end
end
pearls(skins,"silk",silkMask,mw,mh)
if silkMask and image.resize then pearls(smallSkins,"fine",image.resize(silkMask,mw,mh,.5)) end
texture("halo",80,function(x,y)
    local fade=math.max(0,1-math.sqrt(x*x+y*y)/40)
    return string.char(255,154,74,byte(150*fade*fade))
end)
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
texture("well",256,function(x,y)
    local r=math.sqrt(x*x+y*y)
    local light=(x+y)*.12
    local v=light*math.exp(-math.abs(115-r)/9)
    return string.char(byte(211+v),byte(220+v),byte(234+v),byte(215*(116-r)))
end)
texture("dot",8,function(x,y)
    return string.char(132,153,186,byte(100*(3-math.sqrt(x*x+y*y))))
end)
soluna.preload(padded)
local sprites=soluna.load_sprites(assets)
local scale,width,height,cx,cy,padY
function cb.window_resize(w,h)
    if w<=0 or h<=0 then return end
    scale=math.min(w,h)/800
    width,height=w/scale,h/scale
    cx,cy=width/2,height/2
    padY=height-158
    g.viewport(cx,cy)
end
cb.window_resize(args.width,args.height)

local dragging,mx,my=false,0,0
local sx,sy=0,0
local swipeX,swipeY,pressed
local function leave()
    pressed=nil
    if g~=offline then g.close() end
    g=offline
    g.viewport(cx,cy)
    g.reset()
    dragging,swipeX,swipeY,sx,sy=false,nil,nil,0,0
    choosing=true
    if lobby then
        lobby.home()
        if account.ready then account.request("profile") end
    end
end
local function choose(mode,role)
    if not mode then return end
    pressed=nil
    failure=0
    sound("tap")
    if mode=="github" then
        require("soluna.url").open("https://github.com/hanxi/soluna-snake")
    elseif mode=="offline" then
        choosing=false
        g.toggle()
    elseif account and account.ready then
        if g~=offline then g.close() end
        lobby.home()
        g,choosing=account.play(mode,role),false
        g.viewport(cx,cy)
    end
end

local keys={[262]={1,0},[263]={-1,0},[264]={0,1},[265]={0,-1}}
keys[87],keys[65],keys[83],keys[68]=keys[265],keys[263],keys[264],keys[262]
local held={}
local function act(action)
    if not action then return end
    if choosing or lobby and lobby.page=="pay" then
        if lobby then
            local mode,role=lobby.act(action)
            if mode then choose(mode,role) else sound("tap") end
        else choose(action) end
    elseif action=="home" then leave() sound("tap")
    elseif action=="board" then g.expanded=not g.expanded sound("tap")
    elseif action=="toggle" then toggle()
    elseif action=="again" then choose(g.mode,g.role)
    elseif action=="network" then
        g.showNetwork=not g.showNetwork
        if g.showNetwork and width<960 and height<920 then g.largeMap=false end
    elseif action=="map" then
        g.largeMap=not g.largeMap
        if g.largeMap and width<960 and height<920 then g.showNetwork=false end
    elseif action=="cast" then g.cast() sound("tap")
    elseif action=="speed" then g.speed(not g.boost)
    elseif action=="coins" then lobby.pay("death")
    elseif action=="revive" then toggle()
    elseif action=="finish" then g.finish() end
end
function cb.char(value)
    if choosing and social then social.char(value) end
end
function cb.key(k,state)
    if choosing and social and social.key(k,state) then return end
    if state~=1 then
        held[k]=nil
        if (k==340 or k==344) and g~=offline then g.speed(false) end
        return
    end
    if held[k] then return end
    held[k]=true
    if choosing then
        if lobby and lobby.page~="home" then
            if k==256 then act("back")
            elseif lobby.page=="shop" and (k==262 or k==263) then act(k==262 and "next" or "prev") end
        elseif k==79 and lobby then act("classic")
        elseif k==257 and lobby and account.ready then act("battle")
        elseif k==32 or k==257 then choose("offline")
        elseif keys[k] then choose("offline") g.steer(table.unpack(keys[k])) end
    elseif lobby and lobby.page=="pay" then
        if k==256 then act("back") end
    elseif k==78 and g~=offline and g.state=="run" then act("network")
    elseif k==256 and g.aim then g.aim=false
    elseif (k==256 or k==79) and g.dead and not g.result then g.finish()
    elseif k==256 or k==79 then leave()
    elseif keys[k] then g.steer(table.unpack(keys[k]))
    elseif g~=offline and (k==340 or k==344) then g.speed(true)
    elseif k==32 or k==257 then
        if g==offline then toggle()
        elseif g.result then act("again")
        elseif g.dead then act("finish")
        elseif g.mode~="classic" and g.stats.uses and g.stats.uses>0 then act("cast") end
    elseif k==82 then
        if g==offline then g.reset()
        elseif g.dead and g.mode=="battle" and not g.result then act("revive")
        else leave() end
    end
end

local function hit(x,y)
    local u,v=x/scale,y/scale
    if choosing then
        if ui then return ui.hit(u,v) end
        return menu.hit(u,v,width,height,false)
    end
    if not g.dead and g.state~="connecting" and globe.hit(g,width,height,u,v) then return "map" end
    if g~=offline then
        local target=ui.hit(u,v)
        if target then return target end
        if g.dead then return end
        if social.hit(g,u,v,width,height) then return "board" end
        if g.aim then return "target" end
        return
    end
    if (u-width+76)^2+(v-76)^2<54^2 then return "home" end
    if (u-width+192)^2+(v-76)^2<54^2 then return "toggle" end
end
function cb.touch_moved(x,y)
    if pressed and hit(x,y)~=pressed then pressed=nil end
    if choosing then return end
    if swipeX then
        local dx,dy=x-swipeX,y-swipeY
        if dx*dx+dy*dy>(24*scale)^2 then
            g.steer(dx,dy)
            swipeX,swipeY=x,y
        end
    elseif dragging then
        x,y=x/scale-cx,y/scale-padY
        local r=math.sqrt(x*x+y*y)
        local k=math.min(1,42/math.max(1,r))
        sx,sy=x*k,y*k
        if r>10 then g.steer(x,y) end
    end
end
-- A second finger may cast or toggle speed while the first holds the stick.
function cb.secondary(x,y)
    if choosing or g==offline or g.state~="run" then return end
    local action=hit(x,y)
    if action=="target" then g.cast(x/scale-cx,y/scale-cy)
    elseif action=="cast" or action=="speed" then act(action) end
end
function cb.touch_begin(x,y)
    local u,v=x/scale,y/scale
    pressed=hit(x,y)
    if choosing and not pressed and social then social.finish() end
    if pressed or choosing or g.dead then return end
    if (u-cx)^2+(v-padY)^2<145^2 then
        dragging=true
        cb.touch_moved(x,y)
    else swipeX,swipeY=x,y end
end
function cb.touch_cancelled()
    dragging,swipeX,swipeY,pressed=false,nil,nil,nil
end
function cb.window_focus(focused)
    if not focused then
        held={}
        if g~=offline then g.speed(false) end
        cb.touch_cancelled()
    end
end
function cb.touch_end(x,y)
    local action=pressed
    cb.touch_cancelled()
    if not action or (x and y and hit(x,y)~=action) then return end
    if action=="target" then g.cast((x or mx)/scale-cx,(y or my)/scale-cy)
    else act(action) end
end
function cb.mouse_move(x,y)
    mx,my=x,y
    cb.touch_moved(x,y)
end
function cb.mouse_button(b,state)
    if b~=0 then return end
    if state==1 then cb.touch_begin(mx,my) else cb.touch_end() end
end

local draw=args.draw or function(n,x,y,s)
    local alt=small[n]
    if alt and (alt.factor==3 and not choosing and scale<=1.25 or alt.factor==2 and (s or 1)*scale<.65) then
        n,s=alt.id,(s or 1)*alt.factor
    end
    if not s or s==1 then
        batch:add(sprites[n],x,y)
    else
        batch:layer(s,x,y)
        batch:add(sprites[n])
        batch:layer()
    end
end
local iconScale={home=.8,toggle=1.75,github=.88}
local function button(action,icon,x,y)
    local down=pressed==action
    local size=down and .45 or .5
    if down then y=y+4 end
    draw("button",x,y,size)
    draw(icon,x,y,size*iconScale[action])
end
local function digits(value,x,y,s,span)
    local str=tostring(value)
    s=math.min(s,span/(65*#str))
    x=x-(#str-1)*32.5*s
    for i=1,#str do draw(str:sub(i,i),x+(i-1)*65*s,y,s) end
end
local function visible(p,h)
    return math.abs(p.x-h.x)<cx+60 and math.abs(p.y-h.y)<cy+60
end

-- Interpolate the camera and every trail point at the same render time.
local function position(s,i,t)
    local p=s.body[i]
    if not s.previousTail then return p.x,p.y end
    local q
    if s.stride==2 then
        q=s.body[i+2] or (i<#s.body and s.penultimate or s.previousTail)
    else q=s.body[i+1] or s.previousTail end
    return q.x+(p.x-q.x)*t,q.y+(p.y-q.y)*t
end

local last=task.counter()
local samples={}
local taper={}
for i=0,31 do taper[i]=5+15*math.sqrt(i/32) end
local function snake(s,h,id,t)
    local body=s.body
    local length=s.pointCount or #body
    local step=choosing and 2 or 1
    local head=choosing and appearance.menuHead or appearance.head
    local meal=s.meal and g.time+t-s.meal
    local ghost=s.role==7 and (choosing or (s.passive or 0)>0)
    local count=0
    for i,p in ipairs(body) do
        if visible(p,h) then
            local index=p.index or i
            local r=taper[length-index] or 20
            if head[index] then r=index<=4*step and head[index] or math.min(head[index],r) end
            if meal and math.abs(i-meal)<16 then r=r+6*math.exp(-(i-meal)^2/30) end
            count=count+1
            local sample=samples[count] or {}
            samples[count]=sample
            sample.x,sample.y=position(s,i,t)
            sample.r,sample.index=r,index
            if not ghost and not args.trail and count%2==1 then draw("shadow",sample.x,sample.y+1,r/21) end
        end
    end
    if count==0 then return end
    local skinID=skins[id] and id or 2+(id-2)%(#skins-1)
    if s.role and s.role>1 then skinID=appearance.roleSkin[s.role] end
    local mole=s.role==9 and (s.passive or 0)>0
    if mole then skinID=5 end
    if ghost then
        for i=count,1,-6*step do
            local p=samples[i]
            draw("bubble",p.x,p.y,p.r/72)
        end
        local p=samples[1]
        if p.index==1 then draw("bubble",p.x,p.y,p.r/72) end
    elseif args.trail then
        args.trail(samples,count,skinID)
    else
        local fine=not choosing and scale<=1.4 and smallSkins[skinID]
        local skin=fine or skins[skinID]
        for j=1,#skin do
            -- Sample every point on the player's outer rim, including the
            -- narrow tip where two-step spacing leaves visible scallops.
            local stride=choosing and 3 or (skinID==1 and j==1) and 1 or 2
            local k=(j-1)/(#skin-1)
            k=k*(.5+.5*k)
            local layerName=skin[j]
            local layerScale=(1-.67*k)/(fine and 16 or 32)
            local flat=false
            for i=1,count,stride do
                local p=samples[i]
                -- The middle of the trail has a constant radius. Share one
                -- transform for this run instead of pushing a layer per point.
                if p.r==20 then
                    if not flat then
                        flat=true
                        batch:layer(20*layerScale,h.x-5.2*k,h.y-8.8*k)
                    end
                    batch:add(sprites[layerName],(p.x-h.x)/(20*layerScale),(p.y-h.y)/(20*layerScale))
                else
                    if flat then batch:layer() flat=false end
                    local offset=p.r*k
                    draw(layerName,p.x-offset*.26,p.y-offset*.44,p.r*layerScale)
                end
            end
            if flat then batch:layer() end
        end
    end
    if not s.role or s.role==1 then appearance.pattern(batch,draw,samples,count,skinID,step) end
    if samples[1].index==1 then
        local time=not choosing and g==offline and (g.time+t)/60 or last
        local p=samples[1]
        if mole then
            draw("mole",p.x,p.y,.36)
            return
        end
        appearance.face(batch,draw,p,s,time,id,choosing)
        if (s.shield or 0)>0 or (s.role==10 and (s.passive or 0)>0) then draw("aura",p.x,p.y,.34) end
        if (s.frozen or 0)>0 then draw("frost",p.x,p.y,.35) end
    end
    if not mole then appearance.accessories(draw,samples,count,s.role,step,choosing) end
end

local function clamp(t)
    return math.min(1,math.max(0,t))
end

-- Send a ripple down the trail. Each bead hops away from its own
-- position, lands with a shorter bounce, then shrinks into the board.
local function scatter()
    local count=math.ceil(#g.player.body/11)
    for pass=1,2 do
        for i=1,count do
            local u=(i-1)/(count-1)
            local age=math.max(0,g.death-.13*u)
            local t=clamp(age/.86)
            local p=g.player.body[1+(i-1)*11]
            local x,y=p.x,p.y
            local angle=i*2.4
            local travel=1-(1-t)^3
            x=x+math.cos(angle)*16*travel
            y=y+math.sin(angle)*14*travel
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

-- Only signal transitions. Paused single-player frames can sleep until input,
-- while waiting rooms must keep pumping their socket.
local activity
local function updateActivity()
    if soluna.platform~="wasm" then return end
    local mode="play"
    if choosing then mode=lobby and lobby.page~="home" and "waiting" or "menu"
    elseif g==offline then
        if g.state~="run" and not g.death and not dragging and sx*sx+sy*sy<1 then mode="paused" end
    elseif g.state=="connecting" or g.dead or g.age>=.6 then mode="waiting" end
    if activity~=mode then
        activity=mode
        print("[Pebble] frame "..mode)
    end
end

function cb.frame()
    local now=task.counter()
    local elapsed=math.max(0,now-last)
    local dt=math.min(.1,elapsed)
    last=now
    if account then
        ui.begin(batch,draw,width,height,pressed,now,args.round,scale)
        account.update(elapsed)
    end
    if choosing then
        updateActivity()
        batch:layer(scale,0,0)
        if lobby then
            lobby.draw(snake,scale)
            lobby.messages()
        else
            menu.draw(batch,draw,snake,width,height,now,nil,failure>0,pressed,scale)
            button("github","github",width-76,height-76)
        end
        batch:layer()
        failure=math.max(0,failure-dt)
        return
    end
    if activity=="paused" or elapsed>1 then dt=0 end
    sound(g.update(g==offline and dt or elapsed))
    updateActivity()
    if g.error then lobby.error(g.error) leave() return end
    if not dragging then
        local k=math.exp(-18*dt)
        sx,sy=sx*k,sy*k
    end
    local t=g.death and 1 or g.accumulator*60
    local h={}
    h.x,h.y=position(g.player,1,t)
    batch:layer(scale,0,0)
    batch:layer(1,cx-h.x,cy-h.y)
    for x=math.floor((h.x-cx)/88)*88,h.x+cx,88 do
        for y=math.floor((h.y-cy)/88)*88,h.y+cy,88 do draw("dot",x,y) end
    end
    for _,f in ipairs(g.food) do
        if visible(f,h) then
            local size=g.foodTypes[f.tier].scale
            local pulse=f.tier==4 and math.sin(now*3.5+f.x*.03) or 0
            if args.food then
                args.food(fruits[f.tier],f.x,f.y,size*(1+.055*pulse))
            else
                if f.tier>=3 then draw("halo",f.x,f.y,size*(1+.12*pulse)) end
                draw("fruitShade",f.x,f.y,size)
                draw(fruits[f.tier],f.x,f.y-2*size,size*(1+.055*pulse))
            end
        end
    end
    for i=2,#g.snakes do
        local other=g.snakes[i]
        -- Network snapshots can reorder the visible list as players come and go.
        snake(other,h,other.id and other.id+1 or i,t)
    end
    if g.death then scatter() elseif not g.dead then snake(g.player,h,1,t) end
    if g~=offline then hud.effects(g,h) social.tags(batch,g,h,cx,cy) end
    batch:layer()

    if g==offline then
        globe.draw(batch,draw,g,width,height)
        draw("score",169,76,.5)
        digits(g.score,104,76,.58,118)
        digits(g.best,248,76,.32,88)
        button("home","home",width-76,76)
        button("toggle",({ready="play",paused="play",run="pause"})[g.state] or "retry",width-192,76)
    end
    draw("well",cx,padY)
    draw("padShadow",cx+sx,padY+sy)
    draw("pad",cx+sx,padY+sy)
    if dragging and sx*sx+sy*sy>100 then
        local a=math.atan(sy,sx)
        batch:layer(1,a,cx+128*math.cos(a),padY+128*math.sin(a))
        batch:add(sprites.direction)
        batch:layer()
    end
    if g~=offline then
        hud.draw(g,account,lobby,args.panel)
        lobby.messages()
    end
    batch:layer()
end
return cb
