local ui=require "client.ui"
local social=require "client.social"
local globe=require "client.globe"
local catalog=require "shared.catalog"
local text,button=ui.text,ui.button
local M={}
local causes={airstrike="遭到全球轰炸",duel="无敌相撞，双方阵亡",mole="被地鼠撞击",pea="被豌豆击中",fire="被火球击中",bomb="进入炸弹爆炸范围",crash="撞上了蛇身"}
local modes={classic="经典模式",battle="技能乱斗",trial="角色试用"}
local function duration(seconds)
    return ("%02d:%02d"):format(seconds//60,seconds%60)
end
local function delta(x,w) return (x+w/2)%w-w/2 end

function M.effects(g,h)
    for _,b in ipairs(g.shots) do
        local x=h.x+delta(b.x-h.x,g.width)
        local y=h.y+delta(b.y-h.y,g.height)
        local left=math.max(0,b.left-g.age*60)
        if b.kind==catalog.blastKind then
            ui.draw("nova",x,y,1.1-.6*left/18)
        elseif b.kind==5 then
            if b.left<=60 then
                ui.draw("warning",x,y,1)
                text(("%.1f"):format(left/60),x,y-50,90,23,ui.orange)
            end
            ui.draw("power5",x,y,.35+.05*math.sin(left*.6))
        else
            local d=math.min(.1,g.age)*60*14
            ui.batch:layer(1,b.angle,x+math.cos(b.angle)*d,y+math.sin(b.angle)*d)
            if b.kind~=8 then ui.draw("halo",-15,0,1.2) end
            ui.batch:layer(1,math.pi/2,0,0)
            ui.draw("power"..b.kind,0,0,b.kind==8 and .20 or .33)
            ui.batch:layer()
            ui.batch:layer()
        end
    end
end

local function stats(s,y)
    for i,v in ipairs{{"最长",s.peak.." 节"},{"击杀",s.kills},{"用时",duration(s.duration)},{"复活",s.revives}} do
        local x=(i-2.5)*157
        text(v[2],x,y,150,32,ui.ink)
        text(v[1],x,y+48,150,23,ui.muted)
    end
end
local function over(g,a)
    local s=g.result or g.stats
    local role=catalog.roles[s.role]
    ui.modal(710,580)
    local trial=g.mode=="trial"
    local title=trial and "角色试用" or modes[g.mode].."   第 "..s.rank.." 名"
    text(title,0,-215,640,38)
    ui.draw("power"..s.role,-162,-142,.33)
    text(role.name.."   "..s.score.." 分",42,-142,375,27,ui.teal)
    stats(s,-52)
    if g.result then
        if trial then text("试用结束，不计入战绩",0,91,620,28,ui.muted)
        else
            ui.draw("coin",-113,78,.30)
            text("获得 "..s.reward.." 蛇币",37,78,293,31,ui.orange)
            text(("完赛 %d   ·   击杀 %d   ·   名次 %d"):format(catalog.completion,
                catalog.perKill*s.kills,catalog.prizes[s.rank] or 0),0,133,624,22,ui.muted)
        end
        button("home","返回大厅",-158,208,275,80,ui.blue)
        button("again","再来一局",158,208,275,80,ui.hot)
    else
        local killer=s.killer and catalog.roles[s.killer]
        local cause=(causes[s.cause] or "本局结束")..(killer and "  ·  "..killer.name or "")
        text(cause,0,69,668,25,ui.orange)
        if g.mode=="battle" and s.revives<catalog.maxRevives then
            local cost=catalog.reviveCost
            local poor=a.profile.coins<cost
            text(("余额 %d 蛇币   ·   还可复活 %d 次"):format(a.profile.coins,catalog.maxRevives-s.revives),0,131,620,24,ui.muted)
            button("finish","结束结算",-172,210,262,80,ui.blue)
            button(poor and "coins" or "revive",poor and "补充蛇币" or "复活  "..cost,145,210,320,80,ui.hot,"coin")
        else
            text(trial and "试用对局无奖励" or g.mode=="classic" and "经典模式不可复活" or "复活次数已用完",0,131,602,23,ui.muted)
            button("finish",trial and "结束试用" or "结束结算",0,210,376,80,ui.hot)
        end
    end
    ui.group()
end
local function seconds(ticks) return math.ceil((ticks or 0)/60).." 秒" end
local function skill(g,x,y)
    local r,s=catalog.roles[g.role],g.stats
    local enabled=g.mode~="classic"
    local active=enabled and r.uses
    local down=active and ui.target("cast",x,y,160,170)
    ui.draw("button",x,y-15+(down and 4 or 0),.59)
    if active and s.cooldown>0 then
        text(("%.1f"):format(s.cooldown/60),x,y-16,116,39,ui.orange)
    else
        ui.draw("power"..g.role,x,y-16,.48)
    end
    local label=r.skill
    if not enabled and (r.uses or r.duration) then
        label=label.."  禁用"
    elseif r.uses==-1 then
        label=label..((g.player.passive or 0)>0 and "  已开启" or "  无限次")
    elseif s.orbit then
        label="轰炸模式"
    elseif active then
        label=label..(g.aim and "  取消" or "  ×"..s.uses)
    elseif r.duration then
        local remaining=g.player.passive or 0
        label=label.."  "..(remaining>0 and seconds(remaining) or "已结束")
    end
    ui.box(x,y+68,192,46,0xeeeff6ff,23)
    text(label,x,y+68,188,22,enabled and ui.ink or ui.muted)
end
local function status(g)
    local p=g.player
    local x,y=ui.w-112,ui.h-125
    local msg
    if p.frozen>0 then msg="冻结  "..seconds(p.frozen)
    elseif p.shield>0 then msg="复活保护  "..seconds(p.shield)
    elseif p.immune>0 then msg="抗冻  "..seconds(p.immune)
    elseif g.aim then msg="点击空地瞬移，再按技能取消" end
    if msg then
        ui.box(ui.w/2,ui.h/2-114,410,56,0xee375375,28)
        text(msg,ui.w/2,ui.h/2-114,384,24,ui.white)
    end
    skill(g,x,y)
    if ui.w<1020 then y=y-183 else x,y=x-150,y-54 end
    local down=ui.target("speed",x,y,122,142)
    ui.draw("button",x,y+(down and 4 or 0),.47)
    ui.draw("boost",x,y,.36)
    text(g.boost and "减速" or "加速",x,y+68,116,22,g.boost and ui.orange or ui.ink)
end
local function milliseconds(seconds)
    return seconds and ("%.0f ms"):format(seconds*1000) or "--"
end

local function network(g)
    local m=g.metrics
    if not m then return end
    local fps=m.fps and ("%.0f FPS"):format(m.fps) or "-- FPS"
    local alert=g.age>=.3 or (g.rtt or 0)>.2
    ui.target("network",134,135,214,46)
    ui.box(134,135,214,40,0xee375375,20)
    text(fps.."   "..milliseconds(g.rtt)..(g.showNetwork and "  −" or "  +"),
        134,135,200,19,alert and ui.orange or ui.white)
    if not g.showNetwork then return end
    ui.box(172,245,290,170,0xf2375375,20)
    local function row(i,name,value)
        local y=181+i*26
        text(name,108,y,126,18,ui.white,"L")
        text(value,236,y,126,18,ui.white,"R")
    end
    row(0,"最长帧耗时",milliseconds(m.maxFrame))
    row(1,"往返抖动",milliseconds(g.rtt and g.jitter))
    row(2,"快照频率",m.rate and ("%.0f Hz"):format(m.rate) or "--")
    row(3,"最长收包间隔",milliseconds(m.maxGap))
    row(4,"最大位置偏差",m.maxError and ("%.1f px"):format(m.maxError) or "--")
    row(5,g.routeLabel and g.routeLabel.." · 时钟" or "时钟校准",g.snapshotAge and "已校准" or "估算中")
end

function M.draw(g,a,lobby,panel)
    local w,h=ui.w,ui.h
    if g.notice then lobby.error(g.notice) g.notice=nil end
    if g.state=="connecting" then
        ui.box(w/2,h/2,372,110,0xf5f5faff,32)
        text(g.tick and "正在重连…" or "正在加入房间…",w/2,h/2,340,31)
        ui.icon("home","home",w-72,69,84)
        return
    end
    if g.dead then
        over(g,a)
        if lobby.page=="pay" then lobby.checkout() end
        return
    end
    local elapsed=g.explosionAt and g.presentationTime-g.explosionAt
    if g.stats.orbit or (elapsed and elapsed<.85) then
        globe.flight(ui,g,elapsed)
        ui.icon("home","home",w-72,69,84)
        if g.stats.orbit then skill(g,w-112,h-125) end
        return
    end
    ui.plate(172,65,290,80,0xf5f5faff,36)
    ui.draw("power"..g.role,73,65,.34)
    text(g.score.." 分",202,49,194,27,ui.ink)
    text("最长 "..g.stats.peak.." 节   击杀 "..g.stats.kills,207,84,208,19,ui.teal)
    ui.icon("home","home",w-72,69,84)
    local syncing=g.tick and g.age>=.6
    if not syncing and g.role~=9 and g.role~=10 and g.role~=11 and (g.mode=="battle" or g.mode=="trial") then
        local compact=w<940
        local x,y=w/2,compact and 125 or 65
        local level,total=g.stats.level or 0,catalog.skillLevels
        ui.box(x,y,284,compact and 34 or 66,0xf5f5faff,30)
        ui.draw("berry",x-110,y,compact and .48 or .65)
        text(("等级 %d/%d"):format(level,total),x-40,y,100,22,ui.ink)
        for i=1,total do
            ui.box(x+10+i*21,y,17,24,i<=level and ui.hot or 0xffcbd7e5,7)
        end
    end
    globe.draw(ui.batch,ui.draw,g,w,h)
    if g.largeMap then
        local y=h-386-(w<960 and 170 or 0)
        ui.box(193,y,316,54,0xf5f5faff,27)
        local pos=g.camera
        text(("X %d   Y %d"):format(pos.x%g.width//1,pos.y%g.height//1),193,y,286,23,ui.ink)
    end
    status(g)
    social.board(ui.batch,g,w,h,panel)
    network(g)
end
return M
