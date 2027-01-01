local sockets,delays,logins
package.loaded.net={websocket=function(o)
    local delay=delays[o.url]
    if delay=="blocked" then error("blocked") end
    local s={opts=o}
    sockets[o.url]=s
    function s:close() self.closed=true end
    function s:send_binary(msg)
        if msg.join then self.join=msg.join return true end
        local q=msg.account
        if q.action=="probe" then
            assert(not q.guest)
            self.wait=delay[tonumber(q.request)]
            self.reply={action="probe",request=q.request,error="EXPIRED"}
        else
            assert(q.action=="login" and q.guest=="token")
            logins=logins+1
            self.wait,self.reply=1,{action="login"}
        end
        return true
    end
    function s:update()
        assert(not self.closed)
        if not self.open then self.open=true o.on_open(self)
        elseif self.wait then
            self.wait=self.wait-1
            if self.wait==0 then
                self.wait=nil
                o.on_message(self,{account=self.reply},"binary")
            end
        end
    end
    return s
end}
local function identity(_,_,v) return v end
local codec={pencode=identity,pdecode=identity}
local account=require "client.account"
local routes=require "client.routes"
local tunnel="wss://snake.hanxi.cc/ws/v2"
local direct=assert(routes.other(tunnel))
local function check(d,t,expected,url)
    sockets,delays,logins={},{[direct]=d,[tunnel]=t},0
    local a=account(url or tunnel,codec,nil,"token")
    for i=1,550 do a.update(.01) if a.ready then break end end
    assert(a.ready==(expected~=nil) and a.route==expected)
    assert(logins==(expected and 1 or 0))
    for k,s in pairs(sockets) do assert(k==expected or s.closed) end
    return a
end
check({6,6,6},{2,16,2},tunnel)
check("blocked",{3,3,3},tunnel)
check({},{})
check(nil,nil,"local","local")
assert(not sockets[direct] and not sockets[tunnel])
local a=check({1,1,1},{},direct)
local g=require("client.online")(tunnel,codec,nil,"guest",{account=a,mode="classic"})
g.update(.01)
local s=sockets[direct]
assert(s.join.version==2)
s.opts.on_message(s,{welcome={resume="resume",player=1}},"binary")
s.opts.on_close(s)
g.update(.26)
assert(sockets[tunnel].join.resume=="resume")
g.close()
print("route selection, single login and failover passed")
