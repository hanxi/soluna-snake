-- Keep a lobby connection during matches. Only the bearer credential lives
-- on disk. A pending purchase keeps its original request ID across reconnects.
local routes=require "client.routes"
local updateProfile=require "client.profile"

return function(url,codec,ca,guest,save)
    local a={guest=guest}
    local socket,clock,retry,attempts,deadline,ping,sequence=nil,0,0,0,0,0,0
    local function disconnect()
        if socket then socket:close() socket=nil end
        a.ready=false
        attempts=attempts+1
        retry=clock+math.min(6,.4*2^attempts)
        if attempts>=2 and not a.error then a.error="OFFLINE" end
    end
    local function send(msg)
        if socket and not socket:send_binary(codec:pencode("Client",msg)) then disconnect() end
    end
    local function submit()
        deadline=clock+8
        send{account=a.pending}
    end
    local function incoming(_,data,kind)
        if kind~="binary" then return disconnect() end
        local packet=codec:pdecode("Server",data)
        if packet.pong then deadline=clock+22 return end
        local reply=packet.account
        if not reply then return disconnect() end
        deadline,ping=clock+22,clock+12
        if reply.action=="login" then
            if reply.guest then
                a.guest=reply.guest
                a.unsaved=not pcall(save,a.guest)
            end
            if reply.error then
                a.error=reply.error
                return disconnect()
            end
            a.error,a.ready,attempts=nil,true,0
            updateProfile(a,reply.profile)
            a.packs,a.roles,a.mock=reply.packs,reply.roles,reply.mock
            if a.pending then submit() end
        else
            a.pending=nil
            updateProfile(a,reply.profile)
            if reply.leaders then a.leaders,a.board=reply.leaders,reply.mode end
        end
        if reply.profile then reply.profile=a.profile end
        if a.onreply then a.onreply(reply) end
    end
    local function connect()
        deadline=clock+8
        socket=routes.connect({
            url=url,ca_pem=ca,max_message=65536,
            on_open=function(_,selected)
                a.route=selected or url
                deadline=clock+8
                send{account={action="login",guest=a.guest}}
            end,
            on_message=incoming,
            on_close=disconnect,
        },codec)
        if not socket then disconnect() end
    end
    function a.update(dt)
        clock=clock+dt
        if not socket and a.error~="EXPIRED" and clock>=retry then connect() end
        if not socket then return end
        local ok=pcall(socket.update,socket,math.min(dt,.1))
        if not ok or clock>deadline then disconnect()
        elseif a.ready and clock>=ping then
            ping=clock+12
            send{ping=math.floor(clock*1000)}
        end
    end
    function a.request(action,value)
        if not a.ready or a.pending then return false end
        local q={action=action}
        if action=="rename" then q.name=value
        elseif action=="leaders" then q.mode=value
        else q.value=value end
        if action=="recharge" then
            sequence=sequence+1
            q.request=("%x-%08x-%08x-%x"):format(os.time(),math.random(0,0x7fffffff),math.random(0,0x7fffffff),sequence)
        end
        a.pending=q
        submit()
        return true
    end
    function a.retry(reset)
        if reset and a.error=="EXPIRED" then a.guest,a.profile,a.pending=nil,nil,nil end
        disconnect()
        a.error,retry,attempts=nil,clock,0
    end
    function a.owned(id)
        if a.profile then
            for _,role in ipairs(a.profile.owned) do if id==role then return true end end
        end
        return false
    end
    return a
end
