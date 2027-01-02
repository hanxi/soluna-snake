-- The same VG path format as art.paths. Coordinates are in the original
-- design canvases, with the pivot at (width / 2, height / 2).
local art = require "art.paths"

local function pill(cx,cy,w,h)
    local r=h/2
    local a,b=cx-w/2+r,cx+w/2-r
    local k=.55228475*r
    return {
        {"M",b,cy-r}, {"C",b+k,cy-r,b+r,cy-k,b+r,cy},
        {"C",b+r,cy+k,b+k,cy+r,b,cy+r}, {"L",a,cy+r},
        {"C",a-k,cy+r,a-r,cy+k,a-r,cy},
        {"C",a-r,cy-k,a-k,cy-r,a,cy-r}, {"Z"},
    }
end

local function linear(x,y,dx,dy,stops)
    local scale=1/(dx*dx+dy*dy)
    return {type="linear",stops=stops,xform={dy*scale,dx*scale,-dx*scale,dy*scale,
        (dx*y-dy*x)*scale,-(dx*x+dy*y)*scale}}
end

local function radial(cx,cy,r,stops)
    return {type="radial",stops=stops,xform={1/r,0,0,1/r,-cx/r,-cy/r}}
end

local function disc(x,y,r,paint)
    local solid=type(paint)=="number"
    return {verbs=pill(x,y,2*r,2*r),fill=solid and paint or 0xffffffff,
        fill_gradient=not solid and paint or nil}
end

-- Integrate the Gaussian penumbra of each raised button in concentric bands.
local function raised(cx,cy,w,h)
    local paths={width=2*cx,height=2*cy}
    for _,side in ipairs{1,-1} do
        local color=side==1 and 0x526689 or 0xffffff
        local strength=side==1 and .48 or 1.45
        for i=-24,24,2 do
            local opacity=1-(1-strength*math.exp(-.5*(i/10)^2)/25)^2
            paths[#paths+1]={fill=color,opacity=opacity,tolerance=1,
                verbs=pill(cx+side*18,cy+side*20,w+4*i,h+4*i)}
        end
    end
    paths[#paths+1]={verbs=pill(cx,cy,w,h),fill=0xffffffff,
        fill_gradient=linear(cx-h*.35,cy-h*.5,h*.7,h,{{0,0xffeef2f8},{1,0xffdce3ee}})}
    return paths
end

art.mode=raised(492,184,804,208)
art.button=raised(168,168,188,188)
art.score=raised(352,168,556,188)
table.insert(art.score,{fill=0xff8045,verbs={
    {"M",354,186},{"L",346,152},{"L",364,164},{"L",376,144},
    {"L",388,164},{"L",406,152},{"L",398,186},{"Z"},
}})

local shade={{0,0x78354871},{.28,0x78354871},{.42,0x6d354871},{.6,0x42354871},
    {.77,0x14354871},{.9,0x04354871},{1,0x00354871}}
art.beadShade={width=84,height=84,disc(46.5,46.5,34,radial(46.5,46.5,34,shade))}
art.shadow={width=84,height=84,disc(46.5,46.5,34,radial(46.5,46.5,34,shade))}
art.shadow[1].opacity=.26
art.fruitShade={width=68,height=68,disc(37.5,37.5,27,radial(37.5,37.5,27,shade))}
art.bead={width=84,height=84,disc(42,42,21,radial(34,32,33,{
    {0,0xffffffff},{.2,0xffffffff},{.48,0xffe4efff},{1,0xffa3b5d1}}))}
art.halo={width=80,height=80,disc(40,40,40,radial(40,40,40,{
    {0,0x96ff9a4a},{.25,0x54ff9a4a},{.5,0x26ff9a4a},{.75,0x09ff9a4a},{1,0x00ff9a4a}}))}
art.dot={width=8,height=8,disc(4,4,3,radial(4,4,3,{
    {0,0xff8499ba},{.15,0xff8499ba},{1,0x008499ba}}))}
art.direction={width=24,height=24,{fill=0xff7a48,verbs={{"M",5.5,2},{"L",19.5,12},{"L",5.5,22},{"Z"}}}}

local shadow={}
for i=0,24 do
    local alpha=math.floor(.5+108*math.exp(-.5*((4*i-59)/13)^2))
    shadow[i+1]={i/24,(alpha<<24)|0x314366}
end
art.padShadow={width=224,height=224,disc(119,122,96,radial(119,122,96,shadow))}
art.well={width=256,height=256,
    disc(128,128,115.5,linear(46,46,164,164,{{0,0xd7b7c0ce},{1,0xd7eff8ff}})),
    disc(128,128,115,radial(128,128,115,{{0,0xffd3dcea},{.75,0xfad3dcea},{.93,0xa1d3dcea},{1,0x00d3dcea}}))}
-- The thumb ring moves over the stationary well. Use a real hole for its center.
local ring=pill(78,78,146,146)
for _,v in ipairs(pill(78,78,92,92)) do ring[#ring+1]=v end
art.pad={width=156,height=156,{verbs=ring,rule="evenodd",fill=0xffffffff,
    fill_gradient=linear(34,20,88,116,{{0,0xfff8fcff},{1,0xffd6deea}})},
    {verbs=pill(78,78,144,144),stroke=0x99ffffff,width=1.5},
    {verbs=pill(78,78,94,94),stroke=0x6493a4b8,width=1.5}}

-- The target's bounds clip the other three quadrants.
art.corner={width=32,height=32,disc(32,32,32,0xffffffff)}
-- Feather the shared mask around radius 32. Narrow tail segments are
-- often drawn at a fraction of the original disk's size.
art.silk={width=72,height=72,disc(36,36,33.5,radial(36,36,33.5,{
    {0,0xffffffff},{30.5/33.5,0xffffffff},{1,0x00ffffff}}))}
return art
