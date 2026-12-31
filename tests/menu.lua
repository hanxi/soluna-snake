local hit=require("client.menu").hit
for _,size in ipairs{{800,1440},{1280,800},{800,800}} do
    local w,h=table.unpack(size)
    assert(hit(w-76,h-76,w,h,false)=="github")
    assert(not hit(w-20,h-20,w,h,true))
    local k=math.min(1.16,h/840)
    local function selectMode(x,y,online)
        return hit(w/2+x*k,h/2+y*k,w,h,online)
    end
    assert(selectMode(0,0,true)=="nickname")
    assert(selectMode(0,118,true)=="online")
    assert(selectMode(0,254,true)=="offline")
    assert(not selectMode(0,185,true))
    assert(not selectMode(192,158,true))
    assert(not selectMode(250,254,true))
    assert(selectMode(0,100,false)=="offline")
    assert(not selectMode(0,254,false))
end
print("menu hit tests passed")
