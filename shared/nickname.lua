local M={limit=12}

function M.allowed(cp)
    return cp>=48 and cp<=57 or cp>=65 and cp<=90 or cp>=97 and cp<=122
        or cp>=0x4e00 and cp<=0x9fff
end

function M.valid(name)
    if type(name)~="string" or #name==0 or #name>M.limit*3 then return false end
    local n=utf8.len(name)
    if not n or n>M.limit then return false end
    for _,cp in utf8.codes(name) do
        if not M.allowed(cp) then return false end
    end
    return true
end
return M
