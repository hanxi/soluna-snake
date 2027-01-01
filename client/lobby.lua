local ui=require "client.ui"
local menu=require "client.menu"
local social=require "client.social"
local catalog=require "shared.catalog"
local text,box,button=ui.text,ui.box,ui.button
local errors={EXPIRED="本机凭据已失效",BAD_NAME="昵称限 1 到 12 个汉字、字母或数字",FUNDS="蛇币不足",
    LOCKED="请先解锁角色",PRODUCT="商品暂不可用",STORAGE="保存失败，请重试",OWNED="已拥有这个角色",
    DISABLED="模拟购买已关闭",CONFLICT="订单信息不一致",BUSY="房间已满，稍后再试",PLAYING="这个游客正在另一场对局中",
    RESUME_EXPIRED="对局已结束，正在刷新游客资料",
    TARGET="请选择视野内的空地",COOLDOWN="技能冷却中",FROZEN="冻结中，暂时无法行动",EMPTY="技能次数已用完",
    SHIELD="保护期间无法使用技能",LIFE="当前无法复活",OFFLINE="暂时连不上服务器",MODE="模式暂不可用"}

local function detail(r)
    if r.duration then return "开局自动生效  ·  "..(r.duration//60).." 分钟" end
    if r.id==9 then return "每局 5 次  ·  每次持续 20 秒" end
    if r.uses==-1 then return "无限次  ·  开启后持续至死亡" end
    if r.id==11 then return "每局一次  ·  起飞后按轰炸" end
    if r.uses==1 then return "初始 1 次" end
    if r.uses then return "初始 "..r.uses.." 次  ·  冷却 "..r.cooldown.." 秒" end
    return "初始角色  ·  永久拥有"
end

local function decorate(snake)
    local w,h,t=ui.w,ui.h,ui.time
    for x=w/2%88,w,88 do
        for y=h/2%88,h,88 do ui.draw("dot",x,y) end
    end
    local wide=w>=1120
    local spread=wide and 55 or (h<1550 and 95 or 50)
    menu.ribbon(ui.batch,snake,3,-12-spread,wide and h*.96 or h*.76,2.25,-1.05,1.7+.4*math.sin(t))
    menu.ribbon(ui.batch,snake,4,w+22+spread,wide and h*.105 or h*.13,2.15,2.18,1.9+.4*math.sin(t+.9))
end

local function hero(snake,id,x,y,factor)
    local t=ui.time
    local wave=.31*math.sin(t*1.8)
    menu.ribbon(ui.batch,snake,1,x-26*factor,y+8*factor,1.78*factor,-.07,wave,id)
    ui.draw("fruitShade",x+188*factor,y-5*factor,1.55*factor)
    ui.draw("berry",x+188*factor,y+(-14+wave*12)*factor,1.55*factor)
    ui.draw("spark",x-130*factor,y-78*factor,.28*factor)
    ui.draw("spark",x+142*factor,y+61*factor,.37*factor)
end

return function(account)
    local a=account
    local L={page="home",filter="all",mode="battle"}
    local notice,expires,returnPage,selected,buying
    function L.toast(value)
        notice,expires=value,(ui.time or 0)+2.6
    end
    function L.error(key) L.toast(errors[key] or "连接中断，请重试") end
    function L.messages()
        if notice and ui.time<expires then ui.toast(notice) end
    end
    local function request(action,value)
        if a.request(action,value) then return true end
        if not a.ready then L.error("OFFLINE") else L.toast("正在处理，请稍候") end
    end
    social.rename=function(name) request("rename",name) end
    function a.onreply(r)
        if r.profile then social.name=r.profile.name end
        if r.error then
            L.error(r.error)
            if r.error=="FUNDS" then L.pay("shop") end
            return
        end
        if r.action=="login" then
            selected=selected or r.profile.equipped
            if a.unsaved then L.toast("无法保存游客凭据，请勿关闭游戏")
            elseif r.bonus then L.toast((r.bonus==catalog.initial and "新手礼物  +" or "每日登录  +")..r.bonus.." 蛇币") end
        elseif r.action=="recharge" then
            L.toast("模拟购买成功  +"..r.amount.." 蛇币")
        elseif r.action=="buy" then
            L.page,L.filter="shop","all"
            L.toast("已解锁"..a.roles[buying].name.."，可以装备了")
        elseif r.action=="equip" then
            selected=r.profile.equipped
            L.toast("已装备"..a.roles[selected].name)
        elseif r.action=="rename" then L.toast("昵称已保存") end
    end
    function L.pay(from)
        returnPage=from or L.page
        L.page="pay"
    end
    function L.home()
        social.finish(true)
        L.page,L.filter="home","all"
        if a.profile then selected=a.profile.equipped end
    end
    function L.back()
        social.finish()
        if L.page=="pay" then L.page=returnPage or "home"
        elseif L.page=="confirm" then L.page="shop"
        else L.home() end
    end
    local function list()
        local ids={}
        for id in ipairs(a.roles) do
            if L.filter=="all" or a.owned(id)==(L.filter=="owned") then ids[#ids+1]=id end
        end
        return ids
    end
    local function cycle(step)
        local ids=L.page=="home" and a.profile.owned or list()
        for i,id in ipairs(ids) do
            if selected==id then
                selected=ids[(i-1+step)%#ids+1]
                if L.page=="home" and selected~=a.profile.equipped then request("equip",selected) end
                return
            end
        end
    end
    function L.act(action)
        if action=="nickname" then social.edit() return end
        social.finish()
        if action=="back" then L.back()
        elseif action=="offline" or action=="github" then return action
        elseif action=="retry" then a.retry()
        elseif action=="reset" then L.page="expired"
        elseif action=="new" then a.retry(true) L.home()
        elseif not a.ready then L.error("OFFLINE")
        elseif action=="coins" then
            if L.page~="pay" then L.pay() end
        elseif action=="profile" then L.page="profile"
        elseif action=="shop" then L.page,L.filter,selected="shop","all",a.profile.equipped
        elseif action=="all" or action=="owned" or action=="locked" then
            L.filter=action
            local ids=list()
            selected=ids[1]
        elseif action=="prev" or action=="next" then cycle(action=="prev" and -1 or 1)
        elseif action=="buy" then
            if a.profile.coins<a.roles[selected].price then
                L.pay("shop")
                L.toast("还差 "..(a.roles[selected].price-a.profile.coins).." 蛇币")
            else buying,L.page=selected,"confirm" end
        elseif action=="accept" then request("buy",buying)
        elseif action=="equip" then request("equip",selected)
        elseif action=="leaders" or action=="rankBattle" or action=="rankClassic" then
            local mode=action=="rankClassic" and "classic" or "battle"
            if request("leaders",mode) then L.mode,L.page=mode,"leaders" end
        elseif action=="battle" or action=="classic" or action=="trial" then
            -- The leaderboard reply cannot change the profile used for matchmaking.
            if a.pending and a.pending.action~="leaders" then L.toast("正在保存，请稍候") return end
            return action,action=="trial" and selected or a.profile.equipped
        elseif action:match("^role%d+$") then selected=tonumber(action:sub(5))
        elseif action:match("^pack%d+$") then request("recharge",tonumber(action:sub(5))) end
    end
    local function home(snake)
        local w,h=ui.w,ui.h
        local wide=w>=1120
        local k=wide and math.min(1.16,(w-80)/1100,(h-190)/560) or math.min(1.24,(h-180)/790,w/640)
        local p=a.profile
        local x=wide and -270 or 0
        local y=wide and -56 or -308
        ui.group(w/2,h/2+8,k)
        hero(snake,p and p.equipped or 1,x,y,1.16)
        ui.draw("wordmark",x,y+161,.47)
        if p then
            local r=a.roles[p.equipped]
            local cy=y+276
            if #p.owned>1 then
                ui.icon("prev","chev",x-199,cy,68,math.pi)
                ui.icon("next","chev",x+199,cy,68)
            end
            ui.target("shop",x,cy,314,86)
            ui.draw("power"..r.id,x-112,cy,.30)
            text(r.name,x+30,cy-14,218,30)
            text(r.skill,x+30,cy+23,218,22,ui.teal)
        end
        local bx,by=wide and 268 or 0,wide and -140 or 94
        if a.ready then
            button("battle","技能乱斗",bx,by,446,108,ui.hot,"vs",39)
            button("classic","经典模式",bx,by+133,446,102,ui.paper,"classic",36)
        else
            text(errors[a.error] or "游客登录中…",bx,by,460,30,ui.muted)
            if a.error then
                local invalid=a.error=="EXPIRED"
                button(invalid and "reset" or "retry",invalid and "注册新游客" or "重新连接",bx,by+114,376,88,ui.hot)
            end
        end
        local names={{"shop","book","角色图鉴"},{"leaders","cup","排行榜"},{"offline","padIcon","单机练习"}}
        for i,item in ipairs(names) do
            local tx,ty=bx+(i-2)*166,by+268
            local down=ui.target(item[1],tx,ty,150,130)
            ty=ty+(down and 4 or 0)
            ui.draw("button",tx,ty-16,.40)
            ui.draw(item[2],tx,ty-16,.35)
            text(item[3],tx,ty+52,150,25)
        end
        ui.group()
        if p then
            ui.wallet(p,146,64)
            local px=w-193
            local down=ui.target("profile",px,64,326,76)
            ui.plate(px,down and 67 or 64,326,76,ui.paper,38)
            ui.draw("power"..p.equipped,px-119,64,.34)
            local units=(#p.name+utf8.len(p.name)*2)/5
            text(p.name,px+28,48,225,math.min(25,math.floor(222/units)),ui.ink)
            text("ID "..p.id,px+28,79,225,20,ui.muted)
        end
        if p and (h>1550 or wide) then
            local tip=not wide and "滑动或拖动摇杆转向  ·  点击技能施放" or "方向键 / WASD 转向    空格施放技能    Shift 加速"
            text(tip,w/2,h-(not wide and 182 or 58),math.min(660,w-100),22,ui.muted)
        end
        ui.icon("github","github",w-64,h-64,74)
    end
    local function heading(name,height)
        local y=-height/2+62
        button("back","返回",-265,y,132,62,ui.blue,nil,25)
        text(name,0,y,350,36)
    end
    local function shop(snake)
        ui.modal(720,742)
        heading("角色图鉴",742)
        ui.wallet(a.profile,218,-309)
        for i,f in ipairs{{"all","全部"},{"owned","已拥有"},{"locked","未解锁"}} do
            local x=(i-2)*198
            button(f[1],f[2],x,-219,182,58,L.filter==f[1] and ui.aqua or ui.blue,nil,24)
        end
        local ids=list()
        local spacing=math.min(84,702/#ids)
        for i,id in ipairs(ids) do
            local x=(i-(#ids+1)/2)*spacing
            ui.target("role"..id,x,-132,spacing,84)
            local size=math.min(78,math.floor(spacing)-2)
            box(x,-132,size,size,selected==id and ui.hot or ui.line,size/2)
            box(x,-132,size-8,size-8,a.owned(id) and ui.white or ui.blue,(size-8)/2)
            ui.draw("power"..id,x,-132,.35)
        end
        local r=a.roles[selected]
        if r then
            hero(snake,selected,0,-8,.87)
            if #ids>1 then
                ui.icon("prev","chev",-280,-6,72,math.pi)
                ui.icon("next","chev",280,-6,72)
            end
            text(r.name.."  ·  "..r.skill,0,89,668,32)
            text(detail(r),0,140,660,25,ui.teal)
            text(r.tip,0,192,666,23,ui.muted)
            local owned=a.owned(selected)
            local active=a.profile.equipped==selected
            button("trial","免费试用",-188,286,248,82,ui.blue)
            if owned then
                local action,color="equip",ui.hot
                if active then action,color=nil,ui.line end
                button(action,active and "已装备" or "装备角色",141,286,344,82,color)
            else button("buy",r.price.."  解锁",141,286,344,82,ui.hot,"coin") end
        else text("你已集齐所有角色",0,32,620,34,ui.teal) end
        ui.group()
    end
    local function checkout()
        ui.modal(720,642)
        heading("蛇币商店",642)
        ui.wallet(a.profile,219,-259)
        text("1 元 = 100 蛇币",0,-161,640,37,ui.orange)
        text(a.mock and "模拟购买，点击立即到账，不会实际扣款" or "此服务器已关闭模拟购买",0,-104,668,24,ui.muted)
        for i,pack in ipairs(a.packs) do
            local x,y=((i-1)%4-1.5)*162,22+((i-1)//4)*178
            local id
            if a.mock and not a.pending then id="pack"..pack.id end
            if ui.target(id,x,y,150,158) then y=y+4 end
            ui.plate(x,y,148,154,ui.white,23)
            ui.draw("coin",x,y-41,.31)
            text(pack.coins,x,y+3,138,26)
            box(x,y+47,126,44,id and ui.hot or ui.muted,21)
            text(pack.yuan.." 元",x,y+47,120,24,ui.white)
        end
        ui.group()
    end
    local function leaders()
        ui.modal(720,740)
        heading("最高长度榜",740)
        button("rankBattle","技能乱斗",-144,-212,272,64,L.mode=="battle" and ui.aqua or ui.blue)
        button("rankClassic","经典模式",144,-212,272,64,L.mode=="classic" and ui.aqua or ui.blue)
        local rows=a.board==L.mode and a.leaders
        if a.pending then text("加载中…",0,25,510,27,ui.muted)
        elseif not rows then text("未能加载，请点击上方模式重试",0,25,612,27,ui.muted)
        elseif #rows==0 then text("完成一局，争当榜首",0,25,570,30,ui.muted)
        else
            for i,row in ipairs(rows) do
                local y=-135+(i-1)*45
                if row.id==a.profile.id then box(0,y,650,44,ui.blue,16) end
                text(i,-265,y,68,25,i<=3 and ui.orange or ui.muted)
                text(row.name,-3,y,394,25,ui.ink,"L")
                text(row.best.." 节",226,y,160,24,ui.teal,"R")
            end
        end
        text("个人纪录   "..a.profile[L.mode].." 节",0,315,620,25,ui.teal)
        ui.group()
    end
    local function profile(scale)
        ui.modal(720,566)
        heading("游客资料",566)
        local p=a.profile
        text("角色 ID   "..p.id,0,-130,610,26,ui.muted)
        ui.batch:layer(1,0,-48)
        social.field(ui.batch,ui.draw,ui.time,scale*math.min(1.16,(ui.w-48)/720,(ui.h-66)/566),ui.w/2*scale,
            (ui.h/2-48*math.min(1.16,(ui.w-48)/720,(ui.h-66)/566))*scale)
        ui.batch:layer()
        ui.target("nickname",0,-48,418,92)
        for i,v in ipairs{{"场次",p.games},{"最高长度",p.best},{"击杀",p.kills}} do
            text(v[2],(i-2)*196,61,184,36,ui.teal)
            text(v[1],(i-2)*196,108,184,23,ui.muted)
        end
        text("资料保存在服务器，登录凭据仅存于本机。",0,188,656,23)
        text("清除本机数据会失去此游客账号的访问权限。",0,227,656,23,ui.orange)
        ui.group()
    end
    local function confirm()
        ui.modal(694,406)
        local reset=L.page=="expired"
        text(reset and "创建新游客" or "确认解锁",0,-128,628,38)
        if reset then
            text("原凭据无法登录。创建新游客后，",0,-36,632,27)
            text("本机的原凭据将被覆盖。",0,9,632,27,ui.orange)
        else
            local r=a.roles[buying]
            text("花费 "..r.price.." 蛇币永久解锁"..r.name.."？",0,-42,632,27)
            text("解锁后余额  "..(a.profile.coins-r.price).." 蛇币",0,12,632,25,ui.muted)
        end
        button("back","取消",-155,117,258,78,ui.blue)
        button(reset and "new" or "accept",reset and "创建" or "确认购买",155,117,258,78,ui.hot)
        ui.group()
    end
    function L.draw(snake,scale)
        decorate(snake)
        if L.page=="home" then home(snake)
        elseif L.page=="shop" then shop(snake)
        elseif L.page=="profile" then profile(scale)
        elseif L.page=="leaders" then leaders()
        elseif L.page=="pay" then checkout()
        else confirm() end
    end
    L.checkout=checkout
    return L
end
