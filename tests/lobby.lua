local function noop() end
local function dimensions(w,h)
    assert(math.tointeger(w) and math.tointeger(h),("fractional size %g x %g"):format(w,h))
end
package.loaded["soluna.material.quad"]={quad=dimensions}
package.loaded["client.label"]=noop
package.loaded["client.menu"]={ribbon=noop}
package.loaded["client.social"]={finish=noop}
local ui=require "client.ui"
local account={
    ready=true,roles=require("shared.catalog").roles,
    profile={equipped=1,coins=100},
    owned=function(id) return id==1 end,
}
local lobby=require("client.lobby")(account)
local function round(_,x,y,w,h,r)
    dimensions(w,h)
    assert(math.tointeger(r))
end
local function check(renderer)
    for _,action in ipairs{"shop","next","owned","locked","all"} do
        lobby.act(action)
        ui.begin({add=noop,layer=noop},noop,768,808,nil,0,renderer)
        lobby.draw()
        assert(ui.hit(768/2-265,808/2-309)=="back")
    end
    lobby.act("back")
    assert(lobby.page=="home")
end
check(round)
check(nil)
