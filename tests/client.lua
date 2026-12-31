local online=require "client.online"
local g=online(assert(arg[1]),require "server.codec",nil,"转弯99")
local start=os.time()
local function until_true(check)
    while not check() do
        assert(os.time()-start<8,g.error or "timeout")
        g.update(.001)
        assert(not g.error,g.error)
        os.execute("sleep 0.001")
    end
end
until_true(function() return g.state=="run" end)
assert(g.players[g.id].name=="转弯99" and g.ranks[1])
local tick=g.tick
g.steer(0,1)
until_true(function() return g.tick>=tick+12 and not g.pending[1] end)
assert(#g.player.body>=34 and #g.food>0)
g.close()
print("online client passed")
