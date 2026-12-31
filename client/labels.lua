-- Compact bitmap labels for the mode switch, no font dependency.
local letters={
    A="25755",C="34443",E="74647",F="74644",I="72227",L="44447",
    N="57775",O="25552",R="65655",T="72222",X="55255",
    Y="55222",W="55775",U="55557",S="74217",D="65556",
}
return function(texture)
    for _,text in ipairs{"ONLINE","EXIT","WAIT","RETRY","OFFLINE"} do
        texture(text,192,function(x,y)
            local d=math.sqrt(math.max(0,math.abs(x)-60)^2+y*y)-30
            local u,v=math.floor(x/6+2*#text-.5),math.floor(y/6+2.5)
            if u>=0 and u//4<#text and v>=0 and v<5 then
                local glyph=letters[text:sub(u//4+1,u//4+1)]
                if tonumber(glyph:sub(v+1,v+1)) & (4>>(u%4))~=0 then
                    return string.char(255,255,255,255)
                end
            end
            local a=math.min(255,math.max(0,math.floor((.5-d)*255)))
            if text=="ONLINE" then return string.char(46,132,120,a) end
            return string.char(68,85,115,a)
        end)
    end
end
