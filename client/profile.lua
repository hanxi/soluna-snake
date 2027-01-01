-- Lobby and match sockets can deliver committed changes out of order.
return function(account,profile)
    if not account or not profile then return end
    local current=account.profile
    if current and current.id==profile.id and current.revision and profile.revision
            and current.revision>profile.revision then return end
    account.profile=profile
end
