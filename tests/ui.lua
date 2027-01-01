-- Inspect the actual rectangles sent to Soluna, including translucent edges.
local calls=0
package.loaded["soluna.material.quad"]={quad=function(w,h,c)
    assert(math.tointeger(w) and math.tointeger(h) and w>0 and h>0)
    calls=calls+1
    return {w=w,h=h,a=c>>24}
end}
package.loaded["client.label"]=function() end
local ui=require "client.ui"
local function check(scale,k,w,h)
    local pixels,edge={},false
    local W,H=math.floor(w*scale*k+.5),math.floor(h*scale*k+.5)
    local batch={}
    function batch:layer() end
    function batch:add(q,x,y)
        assert(x>=0 and y>=0 and x+q.w<=W and y+q.h<=H)
        assert(q.a>0 and q.a<=192)
        if q.a<192 then edge=true end
        for j=y,y+q.h-1 do
            for i=x,x+q.w-1 do
                assert(not pixels[j*W+i],"overlap")
                pixels[j*W+i]=q.a
            end
        end
    end
    ui.begin(batch,nil,800,1200,nil,0,nil,scale)
    ui.group(400,600,k)
    ui.box(0,0,w,h,0xc0123456,h/2)
    assert(edge)
    for j=0,H-1 do
        local prev=0
        for i=0,(W-1)//2 do
            local a=pixels[j*W+i]
            assert(a==pixels[j*W+W-1-i] and a==pixels[(H-1-j)*W+i])
            assert((a or 0)>=prev,"gap in row")
            prev=a or 0
        end
        assert(prev>0)
    end
end
for _,scale in ipairs{.55,1,1.375,2} do
    check(scale,1,214,40)
    check(scale,1.16,61,61)
    local n=calls
    check(scale,1.16,61,61)
    assert(n==calls,"unchanged geometry rebuilt")
end
print("rounded rectangles: symmetry, coverage, scaling and cache passed")
