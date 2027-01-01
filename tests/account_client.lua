-- A successful server write with a lost reply must not turn into a new order.
local events,outgoing={},{}
local connections=0
package.loaded.net={websocket=function(opts)
    connections=connections+1
    local open=false
    return {
        update=function(c)
            if not open then open=true opts.on_open(c) end
            local event=table.remove(events,1)
            if event=="close" then opts.on_close(c)
            elseif event then opts.on_message(c,{account=event},"binary") end
        end,
        send_binary=function(_,msg) outgoing[#outgoing+1]=msg return true end,
        close=function() end,
    }
end}
local function identity(_,_,v) return v end
local codec={pencode=identity,pdecode=identity}
local start=require "client.account"
local saved,writes=nil,0
local function save(s) saved=s writes=writes+1 end
local token=string.rep("x",43)
local first={id=10000001,coins=100,owned={1},equipped=1}
local paid={id=10000001,coins=1100,owned={1},equipped=1}
local a=start("test",codec,nil,nil,save)
events[1]={action="login",guest=token,profile=first}
a.update(0)
assert(not outgoing[1].account.guest and saved==token and writes==1)
assert(a.ready and a.owned(1) and not a.owned(4))
assert(a.request("recharge",103) and not a.request("recharge",103))
local order=outgoing[2].account.request
assert(#order>=12)
events[1]="close"
a.update(.01)
assert(not a.ready and a.pending)
events[1]={action="login",profile=paid}
a.update(1)
assert(connections==2 and outgoing[3].account.guest==saved)
assert(outgoing[4].account.request==order and outgoing[4].account.value==103)
events[1]={action="recharge",profile=paid,amount=1000,request=order}
a.update(.1)
assert(not a.pending and a.profile.coins==1100 and writes==1)
assert(a.request("recharge",103) and outgoing[5].account.request~=order)
local b=start("test",codec,nil,saved,save)
events[1]={action="login",error="EXPIRED"}
b.update(0)
local n=connections
b.update(100)
assert(connections==n and not b.ready and b.guest==saved)
b.retry(true)
b.update(.1)
assert(not outgoing[#outgoing].account.guest and writes==1)
local retry=start("test",codec,nil,nil,save)
events[1]={action="login",guest=token,error="STORAGE"}
retry.update(0)
assert(not retry.ready and retry.guest==token and writes==2)
events[1]={action="login",profile=first}
retry.update(1)
assert(outgoing[#outgoing].account.guest==token and retry.ready and writes==2)
print("local credential only, order retry, duplicate press and explicit guest reset passed")

-- Leaving the leaderboard before its response arrives must not eat the
-- first tap on a play button. Pending purchases still guard matchmaking.
package.loaded["client.ui"]={}
package.loaded["client.social"]={finish=function() end}
local lobby=require("client.lobby")(retry)
lobby.act("leaders")
lobby.act("back")
assert(retry.pending.action=="leaders" and lobby.act("battle")=="battle")
events[1]={action="leaders",mode="battle",leaders={}}
retry.update(.01)
assert(retry.request("recharge",103))
assert(not lobby.act("classic"))
print("matchmaking while the leaderboard is loading and purchase guard passed")

-- A stale lobby response can arrive after a match has credited a reward.
retry.profile={id=first.id,coins=125,revision=9,name="New"}
events[1]={action="profile",profile={id=first.id,coins=100,revision=8,name="Old"}}
retry.update(.01)
assert(retry.profile.coins==125 and require("client.social").name=="New")
print("older lobby profile cannot overwrite match state")
