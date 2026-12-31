# Pebble Snake 在线模式设计 v1

线上地址为 `wss://snake.hanxi.cc/ws/v1`。协议见 [snake.sproto](../shared/snake.sproto)。首版只开放快速加入。单机可离线运行，在线服不可用时返回首页并显示连接失败提示。沿用当前静态 Web 托管，游戏服务器单独部署。

## 玩家流程

首页点击「单机游戏」可直接开始单机。点击「在线游戏」后连接 WSS，发送 Join。服务器自动分房，返回 Welcome 和首个完整 State 后才进入游戏。没有房间列表、指定房间入口、好友码、账号和持久排行榜。room 仅供诊断。在线菜单不暂停世界，主动离开释放席位。

匹配器在同一版本、未满且接受新人的房间中优先选择真人最多的房间，同人数随机，全部满员才新建。先预占席位再异步入房，失败或超时回收。容量按在线、保留和预占真人合计，初值 16。单人立即开局，AI 目标数为 max(0, 9 − 真人数)，真人加入时优先停止补位，超额 AI 死亡后停止补位。真人和 AI 合计最多 16 条，满场有新人时先回收一条 AI。最后一个真人离开后停止模拟，30 秒仍无人则销毁。

死亡保留连接，显示本次分数，玩家点击重生回原房间。意外断线保留 10 秒，蛇按最后方向继续移动，仍可死亡。重连走原连接入口，用内存中的随机 32 字节 resume 令牌恢复席位，成功后换令牌、废弃旧连接并重发全量。过期返回 RESUME_EXPIRED，客户端清空旧状态后重新匹配。服务重启会丢失房间。令牌在公网只走加密连接，不进 URL 或日志。

## 代码边界

| 位置 | 交付内容 |
| --- | --- |
| 3rd/soluna-net | 从 pvz-online 提取非阻塞 WebSocket、TLS、Web 桥和测试，保留文本与二进制接口。HTTP 可单独导出，游戏不依赖 HTTP、JSON 或帧同步 |
| 3rd/soluna-sproto | 引用上游 sproto，提供 Soluna 注册入口、构建和平台测试。若 Soluna 已提供可用的 sproto.core，直接复用 |
| snake/shared | 纯 Lua 世界、移动规则、协议编解码，客户端与服务端使用相同版本 |
| snake/client | 单机适配、在线会话、输入、预测、插值和渲染 |
| snake/server | Skynet 服务、Dockerfile 和 Cloudflare Tunnel 部署说明。Compose 文件放仓库根，构建上下文包含 shared |
| snake/3rd | 两个库按独立源码目录引入，构建脚本固定上游提交，按目标选择依赖，不把服务端打进客户端 |

### soluna-net 的公开接口

~~~lua
local ws = require("soluna.net").websocket {
    url = endpoint,
    on_open = function(c) c:send_binary(join_bytes) end,
    on_message = function(c, bytes, kind) dispatch(bytes, kind) end,
    on_close = function(c, code, reason) disconnected(code, reason) end,
}
ws:update(dt)                  -- 每帧无阻塞推进
ws:send_text("hello")          -- 文本接口示例，游戏不调用
ws:send_binary(bytes)          -- 成功返回 true，失败返回 nil, reason
ws:close()                     -- 幂等
~~~

kind 取 text 或 binary。Lua string 一律按长度传递，允许空包、零字节和非 UTF-8。原生按首帧 opcode 重组 continuation，允许中间的控制帧。Web 的 netjs 已使用 ArrayBuffer 和字节数组发送，接收回调需要把消息类型一起放进跨线程队列，发送文本时显式转字符串。两端统一队列上限和错误通知，队列满禁止静默丢包。库不自动重发旧输入，重连由游戏会话决定。

### sproto 接入判断

