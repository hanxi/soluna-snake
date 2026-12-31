local net=require "net"
local codec=require "server.codec"
local endpoint=assert(arg[1],"usage: online.lua ws://127.0.0.1:8080/ws/v1 (MAX_PLAYERS=2)")
local clients={}
local function send(c,msg)
    assert(c.ws:send_binary(codec:pencode("Client",msg)))
end
local function connect(token)
    local c={}
    c.ws=assert(net.websocket{
        url=endpoint,
        on_open=function() send(c,{join={version=1,resume=token}}) end,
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
local a=connect()
wait(function() return a.s end)
assert(#a.w.resume==32 and not a.s.base)
send(a,{input={seq=1,angle=65535}})
wait(function() return a.s.ack==1 end)
local b=connect()
wait(function() return b.s end)
assert(a.w.room==b.w.room)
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
wait(function() return a.s.base end)
send(a,{resync=a.s.tick})
wait(function() return not a.s.base end)
for _,client in ipairs(clients) do client.ws:close() end
print("binary WS, join, overflow, input, resume and resync passed")
