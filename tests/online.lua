local net=require "net"
local codec=require "server.codec"
local endpoint=assert(arg[1],"usage: online.lua ws://127.0.0.1:8080/ws/v2 (MAX_PLAYERS=2)")
local clients={}
local function send(c,msg)
    assert(c.ws:send_binary(codec:pencode("Client",msg)))
end
local function connect(token)
    local c={}
    c.ws=assert(net.websocket{
        url=endpoint,
        on_open=function() send(c,{join={version=2,resume=token,name=token and "改名" or "小蛇88"}}) end,
        on_message=function(_,data,kind)
            assert(kind=="binary")
            local msg=codec:pdecode("Server",data)
            assert(not msg.error,msg.error)
            if msg.welcome then c.w=msg.welcome end
            if msg.state then
                local s=msg.state
                assert(not s.base or s.base==c.s.tick)
                c.s=s
            end
        end,
        on_close=function(_,_,err) error(err) end,
    })
    clients[#clients+1]=c
    return c
end
local function wait(check)
    local untilTime=os.time()+5
    repeat
        for _,c in ipairs(clients) do c.ws:update(.001) end
        assert(os.time()<untilTime,"timed out")
    until check()
end
local function rejected(join,expected)
    local reason
    local ws=assert(net.websocket{
        url=endpoint,
        on_open=function(c) assert(c:send_binary(codec:pencode("Client",{join=join}))) end,
        on_message=function(_,data) reason=codec:pdecode("Server",data).error end,
    })
    wait(function() ws:update(.001) return reason end)
    ws:close()
    assert(reason==expected)
end
rejected({version=1,name="旧版"},"VERSION")
rejected({version=2},"BAD_NAME")
rejected({version=2,name="bad name"},"BAD_NAME")
local a=connect()
wait(function() return a.s end)
assert(#a.w.resume==32 and not a.s.base and a.w.capacity==tonumber(arg[2]))
local initialScore=a.s.score
wait(function() return a.s.base end)
-- Random food can be picked up before the very first delta.
assert(not a.s.ranks)
if a.s.score==initialScore then
    assert(not a.s.players)
else
    assert(#a.s.players==1 and a.s.players[1].score==a.s.score)
end
send(a,{input={seq=1,angle=65535}})
wait(function() return a.s.ack==1 end)
local b=connect()
wait(function() return b.s end)
assert(a.w.room==b.w.room and #b.s.players==2 and #b.s.ranks==2)
for i=3,tonumber(arg[2]) or 2 do
    local extra=connect()
    wait(function() return extra.s end)
    assert(extra.w.room==a.w.room)
end
local c=connect()
wait(function() return c.s end)
assert(c.w.room~=a.w.room)
local old=a.w
a.ws:close()
a=connect(old.resume)
wait(function() return a.s end)
assert(a.w.player==old.player and a.w.resume~=old.resume and not a.s.base)
local found=false
for _,p in ipairs(a.s.players) do
    if p.id==old.player then found=p.name=="小蛇88" end
end
assert(found)
wait(function() return a.s.base end)
send(a,{resync=a.s.tick})
wait(function() return not a.s.base end)
assert(#a.s.ranks==a.w.capacity and #a.s.players==a.w.capacity)
for _,client in ipairs(clients) do client.ws:close() end
print("binary WS, join, overflow, input, resume and resync passed")
