-- The gateway authenticates both the lobby socket and each new game socket.
-- Only a SHA-256 digest of the random bearer credential goes to Mongo.
local mongo=require "skyext.mongo_conn"
local router=require "skyext.entity.router"
local crypto=require "crypto"
local catalog=require "shared.catalog"
local nickname=require "shared.nickname"
local M={}
local function collection(name) return mongo.get_collection("pebble",name) end
local function digest(token) return crypto.base64urlencode(crypto.sha256(token)) end

function M.identify(token)
    if type(token)~="string" or #token~=43 then return nil,"EXPIRED" end
    local row=collection("guests"):find_one({_id=digest(token)})
    if not row then return nil,"EXPIRED" end
    return row.rid
end

function M.call(id,cmd,...)
    local called,ok,result,reason=pcall(router.call,"player",id,cmd,...)
    if not called or not ok then return nil,"STORAGE" end
    return result,reason
end

local function register()
    local token=crypto.base64urlencode(crypto.random_bytes(32))
    local counter=collection("counters"):find_and_modify{
        query={_id="player"},update={["$inc"]={sequence=1}},new=true,upsert=true,
    }
    local rid=10000000+counter.value.sequence
    local now=os.time()
    assert(collection("player"):safe_insert{
        rid=rid,name="小蛇"..rid,_version=0,created=now,owned=1,equipped=1,classic=0,battle=0,
    })
    assert(collection("guests"):safe_insert{_id=digest(token),rid=rid,created=now})
    return rid,token
end

local function login(guest)
    local id,issued
    if guest then
        local err
        id,err=M.identify(guest)
        if not id then return nil,err end
    else id,issued=register() end
    local answer,err=M.call(id,"login")
    if not answer then
        -- Registration is already durable. Let the client retry loading this
        -- same guest if the entity or its initial credit is temporarily unavailable.
        if issued then return {guest=issued,error=err or "STORAGE"} end
        return nil,err
    end
    answer.guest,answer.roles,answer.packs=issued,catalog.roles,catalog.packs
    answer.mock=os.getenv("MOCK_RECHARGE")~="0"
    return answer
end

function M.request(id,q)
    -- Echo the request ID through the gateway without creating an account.
    if q.action=="probe" and not id then return {} end
    if q.action=="login" and not id then return login(q.guest) end
    if not id then return nil,"EXPIRED" end
    if q.action=="leaders" then
        local mode=q.mode
        if mode~="classic" and mode~="battle" then return nil,"MODE" end
        local rows=collection("player"):find_many({[mode]={["$gt"]=0}},{
            projection={rid=1,name=1,[mode]=1},sort={{[mode]=-1},{rid=1}},limit=10})
        local leaders={}
        for i,p in ipairs(rows) do leaders[i]={id=p.rid,name=p.name,best=p[mode]} end
        return {leaders=leaders,mode=mode}
    end
    if q.action=="profile" then return M.call(id,"profile") end
    if q.action=="rename" then
        if not nickname.valid(q.name) then return nil,"BAD_NAME" end
        return M.call(id,"rename",q.name)
    end
    if q.action=="buy" or q.action=="equip" then
        if not catalog.roles[q.value] then return nil,"PRODUCT" end
        return M.call(id,q.action,q.value)
    end
    if q.action=="recharge" then
        if os.getenv("MOCK_RECHARGE")=="0" then return nil,"DISABLED" end
        if not q.value or not catalog.packs[q.value-100] or not q.request or #q.request<12
            or #q.request>64 or q.request:find("[^%w_-]") then return nil,"PRODUCT" end
        return M.call(id,"recharge",q.value,q.request)
    end
    return nil,"ACTION"
end

return M
