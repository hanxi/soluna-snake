-- Rebuild a coarse, wrapping interest grid once per broadcast. Keep movement
-- and collision authoritative even when an object has no viewers.
local M={}
local cell=200
local function bucket(x,y,n) return (y%n)*n+x%n end

function M.index(world)
    local grid={}
    local n=world.size//cell
    local function append(p,item)
        local key=bucket(p.x//cell,p.y//cell,n)
        local list=grid[key]
        if not list then list={} grid[key]=list end
        list[#list+1]=item
        return key
    end
    for _,f in ipairs(world.food) do append(f,f) end
    for _,s in ipairs(world.snakes) do
        -- At most 32 pixels between samples, covered by the guard band.
        local last
        for i=1,#s.body,8 do
            local p=s.body[i]
            local key=bucket(p.x//cell,p.y//cell,n)
            if last~=key then last=append(p,s) end
        end
        local tail=s.body[#s.body]
        if last~=bucket(tail.x//cell,tail.y//cell,n) then append(tail,s) end
    end
    for _,b in ipairs(world.shots) do append(b,b) end
    for _,b in ipairs(world.blasts) do append(b,b) end
    return grid
end

function M.viewport(x,y)
    -- A short side is always 800 world pixels. Only the long side varies.
    x=math.min(1600,math.max(400,x or 400))
    y=math.min(1600,math.max(400,y or 400))
    if x<y then x=400 else y=400 end
    return {x=x,y=y}
end

function M.query(world,grid,viewer)
    local h=viewer.snake and viewer.snake.body[1] or viewer.last
    local n=world.size//cell
    local visible,food,shots={},{},{}
    local dx,dy=viewer.view.x+240,viewer.view.y+240
    for y=(h.y-dy)//cell,(h.y+dy)//cell do
        for x=(h.x-dx)//cell,(h.x+dx)//cell do
            local list=grid[bucket(x,y,n)]
            if list then
                for _,o in ipairs(list) do
                    if o.body then
                        if (not o.ghost and not o.flying) or o==viewer.snake then visible[o.id]=true end
                    elseif o.tier then food[#food+1]=o
                    else shots[#shots+1]=o end
                end
            end
        end
    end
    return visible,food,shots
end
return M
