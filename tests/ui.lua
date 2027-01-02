-- Reconstruct how the non-overlapping strips and rotated VG corners cover a box.
package.loaded["soluna.material.quad"]={quad=function(w,h,c)
    assert(math.tointeger(w) and math.tointeger(h) and w>0 and h>0)
    return {w=w,h=h,a=c>>24}
end}
package.loaded["client.label"]=function() end
local ui=require "client.ui"
local function check(scale,k,w,h,radius)
    local pixels,layers={},{}
    local strips,corners=0,0
    local W,H=math.floor(w*scale*k+.5),math.floor(h*scale*k+.5)
    local batch={}
    function batch:layer(s,angle,x,y)
        if not s then return table.remove(layers) end
        layers[#layers+1]={s,angle,x,y}
    end
    local function pixel(i,j,a)
        assert(i>=0 and j>=0 and i<W and j<H)
        assert(not pixels[j*W+i],"overlap")
        pixels[j*W+i]=a
    end
    function batch:add(q,x,y)
        strips=strips+1
        assert(q.a==192)
        for j=y,y+q.h-1 do
            for i=x,x+q.w-1 do pixel(i,j,q.a) end
        end
    end
    local function draw(name,x,y,size,color)
        assert(name=="corner" and x==16 and y==16 and size==1 and color==0xc0123456)
        corners=corners+1
        local s,a,ox,oy=table.unpack(layers[#layers])
        local r=assert(math.tointeger(s*32))
        for j=0,r-1 do
            for i=0,r-1 do
                local u,v=i+.5,j+.5
                local px=math.floor(ox+u*math.cos(a)-v*math.sin(a))
                local py=math.floor(oy+u*math.sin(a)+v*math.cos(a))
                local coverage=math.min(1,math.max(0,r+.5-math.sqrt((r-u)^2+(r-v)^2)))
                pixel(px,py,math.floor(coverage*192+.5))
            end
        end
    end
    ui.begin(batch,draw,800,1200,nil,0,nil,scale)
    ui.group(400,600,k)
    ui.box(0,0,w,h,0xc0123456,radius)
    ui.group()
    assert(#layers==0 and strips<=3 and corners==4)
    for j=0,H-1 do
        local prev=0
        for i=0,(W-1)//2 do
            local a=assert(pixels[j*W+i],"missing pixel")
            assert(a==pixels[j*W+W-1-i] and a==pixels[(H-1-j)*W+i])
            assert(a>=prev,"gap in row")
            prev=a
        end
        assert(prev>0)
    end
end
for _,scale in ipairs{.55,1,1.375,2} do
    check(scale,1,214,40,20)
    check(scale,1.16,61,61,30.5)
    check(scale,1.16,446,108,38)
    check(scale,1,17,24,7)
end
print("rounded rectangles: symmetry, no overlap and bounded draw count passed")
