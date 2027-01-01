-- Use an isolated database. Guest credentials never leave this process.
local net=require "net"
local codec=require "server.codec"
local url=assert(arg[1],"usage: accounts.lua ws://127.0.0.1:8080/ws/v2")
local open={}
local function send(c,msg) assert(c.ws:send_binary(codec:pencode("Client",msg))) end
local function connect(first)
    local c={replies={}}
    c.ws=assert(net.websocket{
        url=url,
        on_open=function() send(c,first) end,
        on_message=function(_,data,kind)
            assert(kind=="binary")
            local msg=codec:pdecode("Server",data)
            local k,v=next(msg)
            if k=="state" then
                assert(not v.base or v.base==c.state.tick)
                c.state=v
            else c.replies[k]=v end
        end,
    })
    open[c]=true
    return c
end
local function wait(check)
    local untilTime=os.time()+6
    while not check() do
        for c in pairs(open) do c.ws:update(.001) end
        assert(os.time()<untilTime,"timed out")
    end
end
local function take(c,key)
    wait(function() return c.replies[key] or c.replies.error end)
    local value=c.replies[key]
    assert(value,c.replies.error)
    c.replies[key]=nil
    return value
end
local function close(c) open[c]=nil c.ws:close() end
local function login(guest)
    local c=connect{account={action="login",guest=guest}}
    local r=take(c,"account")
    return c,r
end
local lobby=connect{account={action="probe",request="1"}}
local probe=take(lobby,"account")
assert(probe.action=="probe" and probe.request=="1" and not probe.error and not probe.guest and not probe.profile)
send(lobby,{account={action="login"}})
local a=take(lobby,"account")
assert(not a.error,a.error)
local guest,id=a.guest,a.profile.id
assert(#guest==43 and #a.roles==11 and #a.packs==8 and a.bonus==100 and a.profile.coins==100)
for _,role in ipairs(a.roles) do assert(role.price==(role.id==10 and 1000000 or role.id==11 and 100000 or 20000)) end
assert(a.profile.equipped==1 and a.profile.owned[1]==1)
local function request(action,value,order,name,mode)
    send(lobby,{account={action=action,value=value,request=order,name=name,mode=mode}})
    local r=take(lobby,"account")
    assert(r.action==action)
    return r
end
assert(request("rename",nil,nil,"bad name").error=="BAD_NAME")
local renamed=request("rename",nil,nil,"火龙勇士").profile
assert(renamed.name=="火龙勇士" and renamed.revision>a.profile.revision)
assert(request("equip",4).error=="LOCKED")
assert(request("buy",4).error=="FUNDS")
assert(request("buy",#a.roles+1).error=="PRODUCT")
if arg[2]=="disabled" then
    assert(request("recharge",103,"test-disabled").error=="DISABLED")
    close(lobby)
    print("disabled mock checkout rejected")
    return
end
assert(request("recharge",101,"bad").error=="PRODUCT")
local key="test-once-12345"
local paid=request("recharge",108,key)
assert(paid.profile.coins==10100 and paid.amount==10000)
assert(request("recharge",108,key).profile.coins==10100)
assert(request("recharge",108,"test-second-12345").profile.coins==20100)
assert(request("recharge",102,key).error=="CONFLICT")
assert(request("buy",4).profile.coins==100)
assert(request("buy",4).profile.coins==100)
assert(request("equip",4).profile.equipped==4)
assert(request("leaders",nil,nil,nil,"classic").leaders)
close(lobby)
if arg[2]=="restart" then print("restart server now") io.flush() io.read() end
local b
lobby,b=login(guest)
assert(not b.guest and not b.bonus and b.profile.id==id and b.profile.name=="火龙勇士")
assert(b.profile.coins==100 and b.profile.equipped==4 and #b.profile.owned==2)
assert(request("recharge",108,key).profile.coins==100)
local bad,reply=login("invalid")
assert(reply.error=="EXPIRED")
close(bad)
print("guest, nickname, balance, owned roles and idempotent orders passed")
local function game(mode,role)
    local c=connect{join={version=2,guest=guest,mode=mode,role=role,halfWidth=700,halfHeight=400}}
    local w=take(c,"welcome")
    wait(function() return c.state end)
    assert(w.width==8000 and w.height==8000 and w.units==8 and w.player==id)
    assert(#c.state.food>15 and #c.state.food<1200)
    return c,w
end
local c,w=game("classic",7)
assert(w.role==4 and not c.state.uses)
send(c,{input={seq=1,angle=16384,boost=true}})
wait(function() return c.state.ack==1 and c.state.base end)
assert(c.state.tick-c.state.base==3 and c.state.target==16384)
send(c,{cast={life=c.state.life}})
assert(take(c,"notice")=="EMPTY")
send(c,{respawn=c.state.life})
assert(take(c,"notice")=="LIFE")
send(c,{leave=true}) close(c)
wait(function() return request("profile").profile end)
c,w=game("battle",7)
assert(w.role==4 and c.state.uses==5)
send(c,{cast={life=c.state.life}})
wait(function() return c.state.uses==4 and #c.state.shots>0 end)
send(c,{cast={life=c.state.life}})
assert(take(c,"notice")=="COOLDOWN")
local other=connect{join={version=2,guest=guest,mode="battle"}}
assert(take(other,"error")=="PLAYING")
close(other)
send(c,{leave=true}) close(c)
assert(request("profile").profile)
c,w=game("trial",6)
assert(w.role==6 and c.state.uses==10 and w.capacity==1)
send(c,{leave=true}) close(c)
assert(request("profile").profile.equipped==4)
c,w=game("trial",9)
assert(w.role==9 and c.state.uses==5)
send(c,{cast={life=c.state.life}})
wait(function() return c.state.uses==4 and c.state.cooldown>0 end)
assert(c.state.cooldown<=1200)
send(c,{cast={life=c.state.life}})
assert(take(c,"notice")=="COOLDOWN")
send(c,{leave=true}) close(c)
c,w=game("trial",8)
assert(w.role==8 and c.state.uses==1)
send(c,{cast={life=c.state.life}})
wait(function() return c.state.uses==0 and #c.state.shots>=2 end)
assert(c.state.shots[1].kind==8)
send(c,{cast={life=c.state.life}})
assert(take(c,"notice")=="EMPTY")
send(c,{leave=true}) close(c)
c,w=game("trial",10)
assert(w.role==10 and c.state.uses==-1)
send(c,{leave=true}) close(c)
c,w=game("trial",11)
for _=1,2 do send(c,{cast={life=c.state.life,orbit=false}}) end
wait(function() return c.state.orbit end)
local airborne=c.state.tick
wait(function() return c.state.tick>airborne end)
assert(c.state.orbit and c.state.uses==1)
send(c,{cast={life=c.state.life,orbit=true}})
wait(function() return not c.state.orbit and c.state.uses==0 end)
send(c,{leave=true}) close(c)
close(lobby)
print("classic, equipped-only battle, private trial, AOI and skill validation passed")
