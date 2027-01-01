local net=require "net"
local M={}
-- Only these two trusted endpoints share the same account and room services.
local direct="wss://game.home.hanxi.cc:3443/ws/v2"
local tunnel="wss://snake.hanxi.cc/ws/v2"

function M.other(url)
    if url==direct then return tunnel end
    if url==tunnel then return direct end
end

function M.label(url)
    if url==direct then return "直连" end
    if url==tunnel then return "隧道" end
end

-- Probe without credentials. Keep the winning socket for the real login,
-- so a race can never register two guests or submit an order twice.
function M.connect(opts,codec)
    if not M.other(opts.url) then return net.websocket(opts) end
    local pool,clock,deadline={},0,5
    local winner
    local race={}
    local function probe(c)
        c.sent=clock
        c.request=tostring(#c.times+1)
        local bytes=codec:pencode("Client",{account={action="probe",request=c.request}})
        if not c.ws:send_binary(bytes) then c.failed=true end
    end
    for _,url in ipairs{direct,tunnel} do
        local c={url=url,times={}}
        local ok,ws=pcall(net.websocket,{
            url=url,ca_pem=opts.ca_pem,max_message=opts.max_message,
            on_open=function() probe(c) end,
            on_message=function(socket,data,kind)
                if winner==c then return opts.on_message(socket,data,kind) end
                if c.failed or c.score then return end
                local reply=kind=="binary" and codec:pdecode("Server",data).account
                -- Older gateways echo the probe ID with EXPIRED before
                -- login. It is a valid round trip, not a guest rejection.
                if not reply or reply.action~="probe" or reply.request~=c.request
                        or (reply.error and reply.error~="EXPIRED") then
                    c.failed=true
                    return
                end
                local times=c.times
                times[#times+1]=clock-c.sent
                if #times<3 then return probe(c) end
                table.sort(times)
                c.score=times[2]
                -- Don't hold up a fast path waiting for a blocked port.
                deadline=math.min(deadline,clock+.2)
            end,
            on_close=function(socket,code,reason)
                if winner==c then return opts.on_close(socket,code,reason) end
                c.failed=true
            end,
        })
        if ok and ws then
            c.ws=ws
            pool[#pool+1]=c
        end
    end
    function race:close()
        for _,c in ipairs(pool) do c.ws:close() end
    end
    function race:send_binary(data)
        return winner and winner.ws:send_binary(data)
    end
    function race:update(dt)
        if winner then return winner.ws:update(dt) end
        clock=clock+dt
        local best,waiting
        for _,c in ipairs(pool) do
            if not c.failed and not pcall(c.ws.update,c.ws,dt) then c.failed=true end
            if c.failed then c.ws:close()
            elseif not c.score then waiting=true
            elseif not best or c.score<best.score then best=c end
        end
        if waiting and clock<deadline then return end
        if not best then return opts.on_close(self,nil,"no route") end
        winner=best
        for _,c in ipairs(pool) do
            if c~=winner then c.ws:close() end
        end
        opts.on_open(winner.ws,winner.url)
    end
    return race
end

return M