上游 [sproto](https://github.com/cloudwu/sproto) 的 sproto.lua 依赖 sproto.core。构建时用 sprotoparser 和 LPeg 将唯一的 schema 编译成二进制，客户端用 sproto.new 加载编译产物，无需 LPeg。客户端的 C 模块、Lua 接口和协议编译器全部来自 soluna-sproto 内的 cloudwu/sproto 子模块。服务端使用 Skynet 内置模块解析同一份 schema。tools/test-online.sh 覆盖两个实现之间的双向通信。

客户端的 client/extension.c 统一注册网络与 sproto.core，make.lua 引用两个库并链接平台模块。Web 使用 Emscripten 4.0.17 编译 WASM side module，3rd/soluna-sproto/web.c 补齐宿主未导出的字符串比较函数。网络库可脱离 sproto 使用。

## 共享世界

先把 game.lua 的模块级状态变成 World 实例。单机继续使用现有无限地图、视口补给和暂停规则。在线首版试用 4000 × 4000 环绕地图，保留连续移动；两轴跨边界均按最短距离计算碰撞、AI、出生安全距离和插值，渲染时按相邻轨迹点展开。若试玩中相遇太少，优先调整地图大小和补给密度。

所有蛇按稳定 id 寻址，真人与 AI 分离控制器。移除在线逻辑对 g.player、数组首位和窗口尺寸的依赖。每房间独立随机状态。每步先应用输入，再统一移动、判死、分配食物、掉落和补位。同一食物优先给距离最近的存活蛇，等距按 id。死亡只结束该玩家当前生命。客户端仅预测自身移动，吃食、死亡与分数由服务器确认。

## 传输和状态恢复

生产使用 wss://游戏域名/ws/v1，本地可用 ws://localhost:8080/ws/v1。一次完整 WS 二进制消息承载一次 sp:pencode("Client", t) 或 sp:pencode("Server", t)，接收侧用对应 pdecode。无需额外长度头。每个信封恰有一个有效字段，按连接阶段校验。协议主版本由路径和 Join.version 双重确认。新增可选字段使用新 tag，永不复用旧 tag。

| 方向 | 字段 | 语义 |
| --- | --- | --- |
| 上行 | join | 首包，version 为 1，可带 resume |
| 上行 | input | seq 从 1 递增，angle 为弧度转一圈 65536 单位的无符号整数，0 朝右，正向沿屏幕顺时针 |
| 上行 | respawn | 携带死亡时的 life，重复请求忽略 |
| 上行 | leave | true 表示主动退出，立即释放席位 |
| 上行 | resync | 携带最后成功应用的 tick，要求全量 |
| 双向 | ping / pong | 空闲 15 秒发送整数 nonce，原值返回，45 秒无响应断开 |
| 下行 | welcome | 玩家 id、房间 id、新令牌、地图尺寸。每次连接清空预测队列并重置 seq |
| 下行 | state | tick、当前连接最后已应用输入 ack、本人 life/dead/score 和世界变化 |
| 下行 | error | 稳定错误码，例如 BAD_PACKET、VERSION、BUSY、RESUME_EXPIRED |

服务端 60 Hz 固定步长，使用单调时间累积推进，不能把 Skynet 的百分之一秒计时直接取整成固定 2 个时间单位。每次最多追赶 4 步，超出部分丢弃。每 6 步发送一次 State。客户端方向变化时最多 20 Hz 上报，期间合并为最新值。服务端每步使用最新有效方向。本人收到权威位置后丢弃已确认输入，按剩余输入预测方向，最多向前模拟六步。其他蛇初始缓冲 100 ms，按服务器 tick 插值。

### 全量与增量

- base 缺省表示全量，清空蛇和食物缓存再应用。增量 base 必须等于上次应用的 tick，否则停用增量并只发一次 resync，直到全量到达。Join、重连和重同步都走同一全量路径。
- Snake.id 在一条生命内固定，新生命分配新蛇 id。真人以 Welcome.player 为稳定玩家 id，State.life 为本人当前或刚死亡的蛇 id。死亡后 removed 移除旧蛇，重生由 fresh 创建新蛇。
- points 按时间从旧到新排列，每点为两个大端 uint16，单位 1/16 像素，坐标先量化再模地图尺寸。每轴最大地图尺寸 4096 像素。fresh 为真时替换整条轨迹，否则追加新增点。length2 是现有 s.length 的两倍，保留半采样增长。按 floor(length2 / 2) 保留最新点，渲染适配层转换成蛇头在前的顺序。
- food 仅发送新增食物，坐标单位同 points。eaten 包含吃掉和过期的 id。全量包含所有食物。按两次广播的世界差异生成，期间出生又消失的对象无需发送。
- 初版全房广播。试用上限为每蛇 4096 点、全房 2048 颗食物，超长后仅加分，食物满时停止新增。客户端限制单条下行 1 MiB，发布前验证最坏全量包。写队列告警达到 1 MiB 时断开慢连接。

## Skynet、Docker Compose 与 Cloudflare Tunnel

单节点运行 gateway 和每房一份 room，匹配器在 gateway 内串行处理入房。gateway 用 [Skynet websocket](https://github.com/cloudwu/skynet/blob/master/lualib/http/websocket.lua) 接收 message(id, data, op)，仅接受 binary，发送调用 websocket.write(id, bytes, "binary")。连接与玩家绑定由服务端维护。限制握手时长、入站完整消息 1 KiB、每连接每秒 32 条应用消息和全量请求每秒一次。分片累计长度也要在重组时限制。解码失败关闭该连接。gateway 管理席位和恢复令牌。room 独占世界，模拟过程中不等待网络 I/O。

### 复用现有 Cloudflare Tunnel

1. 确认现有 cloudflared 容器的网络。默认使用 cloudflared_default，可用 TUNNEL_NETWORK 覆盖。在仓库根执行 `docker compose up -d --build`。Compose 仅启动 game 服务，使用网络别名 pebble-snake，不发布宿主机端口。隧道凭据继续由原连接器管理。
2. 在现有 Tunnel 的公开应用路由中新增游戏子域名，例如 snake.hanxi.cc。服务类型选择 HTTP，目标为 `http://pebble-snake:8080`。保留请求路径。公网 TLS 在 Cloudflare 边缘终止，最后一段走同机 Docker 网络。网关仅接受 /ws/v1，浏览器来源默认 https://hanxi.cc，可用 WEB_ORIGIN 覆盖。
3. 在 GitHub Actions 仓库变量 SNAKE_WS 填写实际地址，例如 `wss://snake.hanxi.cc/ws/v1`，重新运行 Publish game 和 Nightly。未配置时只打包单机，现有静态托管地址不变。勿在客户端设置 Tunnel Token。
4. 验证公网返回 101 且收到 Welcome 和 State。用 `docker compose logs game` 查看房间进程。服务重启会失去所有房间。停服使用 `docker compose down`，外部网络和已有连接器独立保留。

### 本地验证

Linux 需要 git、C 编译器、make、autoconf、curl。指定一个全新的临时构建目录，在根目录运行 `RUNNER_TEMP="$BUILD_DIR" bash tools/test-online.sh`。脚本下载固定版本依赖并在回环地址启动测试服，退出时停止进程。PORT 默认 18286。

单机和共享世界可分别用 `lua test.lua`、`lua tests/world.lua` 验证。网络库测试用 `lua 3rd/soluna-net/test.lua`。测试客户端按 MAX_PLAYERS=16 连接，第 17 人应进入新房间。

构建 Web 另需 Emscripten 4.0.17、Lua 5.4、LPeg 和 zip。设置 RUNNER_TEMP、GITHUB_SHA、SNAKE_WS 后执行 `bash .github/web.sh`，产物位于 RUNNER_TEMP/game。本地 HTTP 页面可连接 ws://127.0.0.1:8080/ws/v1，需将服务端 WEB_ORIGIN 设为页面的完整来源。HTTPS 页面使用 WSS。


## 客户端构建

使用 `git clone --recursive https://github.com/hanxi/soluna-snake.git`。已有工作区执行 `git submodule update --init --recursive`，包括网络库下的 lsocket、mbedTLS 和协议库下的 cloudwu/sproto。

根目录 [make.lua](../make.lua) 设置 lm.soluna_root 后导入两个库。soluna_net_src 负责网络传输及平台链接选项，soluna_sproto_src 负责协议 C 模块。游戏的 client/extension.c 使用两个 register.h 注册模块，共享唯一的 extlua_init。单库独立构建见 [soluna-net](https://github.com/hanxi/soluna-net) 和 [soluna-sproto](https://github.com/hanxi/soluna-sproto)。

Linux 本机准备 Git、GCC、Ninja、Lua 5.4、LPeg、Python 3 和 zip。以下示例在全新的构建目录打包，工具链使用 Soluna 自带的 Linux x64 luamake，也可以通过 LUAMAKE 指定本机的 1.11 可执行文件。

~~~bash
export RUNNER_TEMP="$BUILD_DIR"  # BUILD_DIR 为独立构建目录的绝对路径
export SNAKE_WS=wss://snake.hanxi.cc/ws/v1
export GITHUB_SHA=$(git rev-parse HEAD)
source tools/deps.sh
OUT="$RUNNER_TEMP/desktop" TARGET=linux bash tools/extension.sh
bash tools/assets.sh "$RUNNER_TEMP/assets"
(cd "$RUNNER_TEMP/assets" && zip -qr "$RUNNER_TEMP/desktop/main.zip" .)
(cd "$RUNNER_TEMP/desktop" && soluna main.zip)
~~~

Web 构建先启用 Emscripten 4.0.17，执行 `bash .github/web.sh`。Nightly 在 Linux 上用 MinGW-w64 构建 Windows、Zig 交叉编译 macOS ARM64、Android NDK 28 构建 arm64-v8a 和 x86_64。tools/extension.sh 负责给 luamake 传递编译器、平台和输出目录。各目标使用独立构建目录。

首页按短边适配，背景蛇与游戏共享绘制逻辑。未配置 SNAKE_WS 的发行包只显示单机入口。菜单贴图已随项目提交，调整视觉时安装 cairocffi 和 Noto Sans CJK SC，再运行 `python3 tools/menu.py`。执行 `lua tests/menu.lua` 验证横屏、竖屏和方形窗口的按键区域。
