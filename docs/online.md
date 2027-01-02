# 贪吃蛇大冒险 联机指南

[SkyExt](https://github.com/hanxi/skyext/commit/46caed4896ec513e73ad13bd87f398b24f16c3a9) 以 `single_node = true` 启动。一个 Skynet 进程负责游客、资产、网关和房间，MongoDB 保存长期数据。这个配置只运行一个游戏实例，不需要 etcd 和 Redis。房间和恢复令牌只在进程内存在。

## 本地启动

以下步骤在本机启动联机服务和网页客户端。如果只想预览素材，可以直接[运行桌面单机版](../README.md#从源码运行)或[构建单机网页](distribution.md#构建和部署-web)。

先从仓库根目录初始化服务端依赖并启动容器。

```sh
git submodule update --init 3rd/skyext
git -C 3rd/skyext submodule update --init --recursive skynet 3rd
docker compose -f compose.yaml -f compose.local.yaml up -d --build
```

[本地配置](../compose.local.yaml) 在 `127.0.0.1:8080` 提供网关，默认浏览器来源为 `http://127.0.0.1:8000`。可用 `PORT` 及 `WEB_ORIGIN` 改端口和来源。浏览器的协议、域名和端口需与来源一致。仅在容器私有网络内连接 MongoDB。停服后保留命名卷 `mongo-data`。

接着准备 [Web 构建工具](distribution.md#构建和部署-web)，另装 Lua 5.4 和 LPeg 用于编译联机协议。启用 Emscripten 4.0.17 后，用 Bash 执行以下命令。[tools/deps.sh](../tools/deps.sh) 会自动初始化 soluna-vg 和 libtess2。

```bash
git submodule update --init --recursive 3rd/soluna-net 3rd/soluna-sproto
export RUNNER_TEMP="$PWD/dist/web-online"
export GITHUB_SHA="$(git rev-parse HEAD)"
export GITHUB_RUN_ID="$(date +%s)"
export SNAKE_WS=ws://127.0.0.1:8080/ws/v2
bash .github/web.sh
python3 -m http.server 8000 --bind 127.0.0.1 --directory "$RUNNER_TEMP/game"
```

用浏览器打开[本地游戏](http://127.0.0.1:8000/)。需要直接检查 Canvas 时可加 `?lite=1`。修改 `PORT` 或 `WEB_ORIGIN` 后，要相应调整 `SNAKE_WS` 或本地 HTTP 服务地址。

测试结束后，按 Ctrl+C 停止网页服务，再运行下列命令停止游戏服务和 MongoDB。

```sh
docker compose -f compose.yaml -f compose.local.yaml down
```

## 复用现有 Cloudflare Tunnel

1. 保留原有 cloudflared 容器及其凭据。默认网络为 `cloudflared_default`，可通过 `TUNNEL_NETWORK` 覆盖。
2. 运行 `docker compose up -d --build --wait`。[默认配置](../compose.yaml) 将 game 接入隧道网络，别名为 `pebble-snake`，不发布宿主机端口。MongoDB 只加入内部网络。启动时分别检查 MongoDB 的 ping 和游戏网关的 HTTP 响应。普通 GET 请求访问 `/ws/v2` 时应收到 426，带 WebSocket 升级头的合法连接会收到 101。
3. 在已有 Tunnel 配置公开路由，目标为 `http://pebble-snake:8080`，保留请求路径。公网使用 HTTPS 和 WSS。用 `WEB_ORIGIN` 指定网页来源，默认 `https://hanxi.cc`。
4. 在仓库变量 `SNAKE_WS` 中设置实际端点，例如 `wss://snake.hanxi.cc/ws/v2`，重新构建 Pages 或 Nightly。先发布支持新协议的网关，再发布新客户端。留空只构建单机。
5. `docker compose logs game` 查看运行情况。`docker compose down` 停止游戏服务和 MongoDB。迁移或升级前应备份数据卷，日常停服不加 `--volumes`。

配置上述公网地址或 `wss://game.home.hanxi.cc:3443/ws/v2` 时，大厅登录和重连会并行探测直连和隧道。每条线路测三次，不携带游客凭据。首条线路完成后最多再等 200 ms，按已完成线路的往返时间中位数选择，只在胜出的连接上登录。对局断线后交替尝试两条线路恢复房间，正常游戏时不切线。自建地址只连接配置的服务器。

## 游客与资产

[大厅](../client/account.lua) 第一次连接时自动注册，服务器生成角色 ID 和随机 32 字节的登录凭据。后续登录、匹配都需携带凭据。MongoDB 只保存凭据摘要与角色 ID 的映射。原生客户端在 `soluna.gamedir("PebbleSnake")` 下保存 `guest`，网页使用当前站点 localStorage 的 `pebble.guest`。游戏不在本机存档昵称、余额、皮肤和战绩。不要把登录凭据放在 URL、日志或截图里。

游客没有密码找回功能。同一浏览器、同一来源可自动登录。换浏览器、切换来源、清除本机数据可能产生新账号。凭据失效时需要明确确认才能覆盖原凭据。点击资料卡修改昵称，允许重名，支持 1～12 个汉字、ASCII 字母或数字。

[服务端账号](../server/accounts.lua) 通过 SkyExt 的 player 实体处理交易。[角色配置](../shared/catalog.lua) 决定价格和技能，[玩家处理器](../server/player.lua) 决定是否扣费、发货或奖励。首登送 100 蛇币，之后每天首次登录送 30 蛇币，按 UTC+8 零点换日。模拟购买默认开启，1 元兑换 100 蛇币，不与支付渠道交互。设置 `MOCK_RECHARGE=0` 后重建容器即可关闭，服务器同时拒绝购买请求。

- `pebble.player` 保存角色、资产、装备、战绩、操作回执和待写流水。`pebble.guests` 保存游客映射，`pebble.counters` 分配 ID。SkyExt 使用 `entity` 数据库管理操作日志。
- 余额和操作回执在同一个玩家文档中保存。模拟购买按请求 ID、解锁按角色、复活按对局和生命、结算按对局去重。大厅断线时对未确认订单沿用原请求 ID。用相同 ID 提交不同商品会被拒绝。
- `coin_transactions`、`recharge_orders` 和 `match_records` 使用唯一操作键补写。写入中断时，下次加载玩家或执行交易会重试待写记录。
- [player.sproto](../server/schema/player.sproto) 与 [schema.lock.lua](../server/schema/schema.lock.lua) 定义持久化结构。修改结构后先检查兼容性，确认变更再更新基线。构建时 [schema.sh](../server/schema.sh) 将 ORM 生成到 `server/build/lualib`。

## 房间与结算

[网关](../server/gateway.lua) 为经典、技能乱斗分别匹配人数最多且有空位的房间。图鉴试用开独立房间，可用未拥有角色，不消耗蛇币，不记战绩或奖励。其他模式只接受服务器上的装备。默认同时保留 8 个房间，每房最多 16 位真人，AI 补足 11 条蛇，对应 `MAX_ROOMS`、`MAX_PLAYERS` 和 `MIN_SNAKES`。空房间约 30 秒销毁，达到房间上限时可提前回收。

食物分值为 5、10、20、40。每 10 分增长一节，增长需要沿路线逐步展开。实时榜只统计真人，按当前分数降序，平分优先先达成者，再按 ID 排序。可点击展开全榜。大厅的最高长度榜按模式分别保存已结算的个人纪录。

- 乱斗死亡后可花 10 蛇币复活，每局最多 3 次。复活时保留约一半长度和分数，至少 4 节，获得 3 秒保护。保护期间不能施放技能。技能剩余次数和开局倒计时沿用本局进度。
- 经典场不使用技能，也不能复活。两种正式模式阵亡后都可结束结算。完赛奖励 5 蛇币，每次击杀另加 2，前三名分别加 30、20、10。名次在本次死亡时确定。主动退出仍存活的蛇不结算。
- 黑洞瞬移会校验目标是否在视野内，以及整条蛇平移后是否会重叠其他实体蛇。火球、炸弹、雪球沿前进方向发出。冻结持续 10 秒，解冻后免疫雪球 3 秒。隐身时服务器不向其他玩家同步蛇身，玩家仍需自己避开其他蛇。

## 环绕地图与 AOI

[房间](../server/room.lua) 以 60 Hz 模拟 [8000 × 8000 世界](../shared/world.lua)，正式对局和试用房间每 3 步发一次快照（20 Hz），旧版匿名房间保持每 6 步一次（10 Hz）。默认每步前进 4 像素，人类玩家每步最大转角为 0.15 弧度。加速时每步沿同一方向记录两个采样点。移动、觅食、碰撞、瞬移及投射物统一按环绕坐标计算。

[兴趣区域](../shared/interest.lua) 使用 200 像素的环绕网格，每次广播建一次索引。每位玩家只接收其视口、外侧 240 像素缓冲及覆盖网格内的对象。视口短边固定 800，长边最多按 3200 计算。蛇身每 8 个轨迹点入格，蛇头在远处的长蛇依然可见。活跃的蛇、食物、投射物和爆炸动画按视野同步，排行榜单独传分数。离开视野会从本机缓存移除，再次进入时收到完整轨迹。

[球形小地图](../client/globe.lua) 以玩家为中心，先取最短环绕位移，再把半径 640 像素内的目标投影到半球。目标越近，方向与距离越容易分辨。红色标记表示其他蛇，金色标记表示 20 分和 40 分果实。放大后可查看自己的联机坐标。主画面保持平面，摇杆方向不会随小地图旋转。

## 传输和状态恢复

[soluna-net](https://github.com/hanxi/soluna-net) 负责 WebSocket，[soluna-sproto](https://github.com/hanxi/soluna-sproto) 编解码 [snake.sproto](../shared/snake.sproto)。每条二进制消息只带一个顶层字段。客户端使用 [预编译协议](../tools/schema.lua)，服务器用 [Skynet 内置模块](../server/codec.lua) 读取相同定义。入口为 `/ws/v2`。[prepare.sh](../server/prepare.sh) 生成带路径、来源、帧大小及分片数量检查的 WebSocket 模块，原始子模块保持不变。

| 消息 | 用途 |
| --- | --- |
| account | 独立大厅连接，处理 login、profile、rename、buy、equip、recharge、leaders |
| join / welcome | 对局连接使用版本 2、凭据、模式、视口和可选恢复令牌。服务器返回玩家 ID、房间、实际角色、地图尺寸、坐标精度和新令牌 |
| input / viewport | 递增序号、方向角和加速状态。角度一圈分为 65536 单位，从右方顺时针计算。窗口变化时合并上报视口 |
| cast / respawn / finish | 带当前生命 ID，分别请求技能、复活和结算。服务器决定命中、消耗、战绩和奖励 |
| state | 世界 tick、增量基线 base、输入确认 ack、已接受的目标方向 target、周边对象、实时榜、技能与死亡状态 |
| result / profile / notice | 结算、资产刷新和可恢复提示 |
| ping / pong / leave | 心跳和主动退出。断线的生命继续模拟，保留席位 10 秒，超时后结算已死亡玩家并释放席位 |
| resync / error | 请求重新同步和终止连接的错误 |

网关限制入站消息为 1 KiB，每连接每秒 32 条应用消息，重新同步每秒至多一次。完整状态不带 base。增量的 base 必须等于上次应用的 tick，否则停止应用增量并请求全量。每个观察者独立保存基线。points 从旧到新排列，每个点为两个大端 uint16，坐标除以 welcome.units 得到像素。新地图精度为 1/8 像素。新生命、进入视野和瞬移带 fresh，直接替换整条蛇。增量使用真实移动的采样点数量，冻结时为零。每条蛇最多 4096 个轨迹点。

[客户端](../client/online.lua) 合并输入，最高 20 Hz 上报，快照连续到达时允许最多 32 条输入等待确认（按满速约 1.6 秒）。快照中断 600 毫秒后，未确认输入达到 10 条就只保留最新的待发操作。[移动预测](../client/prediction.lua) 每秒记录 60 步输入，环形缓冲最多保留 36 步。收到快照后，客户端从权威位置、蛇身、朝向、目标方向和加速状态恢复逻辑蛇，逐步重演到估计的当前时刻。已经确认的输入沿用服务器接受的控制状态。显示用的蛇身独立移动，沿最短环绕位移渐进校正。瞬移、复活、进出飞行或冻结状态时重新建立轨迹。超过 600 毫秒没有快照就停止预测。

正式对局每 2 秒发送一次 ping。网关在 pong 中返回接收和回复时刻，房间在快照中返回采样时刻。两者使用同一 Skynet 单调时钟，单位为 10 毫秒。[客户端](../client/sync.lua) 扣除网关处理时间，优先用低延迟样本估算时钟差。校准后按快照采样时间估算重演步数。上下行不对称、帧调度和服务器计时精度都会影响估算。旧服务端没有时间戳或超过 10 秒未成功校准时，客户端回退到基准往返时间的一半和近期到包间隔估算。[场景](../client/scene.lua) 保留少量历史轨迹平滑其他蛇的移动。超过 5 秒未收到有效快照时尝试重连，恢复令牌只保存在内存。重连后重置输入序号，重新同步视口和余额。若结算回包丢失，席位有效期内会重发结算结果。席位过期后，已知阵亡的游客返回大厅刷新资料，仍在游玩的客户端重新匹配。服务器重启会清空进行中的对局。

请求全量后，客户端每隔 1.1 秒重试，直到收到完整快照或断线。恢复时直接对齐蛇头和镜头。正常回放时，主画面和小地图按每段轨迹实际收到的点数显示对手。回放缓冲不足时最多额外保留 7 步，网络恢复后逐渐释放。果实移除和得分均以服务器快照为准。

大厅与对局使用不同连接。同一账号的 Profile 带有 revision，客户端忽略较旧的资料，避免迟到的回包覆盖余额和战绩。复活扣费回包只更新资料，新生命快照到达后恢复操作。飞行角色的 Cast 带有点击时的 orbit 状态，服务端忽略与当前飞行阶段不符的重复操作。两个新增字段都可省略，旧版本仍能连接。

为兼容旧客户端，未带模式和凭据的 v2 Join 仍可用昵称进入独立的 4000 × 4000 匿名房间，精度为 1/16 像素，不参与角色或蛇币系统。

## 对局性能面板

在普通联机对局中，点击左上角分数下方的 FPS 和延迟，或按 N 展开和收起面板。数据只在客户端统计。FPS 和快照频率按约一秒的窗口计算，三个最大值也在同一窗口内重新统计。

- **最长帧耗时** 是两次游戏帧之间的最大时间。60 FPS 时帧间隔约为 16.7 毫秒。
- **往返抖动** 是心跳往返耗时偏离平滑均值的移动平均值。它和收包间隔都包含客户端轮询等待。
- **快照频率和最长收包间隔** 反映实际处理的有效快照。正常目标为 20 Hz，平均间隔 50 毫秒。帧间隔稳定但收包间隔增大时，可以先排查网络和服务器。
- **最大位置偏差** 是逻辑蛇头和显示蛇头在平滑校正前的最大距离，单位为游戏像素。瞬移和重生会重置轨迹，不计入这个值。
- **时钟校准** 显示当前快照是否可用服务器时间戳校准。刚加入和恢复前台时可能短暂显示“估算中”。

## 本地验证

Linux 需安装 Git、C 编译器、make、autoconf、libtool、OpenSSL 开发包、curl、Docker 和 Node.js。准备好[本地启动](#本地启动)中的服务端和网络子模块后，在仓库根目录运行以下命令。只检查矢量素材可单独运行[网格测试](art.md#检查网格与画面)。

```sh
mkdir -p tmp
RUNNER_TEMP=$(mktemp -d "$PWD/tmp/test-XXXXXX") bash tools/test-online.sh
node tests/frames.mjs
node tests/browser.mjs
```

[测试脚本](../tools/test-online.sh) 在构建目录编译 SkyExt 和网络模块，检查 ORM 基线，默认在回环地址用一次性 MongoDB 运行测试。设置 `MONGO_HOST` 和 `MONGO_PORT` 可以指定独立测试库，脚本会写入模拟账号与订单，请勿指向正式库。网关测试端口默认 18286，可用 `PORT` 覆盖。

[技能测试](../tests/combat.lua) 检查角色、冷却、穿边、复活和状态时长。[视野测试](../tests/interest.lua) 检查地图四角、长蛇、重新进入视野和小地图投影。[账号测试](../tests/accounts.lua) 覆盖登录、改名、购买、重复请求和试用隔离。[双人测试](../tests/match.lua) 驱动两条蛇实际对撞，重复发送复活与结算请求，再核对余额和最高长度榜。原来的单机、转向、快照、抖动、排名与满房测试一并运行。

[并发测试](../tests/concurrent.lua) 让 17 名游客同时注册、模拟充值并购买角色，核对每人的余额和归属，再检查 16 人满房后的分房与视野同步。

## 浏览器兼容模式

点击首页左下角的画质按钮（小窗口显示滑杆图标），可查看当前渲染方式和画布像素尺寸。若显示 Canvas 兼容版，下方会列出本次选择原因。Chrome 和微信都按[实际能力](../web/display.js)判断。Soluna 多线程版需要安全上下文、可用的硬件 WebGPU 适配器、能读取像素的 OffscreenCanvas 2D、跨源隔离和共享内存（`SharedArrayBuffer`）。微信内页面未隔离时直接进入兼容版。其他浏览器会尝试通过 Service Worker 建立隔离，最多重载一次。

浏览器估算的 2G、3G 网速不会触发切换。多线程版加载超过 2.5 秒时，可以手动选择更小的安装包。浏览器开启节省流量或链接指定 [`?lite=1`](https://hanxi.cc/soluna-snake/?lite=1) 时直接下载兼容版。点击「尝试 WebGPU」或打开 [`?lite=0`](https://hanxi.cc/soluna-snake/?lite=0) 可以跳过这两项偏好，重新检测图形能力。兼容版需要 WebAssembly 和 Canvas 2D，联机还需要 WebSocket。

两版都可以直接切换画质，浏览器允许时会在本机保存选择。链接参数可临时指定画质。画布尺寸会随窗口、屏幕像素密度和像素总量上限调整。

| 画质 | 链接参数 | 渲染策略 |
| --- | --- | --- |
| 省电 | `?quality=low` | 最多按 1 倍 CSS 像素绘制，对局上限 60 帧/秒。 |
| 自动（默认） | `?quality=auto` | 最高 2 倍。普通 1 倍密度桌面优先用 1.25 倍超采样。兼容版持续掉帧时尝试降低分辨率。 |
| 高清 | `?quality=high` | 目标 1.5～3 倍，触屏最多约 369 万像素，桌面最多约 829 万像素。对局中保持清晰度，可能更耗电。 |

兼容版自动降档时，宽高各自至少保留初始值的 80%，视野和触控坐标保持不变。若缩放未改善帧率会撤销降档。帧率持续稳定后会尝试逐步恢复清晰度。排行榜用单独的高清画布，随快照和布局变化更新。

两版共用[帧率调度](../web/frames.js)。以触控为主的设备对局上限为 60 帧/秒，桌面上限为 120 帧/秒，实际帧率取决于屏幕刷新率和设备性能。菜单上限为 20 帧/秒，联机等待、阵亡或重连时上限为 30 帧/秒。单机暂停画面稳定后停止连续绘制，输入或窗口变化会唤醒。网页进入后台后停止绘制并暂停音频，联机房间仍会继续模拟。

两版共用[矢量素材](art.md)、昵称存储、游戏规则、房间和协议，都使用系统字体。两套渲染器的文件与缓存更新方式见[构建和部署 Web](distribution.md#构建和部署-web)。运行 `node tests/browser.mjs` 验证渲染方式选择和跨源隔离重试，运行 `node tests/frames.mjs` 验证画质切换、分辨率恢复和帧率调度。

## 系统字体

昵称、资料、图鉴和排行榜等动态文字使用设备字体，客户端不附带字体文件。标题、静态按钮和数字已经转成 [VG 路径](art.md)，无需额外加载字体。不同设备的字形、字宽和生僻字覆盖范围会有差异。

| 平台 | 选取和绘制方式 |
| --- | --- |
| WebGPU | Soluna 用 `font.name("system-ui")` 选择浏览器字体。工作线程用 OffscreenCanvas 生成字形，复用引擎的距离场缓存和文字着色器。浏览器不支持读回像素时自动选择 Canvas。 |
| Web Canvas、微信 | 直接使用 2D 画布的系统字体绘制。 |
| Android 10 及以上 | 用系统字体匹配器按中文字符和 `zh-CN` 选择字体，按索引加载匹配的 TTC 字体。 |
| Windows、macOS | 分别优先选择微软雅黑和苹方，缺失时尝试其他内置中文字体。 |
| Linux | 通过 Fontconfig 匹配中文字体。可用 `fc-match 'sans-serif:lang=zh-cn:charset=4e2d'` 检查实际选择，精简系统可能需要安装 `fonts-noto-cjk`。 |

[client/systemfont.lua](../client/systemfont.lua) 负责平台选择。[Soluna 的系统字体提交](https://github.com/hanxi/soluna/commit/1a257e7e050d5839d7a2a010d6ba00c30910300e)包含浏览器字形和 Android 字体匹配接口。桌面版继续使用上游 Nightly 已有的系统字体接口。运行 `lua tests/systemfont.lua` 可检查各平台的选择和回退逻辑。

## 客户端构建

[tools/deps.sh](../tools/deps.sh) 和 [Nightly](../.github/workflows/nightly.yml) 固定同一份 `hanxi/soluna` 源码，用于编译扩展、WebGPU 和 Android 引擎，以及 Web 兼容版和微信小游戏共用的 Canvas 宿主。切换版本时请使用新的构建目录，已有引擎目录的提交号必须匹配。

根目录 [make.lua](../make.lua) 设置 `lm.soluna_root`，从 [soluna-vg](https://github.com/hanxi/soluna-vg) 导入包含 libtess2 的 `soluna_vg_src`。原生和 WebGPU 额外链接 `soluna_vg_gradient_src`，着色器由 VG 的 LuaMake 规则生成。Web Canvas 和微信改用 `soluna_vg_canvas_src`。各平台用同一套 VG 源码，无需单独编译或分发 `vg.so`。[tools/extension.sh](../tools/extension.sh) 根据 `TARGET` 选择 LuaMake 目标、编译器和输出目录。

| `TARGET` | LuaMake 目标 | 构建产物和用途 |
| --- | --- | --- |
| `linux`、`macos`、`windows` | `snake` | `snake.so` 或 `snake.dll`，与 `main.zip` 放在同一目录 |
| `android` | `snake` | [Android 脚本](../.github/android.sh)将各架构的 `snake.so` 改名为 `libsnake.so`，放入 APK 的 `lib/<ABI>/` |
| `web` | `snake` | WebGPU 的 `snake.wasm`，与 Soluna 主模块配套发布 |
| `canvas` | `snake_vg` | 静态库 `libsnake_vg.a`，由 [Canvas](../tools/lite.sh) 和[微信](../tools/wechat.sh)构建脚本链接到单线程 WASM |
| `test` | `vectors` | Linux 下的[无窗口网格测试](art.md#检查网格与画面) |

桌面、Android 和 WebGPU 共用 [client/extension.c](../client/extension.c) 的 `extlua_init`，注册 `ext.vg` 和 `ext.vg.gradient`。[main.game](../main.game) 在启动时加载 `snake`。设置 `SNAKE_WS` 后，扩展还会包含 [soluna-net](https://github.com/hanxi/soluna-net) 和 [soluna-sproto](https://github.com/hanxi/soluna-sproto)。编译扩展和[打包资源](../tools/assets.sh)时应使用相同的 `SNAKE_WS` 设置，单机和联机使用独立输出目录。

### Linux 联机包

将 `soluna` 放进 `PATH`，准备 Git、GCC、Ninja、Python 3、Lua 5.4、LPeg 和 zip。在仓库根目录执行。下面的示例连接[本地网关](#本地启动)，发布时将 `SNAKE_WS` 换成目标服务器的 WSS 地址。

~~~bash
git submodule update --init --recursive 3rd/soluna-net 3rd/soluna-sproto
mkdir -p tmp
export RUNNER_TEMP=$(mktemp -d "$PWD/tmp/build-XXXXXX")
export SNAKE_WS=ws://127.0.0.1:8080/ws/v2
source tools/deps.sh
OUT="$RUNNER_TEMP/desktop" TARGET=linux bash tools/extension.sh
bash tools/assets.sh "$RUNNER_TEMP/assets"
(cd "$RUNNER_TEMP/assets" && zip -qr "$RUNNER_TEMP/desktop/main.zip" .)
(cd "$RUNNER_TEMP/desktop" && soluna main.zip)
~~~

默认使用 Soluna 自带的 Linux x64 LuaMake。若预编译工具提示 GLIBC 或 CXXABI 版本不匹配，可在本机从源码构建 [LuaMake](https://github.com/actboy168/luamake) 1.11，在执行构建脚本前将 `LUAMAKE` 设为其可执行文件的绝对路径。

### 其他平台

- [Web 构建](../.github/web.sh)使用 [Soluna 的 LuaMake 参数](https://github.com/hanxi/soluna/blob/c1b2ef1c7651d6a16cf41ff26f07e2a2b079292b/src/platform/wasm/README.md#loading-a-side-module) `-wasm_side_module` 将 `snake.wasm` 作为主模块的链接依赖。Soluna 保留 VG 和 libtess2 所需的函数与异常标签，运行时再由 extlua 加载扩展。若出现 `__c_longjmp` 缺失，请[重新构建并部署整个 Web 目录](distribution.md#构建和部署-web)。
- [微信小游戏](distribution.md#打包微信小游戏)与 Web Canvas 共用静态库和绘图代码。使用自己的引擎分支时，记得[初始化 VG 子模块](distribution.md#使用本地引擎)。
- [Nightly](../.github/workflows/nightly.yml) 在 Linux 上用 MinGW-w64 构建 Windows x64、Zig 交叉编译 macOS ARM64、Android NDK 28 构建 arm64-v8a 和 x86_64。[打包脚本](../.github/package.sh)会核对 APK 中的 VG 模块、路径表和两个架构的扩展，还会逐个检查下载包是否夹带字体。

修改美术后，按[矢量素材维护指南](art.md)更新路径并检查画面。`lua tests/menu.lua` 检查横屏、竖屏和方形窗口的按键区域，`lua tests/ui.lua` 检查圆角面板的对称性、覆盖范围和绘制次数。
