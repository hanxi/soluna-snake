local labels,icons,targets
local function noop() end
package.loaded["client.ui"]={
    w=1280,h=720,plate=noop,box=noop,icon=noop,
    draw=function(name,x) if x==1168 then icons[name]=true end end,
    text=function(label,x) if x==600 or x==1168 or x==134 or x==108 or x==236 then labels[label]=true end end,
    target=function(name) targets[name]=true end,
}
package.loaded["client.social"]={board=noop}
package.loaded["client.globe"]={draw=noop}
local hud=require "client.hud"
local g={score=0,player={frozen=0,shield=0,immune=0,passive=180*60},
    stats={peak=4,kills=0,uses=5,cooldown=0}}
local function check(mode,role,label,cast)
    labels,icons,targets={},{},{}
    g.mode,g.role=mode,role
    hud.draw(g)
    assert(labels[label] and icons["power"..role],label)
    assert(targets.speed and targets.cast==cast)
end
check("battle",1,"自由成长")
check("battle",2,"横冲直撞  180 秒")
check("trial",4,"烈焰火球  ×5",true)
check("classic",4,"烈焰火球  禁用")
check("battle",10,"无敌  已开启",true)
g.player.passive=0
check("trial",10,"无敌  无限次",true)
check("battle",7,"幻影隐身  已结束")
g.stats.uses=1
check("battle",8,"豌豆分裂  ×1",true)
g.stats.uses=0
check("trial",8,"豌豆分裂  ×0",true)
g.stats.uses=5
g.aim=true
check("battle",3,"空间穿梭  取消",true)
g.aim=false
g.stats.level=4
check("battle",4,"烈焰火球  ×5",true)
assert(labels["等级 4/5"])
check("classic",4,"烈焰火球  禁用")
assert(not labels["等级 4/5"])

g.metrics={fps=60,maxFrame=.035,rate=20,maxGap=.15,maxError=4.2}
g.age,g.rtt,g.jitter,g.snapshotAge=.02,.08,.005,.04
check("battle",4,"烈焰火球  ×5",true)
assert(targets.network and labels["60 FPS   80 ms  +"] and not labels["最长帧耗时"])
g.showNetwork=true
check("battle",4,"烈焰火球  ×5",true)
assert(labels["35 ms"] and labels["150 ms"] and labels["20 Hz"] and labels["4.2 px"] and labels["已校准"])
print("network HUD collapsed and expanded passed")
