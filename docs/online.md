# Pebble Snake 联机指南

[网页版](https://hanxi.cc/soluna-snake/) 由 GitHub Pages 托管。游戏通过 `wss://snake.hanxi.cc/ws/v2` 连接 Skynet。首页和单机模式不会建立游戏连接。未打包服务器地址时仅显示单机入口。

## 加入与退出

点击「在线游戏」或按 O 快速加入。没有房间列表、好友码或账号。[网关](../server/gateway.lua) 优先选择人数最多且有空位的房间，同人数随机，全部满员时尝试新建。默认最多 8 个房间，每房 16 个真人席位，AI 会尝试将场上蛇数补到 9 条。对应的 [Compose 配置](../compose.yaml) 为 `MAX_ROOMS`、`MAX_PLAYERS`、`MIN_SNAKES`。

[房间](../server/room.lua) 独立模拟一个 [4000 × 4000 的环绕世界](../shared/world.lua)。服务器判定进食、得分和死亡。死亡后点击重试按钮在原房间重生。点击小房子或按 Esc 主动离开，释放席位。空房约 30 秒后销毁，服务重启时房间和分数都会丢失。

[客户端](../client/online.lua) 连接后超过 5 秒没有收到有效世界状态会尝试重连。首次重试等待 250 ms，之后逐次翻倍，最长 2 秒。网关发现意外断开后保留席位 10 秒，蛇继续移动。恢复成功后换发令牌并发送全量状态。收到 `RESUME_EXPIRED` 时清空旧令牌重新匹配。连续连接失败会返回首页。恢复令牌仅存内存，不能放进 URL 或日志。

## 昵称与排行榜

首页昵称默认随机生成。点击昵称后直接输入即可替换，退格键删除，Enter 或点击别处保存，Esc 取消。清空后确认会沿用原名。客户端和网关共享[昵称校验](../shared/nickname.lua)，接受 1～12 个基本汉字、ASCII 字母或数字。允许重名，玩家身份按服务器分配的 id 区分。恢复席位时使用原昵称。

[Soluna 输入与绘制](../client/social.lua) 使用 char、key 和 IME 定位接口，Android 暂用引擎现有基础输入。联机包内附 Noto Sans SC。原生端写入 `soluna.gamedir("PebbleSnake")` 下的 nickname 文件，Web 端保存到当前站点 localStorage。存储不可用时仅本次运行有效。昵称会显示给同房玩家。

[房间排名](../server/ranking.lua) 只统计真人，按本次生命得分降序，平分时先达到该分数者优先，同一步再按玩家 id 排序。阵亡者保留得分直到重生，断线保留期内标记离线且不计入在线人数。主动退出或席位过期时移除。窄屏默认显示前三，宽屏前五，自己未上榜时追加个人名次。点击榜单展开或收起。地图上只标注其他真人蛇。

## 网络与协议

- [soluna-net](https://github.com/hanxi/soluna-net) 的 Lua 入口为 `require "net"`。调用 `net.websocket(opts)` 后逐帧调用 `ws:update(dt)`，在 `on_open` 中发送二进制 Join。客户端通过 `on_message(c, bytes, kind)` 接收消息，退出时调用 `ws:close()`。
- [soluna-sproto](https://github.com/hanxi/soluna-sproto) 引用 [cloudwu/sproto](https://github.com/cloudwu/sproto)。[构建脚本](../tools/schema.lua) 使用 LPeg 编译 [snake.sproto](../shared/snake.sproto)，[客户端](../client/start.lua) 用 `sproto.new` 加载 `snake.spb`。服务端用 [Skynet 内置模块](../server/codec.lua) 读取同一份协议。
- [游戏扩展](../client/extension.c) 注册网络模块与 `sproto.core`。浏览器使用 WebSocket 和 WASM，原生平台使用 lsocket 和 Mbed TLS。

## 传输和状态恢复

本地直接运行网关时可用 `ws://localhost:8080/ws/v2`，默认 Compose 配置不映射宿主机端口。一次完整 WS 二进制消息承载一次 sp:pencode("Client", t) 或 sp:pencode("Server", t)，接收侧用对应 pdecode。无需额外长度头。每个信封恰有一个有效字段，按连接阶段校验。协议主版本由路径和 Join.version 双重确认。新增可选字段使用新 tag，永不复用旧 tag。

| 方向 | 字段 | 语义 |
| --- | --- | --- |
| 上行 | join | 首包，version 为 2，必填 name，可带 resume |
| 上行 | input | seq 从 1 递增，angle 为弧度转一圈 65536 单位的无符号整数，0 朝右，正向沿屏幕顺时针 |
| 上行 | respawn | 携带死亡时的 life，重复请求忽略 |
| 上行 | leave | true 表示主动退出，立即释放席位 |
| 上行 | resync | 携带最后成功应用的 tick，要求全量 |
| 双向 | ping / pong | 客户端每 15 秒发送时间戳，网关原值返回。网关超过 45 秒未收到客户端消息会断开 |
| 下行 | welcome | 玩家 id、房间 id、新令牌、地图尺寸、房间容量 capacity。每次连接清空预测队列并重置 seq |
| 下行 | state | tick、当前连接最后已应用输入 ack、本人 life/dead/score 和世界变化 |
| 下行 | error | 稳定错误码，例如 BAD_NAME、BAD_PACKET、VERSION、BUSY、RESUME_EXPIRED |

服务端以 60 Hz 固定步长模拟，使用单调时间累积推进。每次最多追赶 4 步，超出部分丢弃。每 6 步发送一次 State。进食判定按网格筛选附近蛇头，仍按环绕距离决定归属，等距时保留原有顺序。

客户端方向变化时最多以 20 Hz 上报，跳过相同方向。未确认输入达到 10 条后只保留最新待发方向，收到确认后再发。服务端每步使用最新有效方向。本地蛇以 60 Hz 持续响应转向，蛇身和镜头按同一进度插值。一帧内收到多个快照时，按顺序应用全部增量，只对最新位置做一次校正。客户端按发送时间重放未确认的方向（最多 36 步），按地图最短距离计算位置偏差，每步最多修正 1 像素。

[场景绘制](../client/scene.lua) 沿其他蛇的实际轨迹插值，最多额外保留 36 个历史点。连续收到多包时逐渐追赶，迟包时沿原方向最多延伸 50 ms（约 12 像素）。本地预测最多持续 600 ms，之后显示「等待同步」。重生或中断超过 1 秒后，收到有效状态时重新对齐服务器轨迹。

### 全量与增量

- v2 仅接受 `/ws/v2`。全量 State 带 players 和 ranks。成员、连接或生命状态变化时同步玩家列表，顺序或名单变化时同步排名。未发送相应字段的增量沿用缓存。
- Player.life 对应 Snake.id，存活玩家复用 Snake.score，死亡后使用 Player.final。ranks 按名次列出玩家 id。榜单与分数使用同一份快照。

- base 缺省表示全量，清空蛇和食物缓存再应用。增量 base 必须等于上次应用的 tick，否则停用增量并只发一次 resync，直到全量到达。Join、重连和重同步都走同一全量路径。
- Snake.id 在一条生命内固定，新生命分配新蛇 id。真人以 Welcome.player 为稳定玩家 id，State.life 为本人当前或刚死亡的蛇 id。死亡后 removed 移除旧蛇，重生由 fresh 创建新蛇。
- points 按时间从旧到新排列，每点为两个大端 uint16，单位 1/16 像素，坐标先量化再模地图尺寸。每轴最大地图尺寸 4096 像素。fresh 为真时替换整条轨迹，否则追加新增点。length2 是现有 s.length 的两倍，保留半采样增长。按 floor(length2 / 2) 保留最新点，渲染适配层转换成蛇头在前的顺序。
- food 仅发送新增食物，坐标单位同 points。eaten 包含吃掉和过期的 id。全量包含所有食物。按两次广播的世界差异生成，期间出生又消失的对象无需发送。
- 房间向所有在线玩家广播。上限为每蛇 4096 点、全房 2048 颗食物，超长后仅加分，食物满时停止新增。原生客户端将接收上限设为 1 MiB。写队列告警达到 1 MiB 时断开慢连接。

## Skynet、Docker Compose 与 Cloudflare Tunnel

单节点运行 gateway 和每房一份 room，匹配器在 gateway 内串行处理入房。gateway 用 [Skynet websocket](https://github.com/cloudwu/skynet/blob/2d1f991a27bfc5f686cb5f589b05322500c5279e/lualib/http/websocket.lua) 接收 message(id, data, op)，仅接受 binary，发送调用 websocket.write(id, bytes, "binary")。连接与玩家绑定由服务端维护。限制握手时长、入站完整消息 1 KiB、每连接每秒 32 条应用消息和全量请求每秒一次。[启动前的适配脚本](../server/prepare.sh) 限制单帧大小和分片数量。解码失败关闭该连接。gateway 管理席位和恢复令牌。room 独占世界，模拟过程中不等待网络 I/O。

### 复用现有 Cloudflare Tunnel

1. 确认现有 cloudflared 容器的网络。默认使用 cloudflared_default，可用 TUNNEL_NETWORK 覆盖。在仓库根执行 `docker compose up -d --build`。Compose 仅启动 game 服务，使用网络别名 pebble-snake，不发布宿主机端口。隧道凭据继续由原连接器管理。
2. 在现有 Tunnel 的公开应用路由中新增游戏子域名，例如 snake.hanxi.cc。服务类型选择 HTTP，目标为 `http://pebble-snake:8080`。保留请求路径。公网 TLS 在 Cloudflare 边缘终止，最后一段走同机 Docker 网络。网关仅接受 /ws/v2，浏览器来源默认 https://hanxi.cc，可用 WEB_ORIGIN 覆盖。
3. 在 GitHub Actions 仓库变量 SNAKE_WS 填写实际地址，例如 `wss://snake.hanxi.cc/ws/v2`，重新运行 Publish game 和 Nightly。未配置时只打包单机，现有静态托管地址不变。勿在客户端设置 Tunnel Token。
4. 验证公网返回 101 且收到 Welcome 和 State。用 `docker compose logs game` 查看房间进程。服务重启会失去所有房间。停服使用 `docker compose down`，外部网络和已有连接器独立保留。

### 本地验证

Linux 需要 git、C 编译器、make、autoconf、curl。指定一个全新的临时构建目录，在根目录运行 `RUNNER_TEMP="$BUILD_DIR" bash tools/test-online.sh`。脚本下载固定版本依赖并在回环地址启动测试服，退出时停止进程。PORT 默认 18286。

AI 转弯半径和跨边界寻食可用 `lua tests/foraging.lua` 验证。单机和共享世界可分别用 `lua test.lua`、`lua tests/world.lua` 验证。连续转向、快照延迟、跨边界和重生用 `lua tests/steering.lua` 验证。不同刷新率下的网络抖动、视口裁剪、积压与重连用 `lua tests/network.lua` 验证。用 Node.js 22.17 或更新版本执行 `node tests/frames.mjs`，检查帧率调度、暂停、后台恢复和蛇身轮廓。昵称和排序测试用 `lua tests/ranking.lua`，菜单测试用 `lua tests/menu.lua`，花纹位置和蛇头朝向用 `lua tests/appearance.lua`，网络库测试用 `lua 3rd/soluna-net/test.lua`。测试客户端按 MAX_PLAYERS=16 连接，第 17 人应进入新房间。

构建 Web 另需 Emscripten 4.0.17、Lua 5.4、LPeg 和 zip。设置 RUNNER_TEMP、GITHUB_SHA、SNAKE_WS 后执行 `bash .github/web.sh`，产物位于 RUNNER_TEMP/game。本地 HTTP 页面可连接 ws://127.0.0.1:8080/ws/v2，需将服务端 WEB_ORIGIN 设为页面的完整来源。HTTPS 页面使用 WSS。


## 浏览器兼容模式

点击首页左上角的「画质」可查看当前渲染方式和画布像素尺寸。若显示 Canvas 兼容版，下方会列出本次选择原因。Chrome 和微信都按[实际能力](../web/display.js)判断。Soluna 多线程版需要安全上下文、可用的硬件 WebGPU 适配器、跨源隔离和共享内存（`SharedArrayBuffer`）。微信内页面未隔离时直接进入兼容版。其他浏览器会尝试通过 Service Worker 建立隔离，最多重载一次。

浏览器估算的 2G、3G 网速不会触发切换。多线程版加载超过 2.5 秒时，可以手动选择更小的安装包。浏览器开启节省流量或链接指定 [`?lite=1`](https://hanxi.cc/soluna-snake/?lite=1) 时直接下载兼容版。点击「尝试 WebGPU」或打开 [`?lite=0`](https://hanxi.cc/soluna-snake/?lite=0) 可以跳过这两项偏好，重新检测图形能力。兼容版需要 WebAssembly 和 Canvas 2D，联机还需要 WebSocket。

两版都可以直接切换画质，浏览器允许时会在本机保存选择。链接参数可临时指定画质。画布尺寸会随窗口、屏幕像素密度和像素总量上限调整。

| 画质 | 链接参数 | 渲染策略 |
| --- | --- | --- |
| 省电 | `?quality=low` | 最多按 1 倍 CSS 像素绘制，对局上限 60 帧/秒。 |
| 自动（默认） | `?quality=auto` | 最高 2 倍。普通 1 倍密度桌面优先用 1.25 倍超采样。兼容版持续掉帧时尝试降低分辨率。 |
| 高清 | `?quality=high` | 目标 1.5～3 倍，触屏最多约 369 万像素，桌面最多约 829 万像素。对局中保持清晰度，可能更耗电。 |

兼容版自动降档时，宽高各自至少保留初始值的 80%，视野和触控坐标保持不变。若缩放未改善帧率会撤销降档。帧率持续稳定后会尝试逐步恢复清晰度。排行榜用单独的高清画布，随快照和布局变化更新。

两版共用[帧率调度](../web/frames.js)。以触控为主的设备对局上限为 60 帧/秒，桌面上限为 120 帧/秒，实际帧率取决于屏幕刷新率和设备性能。菜单上限为 20 帧/秒，联机等待、阵亡或重连时上限为 30 帧/秒。单机暂停画面稳定后停止连续绘制，输入或窗口变化会唤醒。网页进入后台后停止绘制并暂停音频，联机房间仍会继续模拟。

[兼容版构建脚本](../tools/lite.sh) 使用与 Soluna 相同版本的 Lua，把游戏脚本和贴图嵌入 lite.wasm。联机包同时链接 soluna-net 的浏览器桥和 sproto。两版共用昵称存储、游戏规则、房间和协议。兼容版使用系统字体。请用 [Web 构建脚本](../.github/web.sh) 生成并部署完整的 game 目录，保留 frames.js、display.js、player.js、lite.js、lite.wasm、LICENSE.lua 及原有文件。运行 `node tests/browser.mjs` 验证渲染方式选择和跨源隔离重试，运行 `node tests/frames.mjs` 验证画质切换、分辨率恢复和帧率调度。

## 客户端构建

使用 `git clone --recursive https://github.com/hanxi/soluna-snake.git`。已有工作区执行 `git submodule update --init --recursive`，包括网络库下的 lsocket、mbedTLS 和协议库下的 cloudwu/sproto。

根目录 [make.lua](../make.lua) 设置 lm.soluna_root 后导入两个库。soluna_net_src 负责网络传输及平台链接选项，soluna_sproto_src 负责协议 C 模块。游戏的 client/extension.c 使用两个 register.h 注册模块，共享唯一的 extlua_init。单库独立构建见 [soluna-net](https://github.com/hanxi/soluna-net) 和 [soluna-sproto](https://github.com/hanxi/soluna-sproto)。

Linux 本机准备 PATH 中的 soluna、Git、GCC、Ninja、Lua 5.4、LPeg、Python 3 和 zip。以下示例在全新的构建目录打包，工具链使用 Soluna 自带的 Linux x64 luamake，也可以通过 LUAMAKE 指定本机的 1.11 可执行文件。

~~~bash
mkdir -p tmp
export RUNNER_TEMP=$(mktemp -d "$PWD/tmp/build-XXXXXX")
export SNAKE_WS=wss://snake.hanxi.cc/ws/v2
export GITHUB_SHA=$(git rev-parse HEAD)
source tools/deps.sh
OUT="$RUNNER_TEMP/desktop" TARGET=linux bash tools/extension.sh
bash tools/assets.sh "$RUNNER_TEMP/assets"
(cd "$RUNNER_TEMP/assets" && zip -qr "$RUNNER_TEMP/desktop/main.zip" .)
(cd "$RUNNER_TEMP/desktop" && soluna main.zip)
~~~

若预编译工具提示 GLIBC 版本不匹配，可在本机从源码构建 [luamake](https://github.com/actboy168/luamake)，将 `LUAMAKE` 设为其可执行文件的绝对路径。

Web 构建先启用 Emscripten 4.0.17，执行 `bash .github/web.sh`。Nightly 在 Linux 上用 MinGW-w64 构建 Windows、Zig 交叉编译 macOS ARM64、Android NDK 28 构建 arm64-v8a 和 x86_64。tools/extension.sh 负责给 luamake 传递编译器、平台和输出目录。各目标使用独立构建目录。

首页根据窗口尺寸适配，背景蛇与游戏共享绘制逻辑。未配置 SNAKE_WS 的发行包只显示单机入口。菜单贴图已随项目提交，调整视觉时安装 Python 包 cairocffi、CairoSVG 和系统字体 Noto Sans CJK SC，再运行 `python3 tools/menu.py`。执行 `lua tests/menu.lua` 验证横屏、竖屏和方形窗口的按键区域。
