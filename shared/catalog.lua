-- Stable role IDs. Durations and cooldowns are in seconds.
local roles={
    {name="普通小蛇",kind="基础",skill="自由成长",tip="每吃 5 颗草莓，额外长一节。"},
    {name="货车小贪吃蛇",kind="防御",skill="横冲直撞",duration=180,
        tip="撞到其他蛇也能存活，仍会受到技能攻击。"},
    {name="黑洞小蛇",kind="机动",skill="空间穿梭",uses=10,cooldown=2,
        tip="选择视野内的空地，整条蛇瞬移过去。"},
    {name="火龙小蛇",kind="攻击",skill="烈焰火球",uses=5,cooldown=1,
        tip="向前发射火球，击杀第一个命中的敌人。"},
    {name="炸弹小蛇",kind="爆破",skill="超级炸弹",uses=5,cooldown=2,
        tip="向前投弹，落地 1 秒后击杀圈内所有敌人。"},
    {name="雪人小蛇",kind="控制",skill="冰雪冻结",uses=10,cooldown=2,
        tip="冻结敌人 10 秒，解冻后 3 秒内免疫雪球。"},
    {name="透明小蛇",kind="生存",skill="幻影隐身",duration=300,
        tip="隐身并免疫远程攻击，仍要避开其他蛇。"},
    {name="法术小蛇",kind="攻击",skill="豌豆分裂",uses=1,cooldown=0,
        tip="向前发射豌豆，最多分裂成 128 颗，每颗秒杀一条蛇。"},
    {name="吸管小蛇",kind="攻击",skill="地鼠变身",uses=5,cooldown=20,
        tip="吸走最多500颗葡萄，变身地鼠，撞击敌人且免疫攻击。"},
    -- Negative uses indicate unlimited casts.
    {name="无敌小蛇",kind="防御",skill="无敌",uses=-1,cooldown=0,price=1000000,
        tip="开启后免疫碰撞和技能。两条开了无敌的小蛇相撞，双方死亡。"},
    {name="飞行小蛇",kind="攻击",skill="飞行",uses=1,cooldown=0,price=100000,
        tip="起飞后再按轰炸，炸毁地球并降落。除自己和无敌状态外全场阵亡。"},
}
for i,r in ipairs(roles) do
    r.id=i
    r.price=r.price or 20000
end
local packs={}
for i,yuan in ipairs{1,5,10,15,25,50,60,100} do
    packs[i]={id=100+i,yuan=yuan,coins=yuan*100}
end
return {skillLevels=5,blastKind=0,roles=roles,packs=packs,reviveCost=10,maxRevives=3,freeze=10,thaw=3,shield=3,
    bombRadius=150,initial=100,daily=30,completion=5,perKill=2,prizes={30,20,10}}
