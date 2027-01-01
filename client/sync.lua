-- The gateway and room share a Skynet monotonic clock (centiseconds).
-- Local times are seconds since joining. No wall clock is required.
local M={}

function M.reset(g)
    g.rtt,g.jitter,g.baseRTT,g.probe=nil,0,nil,nil
    g.clockOffset,g.calibratedAt,g.clockPhase,g.snapshotAge=nil,nil,nil,nil
    g.clockTicks=nil
    g.metrics={frames=0,packets=0,elapsed=0,gap=0,frame=0,error=0}
end

function M.pong(g,msg,now)
    if not g.probe or msg.pong~=g.probe then return end
    g.probe=nil
    local sent=g.probeTime
    local sample=now-sent
    if sample<=0 or sample>=2 then return end
    local rx,tx=msg.received,msg.replied
    if rx and tx and tx>=rx then
        local network=sample-(tx-rx)/100
        if network<=0 then return end
        sample=network
        -- Prefer low-delay probes. Queuing on one leg biases the midpoint.
        if not g.baseRTT or sample<=g.baseRTT+.025 then
            local offset=((rx/100-sent)+(tx/100-now))*.5
            if g.clockOffset then offset=g.clockOffset+(offset-g.clockOffset)*.2 end
            g.clockOffset,g.calibratedAt=offset,now
        end
    end
    local prior=g.rtt or sample
    g.jitter=g.jitter*.75+math.abs(sample-prior)*.25
    g.rtt=prior+(sample-prior)*.125
    g.baseRTT=math.min(sample,(g.baseRTT or sample)+.005)
end

function M.snapshot(g,state,now)
    local m=g.metrics
    m.packets=m.packets+1
    if m.last then m.gap=math.max(m.gap,now-m.last) end
    m.last=now
    g.snapshotAge=nil
    if state.sampled and g.clockOffset then
        local age=now+g.clockOffset-state.sampled/100
        -- A delayed pong can bias the first midpoint behind the room.
        -- A snapshot cannot have been sampled in the future. Constrain
        -- the estimate within the measured path's uncertainty, allowing
        -- one Skynet clock quantum for rounding. Reject unrelated clocks.
        if age<-(.04+(g.rtt or 0)*.5) or age>=1 then return end
        if age<-.01 then g.clockOffset=g.clockOffset-age end
        g.snapshotAge=math.max(0,age)
    end
end

function M.frame(g,dt)
    local m=g.metrics
    if not m then return end
    m.frames,m.elapsed=m.frames+1,m.elapsed+dt
    m.frame=math.max(m.frame,dt)
    if m.last then m.gap=math.max(m.gap,g.presentationTime-m.last) end
    if m.elapsed>=1 then
        m.fps,m.rate=m.frames/m.elapsed,m.packets/m.elapsed
        m.maxFrame,m.maxGap,m.maxError=m.frame,m.gap,m.error
        m.frames,m.packets,m.elapsed,m.frame,m.gap,m.error=0,0,0,0,0,0
    end
end

return M
