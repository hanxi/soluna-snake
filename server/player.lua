-- All economic decisions for one player execute on its SkyExt entity queue.
local catalog=require "shared.catalog"
local mongo=require "skyext.mongo_conn"
local value=require "skyext.value"
local H={}
local M={handlers=H}
local function bit(id) return 1<<(id-1) end
local function profile(e)
    local p=e.data
    local owned={}
    for id in ipairs(catalog.roles) do
        if p.owned & bit(id)~=0 then owned[#owned+1]=id end
    end
    return {id=p.rid,revision=p._version,name=p.name,equipped=p.equipped,owned=owned,coins=p.coins,
        games=p.games,kills=p.kills,best=math.max(p.classic,p.battle),classic=p.classic,battle=p.battle}
end

-- The outbox slot is saved atomically with the balance and operation receipt.
-- Idempotent upserts can be repeated after a crash between ledger writes.
local function flush(e)
    if e.data.pending=="" then return end
    local record=value.decode(e.data.pending)
    local function write(name,fields)
        local reply=mongo.get_collection("pebble",name):find_and_modify{
            query={_id=record.rid..":"..record.key},update={["$setOnInsert"]=fields},upsert=true,new=true,
        }
        assert(reply and reply.ok==1 and type(reply.value)=="table","ledger write failed")
    end
    if record.order then write("recharge_orders",record.order) end
    if record.summary then write("match_records",record.summary) end
    record.order,record.summary=nil,nil
    write("coin_transactions",record)
    e.data.pending=""
    assert(e:save())
end
function M.on_load(e)
    flush(e)
end

local function transact(e,kind,ref,input,apply)
    flush(e)
    local key=kind..":"..ref
    local now=os.time()
    local ok,result=pcall(e.operation,e,key,input,function(p,_,data)
        local record={rid=p.rid,key=key,kind=kind,created=now}
        local amount=apply(p,record,data)
        if p.coins+amount<0 then error("FUNDS",0) end
        p.coins=p.coins+amount
        record.amount,record.balance=amount,p.coins
        p.pending=value.encode(record)
        return {amount=amount,summary=record.summary}
    end)
    if not ok then
        local reason=tostring(result):match("(%u+)$")
        if reason=="FUNDS" or reason=="OWNED" then return nil,reason end
        if tostring(result):find("operation key reused",1,true) then return nil,"CONFLICT" end
        error(result,0)
    end
    flush(e)
    return {profile=profile(e),amount=result.amount,summary=result.summary}
end

function H.profile(e) return {profile=profile(e)} end

function H.login(e)
    flush(e)
    local now=os.time()
    local day=(now+8*3600)//86400
    local p=e.data
    p.login=now
    if p.day<day then
        local first=p.day==0
        local reply=assert(transact(e,first and "initial" or "daily",day,day,function(d)
            d.day=day
            return first and catalog.initial or catalog.daily
        end))
        reply.bonus=reply.amount
        return reply
    end
    assert(e:save())
    return H.profile(e)
end

function H.rename(e,name)
    e.data.name=name
    assert(e:save())
    return H.profile(e)
end

function H.equip(e,id)
    if e.data.owned & bit(id)==0 then return nil,"LOCKED" end
    e.data.equipped=id
    assert(e:save())
    return H.profile(e)
end

function H.buy(e,id)
    return transact(e,"buy",id,id,function(p,record)
        if p.owned & bit(id)~=0 then error("OWNED",0) end
        record.role=id
        p.owned=p.owned | bit(id)
        return -catalog.roles[id].price
    end)
end

function H.recharge(e,id,request)
    return transact(e,"recharge",request,id,function(p,record)
        local pack=catalog.packs[id-100]
        record.order={rid=p.rid,request=request,product=id,price_fen=pack.yuan*100,coins=pack.coins,
            payment_type="mock",status="delivered",created=record.created}
        return pack.coins
    end)
end

function H.revive(e,match,life)
    return transact(e,"revive",match..":"..life,life,function() return -catalog.reviveCost end)
end

function H.settle(e,match,summary)
    assert(summary.mode=="classic" or summary.mode=="battle")
    return transact(e,"reward",match,summary,function(p,record,r)
        p.games=p.games+1
        p.kills=p.kills+r.kills
        p[r.mode]=math.max(p[r.mode],r.peak)
        r.reward=catalog.completion+catalog.perKill*r.kills+(catalog.prizes[r.rank] or 0)
        r.created,r.rid,r.match=record.created,p.rid,match
        record.summary=r
        return r.reward
    end)
end
return M
