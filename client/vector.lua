-- Compile the same paths once for Soluna's Shape material and Canvas hosts.
local vg=require "ext.vg"
local appearance=require "client.appearance"

local function parts(asset,antialias)
    return vg.geometry(asset,{antialias=antialias,tolerance=.35})
end

local function palettes(make)
    local skins={}
    for id,palette in ipairs(appearance.palette) do
        local skin={}
        skins[id]=skin
        for layer=0,12,id==1 and 1 or 2 do
            local rgb=appearance.color(palette,layer/12)
            skin[#skin+1]=make(id,rgb)
        end
    end
    return skins
end

-- Repeated, multi-layer drawings get one offscreen pass at startup. Keep
-- larger artwork as geometry, so it can scale directly with the viewport.
local cache_scale={
    silk=1,shadow=1,dot=2,bead=1,beadShade=1,
    orange=1,pear=1,grapes=1,berry=1,fruitShade=1,halo=1,
    enemy=.5,morsel=.5,pointer=.5,
    face=.5,blink=.5,tongue=.5,scarf=.5,lagoon=.5,spots=.5,
    mode=.5,button=.5,score=.5,corner=1,
}

local function load(names,batch,canvas)
    local art=require "art.shapes"
    -- Release source paths after producing the meshes and draw commands.
    package.loaded["art.shapes"],package.loaded["art.paths"]=nil,nil
    if canvas then
        for _,name in ipairs(names) do
            local asset=assert(art[name],name)
            canvas.begin(name,asset.width,asset.height)
            for _,p in ipairs(parts(asset,false)) do
                canvas.paint(p)
            end
        end
        palettes(canvas.skin)
        return canvas.sprite
    end

    local soluna=require "soluna"
    local gradient=require "vg.gradient"
    local builder=gradient.new()
    local meshes={}
    local function build(name)
        local asset=assert(art[name],name)
        local mesh=builder:add(parts(asset,true))
        mesh.x,mesh.y=asset.width/2,asset.height/2
        meshes[name]=mesh
    end
    build("silk")
    for _,name in ipairs(names) do build(name) end
    local paint=builder:compile()
    local targets={}
    for name,k in pairs(cache_scale) do
        local mesh=meshes[name]
        if mesh then
            mesh.scale=k
            mesh.pass,mesh.sprite=soluna.target{width=2*mesh.x*k,height=2*mesh.y*k}
            targets[#targets+1]=mesh
        end
    end
    local function prepare(batch)
        paint(batch,false)
        for _,mesh in ipairs(targets) do
            batch:pass(mesh.pass)
            batch:layer(mesh.scale,0,0)
            gradient.draw(batch,mesh)
            batch:layer()
            for i=1,#mesh do mesh[i]=nil end
        end
        batch:pass(1)
    end

    -- Color one VG disk using Soluna's instanced mask material for every
    -- trail layer, including the long runs of constant-radius segments.
    local mask=require "soluna.material.mask"
    local skins=palettes(function(_,rgb)
        local r,g,b=rgb:byte(1,3)
        return mask.mask(meshes.silk.sprite,(r<<16)|(g<<8)|b)
    end)
    skins.pivot=meshes.silk.x
    local function draw(name,x,y,scale,tint)
        local mesh=meshes[name]
        scale=scale or 1
        local left,top=x-scale*mesh.x,y-scale*mesh.y
        if mesh.sprite then
            local sprite=tint and mask.mask(mesh.sprite,tint) or mesh.sprite
            if scale==mesh.scale then
                batch:add(sprite,left,top)
            else
                batch:layer(scale/mesh.scale,left,top)
                batch:add(sprite)
                batch:layer()
            end
        else
            batch:layer(scale,left,top)
            gradient.draw(batch,mesh)
            batch:layer()
        end
    end
    return draw,skins,prepare
end
return load
