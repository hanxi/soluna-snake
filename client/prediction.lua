-- The server owns collisions, growth and abilities. Only movement is replayed.
local rules=require "shared.rules"
local M={window=.6}
local capacity=math.floor(M.window*60)
local function delta(d,size) return (d+size/2)%size-size/2 end

-- Reuse immutable authoritative samples. Only the array and newly simulated
-- points belong to the prediction, so rollback cannot edit the next delta.
local function restore(g,me)
    local target=g.stats.target
    local body=g.logic and g.logic.body or {}
    for i=#me.body+1,#body do body[i]=nil end
    table.move(me.body,1,#me.body,1,body)
    local s={body=body,length=me.maxLength,dx=me.dx,dy=me.dy,
        target=target and target*math.pi/32768,boost=me.boost,tick=g.tick}
    g.logic=s
    return s
end

local function simulate(g,s,input)
    if input.target then s.target=input.target end
    s.boost=input.boost
    rules.turn(s,true)
    local body=s.body
    local stride=s.boost and 2 or 1
    local h=body[1]
    table.move(body,1,math.min(#body,s.length-stride),stride+1)
    for i=stride,1,-1 do
        h={x=(h.x+4*s.dx)%g.width,y=(h.y+4*s.dy)%g.height}
        body[i]=h
    end
    s.tick=s.tick+1
end

function M.reset(g,me)
    g.inputs,g.steps,g.phase={},0,g.tick
    g.phasePeak,g.phaseStart,g.clockPhase,g.clockTicks=nil,0,nil,nil
    restore(g,me)
end

function M.step(g)
    g.steps=g.steps+1
    local slot=(g.steps-1)%capacity+1
    local input=g.inputs[slot] or {}
    input.target,input.boost,input.seq=g.target,g.boost,g.inputSeq
    g.inputs[slot]=input
    simulate(g,g.logic,input)
end

function M.replay(g,me)
    -- Map the fixed local step counter to server time. Packet bunching must
    -- not slow the clock. Half the baseline RTT estimates time in transit.
    local phase=g.tick-g.steps
    -- Keep the best arrival over a one-second window. Ignore sub-frame
    -- noise, but rebase if the server clock really falls behind.
    g.phasePeak=math.max(phase,g.phasePeak or phase)
    g.phase=math.max(phase,g.phase)
    if g.steps-g.phaseStart>=60 then
        if g.phase-g.phasePeak>=2 then g.phase=g.phasePeak end
        g.phasePeak,g.phaseStart=nil,g.steps
    end
    local lead=math.min(9,(g.baseRTT or 0)*30)
    local ahead=g.phase-phase+lead
    if g.snapshotAge then
        -- Sample time already includes transit and queueing. Filter the
        -- tick offset, not packet age, so late packets do not move the clock.
        local observed=phase+(g.snapshotAge-g.accumulator)*60
        local prev=g.clockPhase or observed
        g.clockPhase=prev+math.max(-.25,math.min(.25,(observed-prev)*.125))
        -- Hysteresis prevents 10 ms timestamp rounding from toggling
        -- between two replay lengths at a half-tick boundary.
        if not g.clockTicks or math.abs(g.clockPhase-g.clockTicks)>.75 then
            g.clockTicks=math.floor(g.clockPhase+.5)
        end
        ahead=g.clockTicks-phase
    else
        g.clockPhase,g.clockTicks=nil,nil
    end
    local count=math.min(capacity,g.steps,math.max(0,math.floor(ahead+.5)))
    local s=restore(g,me)
    local confirmed={target=s.target,boost=s.boost}
    for step=g.steps-count+1,g.steps do
        local input=g.inputs[(step-1)%capacity+1]
        -- Acknowledged controls are already reflected in the snapshot.
        -- Older servers omit target, so retain the recorded direction there.
        if input.seq<=g.stats.ack and confirmed.target then input=confirmed end
        simulate(g,s,input)
    end
end

function M.error(g,p)
    local h=g.logic.body[1]
    return delta(h.x-p.body[1].x,g.width),delta(h.y-p.body[1].y,g.height)
end

return M
