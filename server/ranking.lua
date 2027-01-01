-- Read scores from the same world tick as the state packet.
return function(world,clients)
    local players,order={},{}
    for id,c in pairs(clients) do
        local p=world.players[id]
        players[#players+1]={id=id,name=c.name,life=p.life,online=c.online,
            score=p.snake and p.snake.score or p.score,final=not p.snake and p.score or nil}
        order[#order+1]=id
    end
    table.sort(order,function(a,b)
        local p,q=world.players[a],world.players[b]
        local x=p.snake and p.snake.score or p.score
        local y=q.snake and q.snake.score or q.score
        if x~=y then return x>y end
        if p.scored~=q.scored then return p.scored<q.scored end
        return a<b
    end)
    return players,order
end
