-- The C harness registers the real ext.vg. Stub only Soluna's GPU submission.
package.path="3rd/soluna-vg/?.lua;"..package.path
local load_vectors=require "client.vector"
local art=require "art.shapes"
local names={}
for name,asset in pairs(art) do
    assert(asset.width>0 and asset.height>0 and #asset>0,name)
    if name~="silk" then names[#names+1]=name end
end
table.sort(names)
for id in ipairs(require("shared.catalog").roles) do
    assert(art["power"..id])
    if id>1 then assert(art["hat"..id]) end
end

local function check(data,format)
    local version,count,kind=string.unpack("I4I4I4",data)
    assert(version==1 and kind==format and count>0 and count%3==0)
    assert(#data==12+count*(format==0 and 8 or 20))
    return count
end

local stops,parts,colors=0,0,0
local canvas={}
function canvas.begin(name,w,h)
    assert(w==art[name].width and h==art[name].height)
end
function canvas.paint(part)
    check(part.geometry,0)
    assert(part.color>>24>0)
    local paint=part.paint
    parts=parts+1
    if not paint then return end
    assert(paint.type=="linear" or paint.type=="radial")
    assert(not paint.spread or paint.spread=="pad" or paint.spread=="repeat" or paint.spread=="reflect")
    local a,b,c,d=table.unpack(paint.xform)
    if paint.type=="linear" then
        assert(b*b+d*d>0,"missing linear gradient direction")
    else
        assert(math.abs(a*d-b*c)>0,"singular radial transform")
    end
    local prev=0
    assert(#paint.stops>=2)
    for _,stop in ipairs(paint.stops) do
        assert(stop[1]>=prev and stop[1]<=1)
        prev=stop[1]
    end
    stops=stops+1
end
function canvas.skin(id,rgb)
    assert(id>0 and #rgb==3)
    colors=colors+1
end
names[#names+1]="silk"
load_vectors(names,nil,canvas)
names[#names]=nil

local vertices,passes,gradients,commands,pixels=0,0,0,0,0
package.loaded.soluna={
    load_shapes=function(geos)
        local ids,seen={},{}
        for i,data in ipairs(geos) do
            assert(not seen[data],"duplicate geometry upload")
            seen[data]=true
            vertices=vertices+check(data,1)
            ids[i]=i
        end
        return ids
    end,
    target=function(desc)
        assert(math.tointeger(desc.width) and math.tointeger(desc.height))
        assert(desc.width<=1024 and desc.height<=1024)
        pixels=pixels+desc.width*desc.height
        passes=passes+1
        return passes+1,passes
    end,
}
package.loaded["soluna.material.shape"]={shape=function(id,color)
    assert(id>0 and color>0)
    return "shape"
end}
package.loaded["soluna.material.mask"]={mask=function(sprite,rgb)
    assert(sprite>0 and sprite<=passes and rgb>0)
    return "mask"
end}
package.loaded["soluna.material.quad"]={quad=function(w,h,c)
    assert(w==1 and h>=3 and c>>24>0)
    return c
end}
package.loaded["ext.vg.gradient"]={draw=function(sprite,radial,spread,...)
    local v={...}
    for i=1,6 do assert(math.abs(v[i])<16,"gradient outside shader range") end
    assert(v[7]>=0 and v[7]<8 and sprite<=passes)
    gradients=gradients+1
    return "gradient"
end}
local depth,pass=0,1
local batch={}
function batch:layer(scale)
    depth=depth+(scale and 1 or -1)
    assert(depth>=0 and (not scale or scale>0))
end
function batch:add(cmd)
    assert(cmd)
    if cmd=="shape" or cmd=="gradient" then commands=commands+1 end
end
function batch:pass(id)
    assert(depth==0 and id>=1 and id<=passes+1)
    pass=id
end
local draw,skins,prepare=load_vectors(names,batch)
local file=assert(io.open("main.game"))
local limit=tonumber(file:read("a"):match("shape_vertex_max%s*:%s*(%d+)"))
file:close()
assert(vertices<=limit,("VG vertex budget exceeded (%d/%d)"):format(vertices,limit))
assert(gradients>0 and gradients==stops)
for _,skin in ipairs(skins) do colors=colors-#skin end
assert(colors==0)
prepare(batch)
for _,name in ipairs(names) do draw(name,0,0,.5) end
-- One additional shape per gradient mask on top of all painted parts.
assert(depth==0 and pass==1 and commands==parts+gradients)
assert(pixels<3*1024*1024,"oversized offscreen cache")
print(("VG checked %d assets, %d parts, %d gradients across %d targets (%d pixels), %d/%d vertices"):format(
    #names+1,parts,gradients,passes,pixels,vertices,limit))
