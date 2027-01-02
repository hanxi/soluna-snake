# 贪吃蛇大冒险（Pebble Snake）

[在线试玩](https://hanxi.cc/soluna-snake/) · [高清试玩](https://hanxi.cc/soluna-snake/?quality=high) · [直接打开兼容版](https://hanxi.cc/soluna-snake/?lite=1) · [下载 Nightly](https://github.com/hanxi/soluna-snake/releases/tag/nightly) · [联机与部署](docs/online.md)

[安装 PWA 与打包微信小游戏](docs/distribution.md) · [从源码运行](#从源码运行) · [修改矢量素材](docs/art.md)

用 [Soluna](https://github.com/cloudwu/soluna) 和 Lua 开发的贪吃蛇游戏。拖动摇杆或滑动屏幕控制方向，吃水果变长。橙子、梨、葡萄和草莓分别值 5、10、20 和 40 分，随机刷新概率分别为 50%、28%、12% 和 10%。可以从自己的身体穿过，撞到其他蛇会死亡。视觉设计参考 @awe0_io 的贪吃蛇视频。

- **技能乱斗** 用当前装备的角色加入联机房间。死亡后可花 10 蛇币复活，或结束对局领取奖励。
- **经典模式** 所有角色只有外观差异。不能使用技能或复活，最高长度单独排名。
- **单机练习** 在原来的无限地图和 10 条 AI 蛇一起游玩，可暂停，不影响联机数据。
- **球形小地图** 左下角的箭头指示自己的朝向，红点代表其他蛇，金点标记高分果实。轻触可放大。联机地图为 8000 × 8000，穿过一边会从另一边出现。普通移动、转向和跟随镜头保持原来的手感。

技能乱斗和角色试用中，除吸管小蛇外，每吃一颗草莓升一级，进度显示在屏幕正上方。每满 5 级进度归零，主动技能增加一次使用机会，货车和透明小蛇自动追加一次完整技能时长，普通小蛇额外长一节。复活保留进度。

## 游客与蛇币

联机版第一次进入大厅时，服务器自动创建游客角色并发放 100 蛇币。以后用本机凭据自动登录。昵称、蛇币、已解锁角色、装备和战绩保存在服务器。**清除凭据或卸载应用可能失去账号访问权限**。点击右上角的资料卡可查看 ID 和修改昵称。

点击左上角蛇币余额或加号进入商店。第一版使用模拟购买，1 元兑换 100 蛇币，点击档位直接到账，不涉及真实支付。点击角色图鉴可免费试用任一角色，试用房间不计战绩和奖励。正式解锁后点击「装备角色」，也可以在大厅通过左右箭头切换。

| 角色 | 蛇币 | 技能乱斗中的能力 |
| --- | ---: | --- |
| 普通小蛇 | 20000 | 吃果实成长，初始拥有 |
| 货车小贪吃蛇 | 20000 | 开局 3 分钟撞蛇不死，其他蛇撞你会死，仍可被技能击中 |
| 黑洞小蛇 | 20000 | 选择视野内空地，整条蛇瞬移，10 次 |
| 火龙小蛇 | 20000 | 沿前进方向发射火球，击杀第一个命中的目标，5 次 |
| 炸弹小蛇 | 20000 | 向前投弹，落地 1 秒后爆炸，击杀圈内敌人，5 次 |
| 雪人小蛇 | 20000 | 发射雪球，冻结命中目标 10 秒，10 枚 |
| 透明小蛇 | 20000 | 开局自动隐身 5 分钟，其他蛇看不到你，技能打不到你，仍要避开蛇身 |
| 法术小蛇 | 20000 | 初始可发射一次豌豆，每次分裂数量翻倍，最多 128 颗，每颗击杀一个目标 |
| 吸管小蛇 | 20000 | 每局 5 次。吸走最近的 500 颗葡萄（不足时吸走全部，不计分或增长），变身地鼠 20 秒，免疫攻击并可撞击敌人。 |
| 无敌小蛇 | 1000000 | 无限次，手动开启后持续至死亡。免疫碰撞和技能，两条开启无敌的小蛇相撞时双方死亡。 |
| 飞行小蛇 | 100000 | 每局一次，起飞后再按技能轰炸地球并降落，消灭除自己和已开启无敌的小蛇外的所有蛇。 |

网页版自动选择 WebGPU 或 Canvas，可在首页左下角切换画质。详见[浏览器兼容模式](docs/online.md#浏览器兼容模式)。右下角的 GitHub 按钮打开[项目仓库](https://github.com/hanxi/soluna-snake)。

## Nightly 下载

[查看构建记录](https://github.com/hanxi/soluna-snake/actions/workflows/nightly.yml)

每天北京时间 03:00 触发构建，成功后更新同一个 Nightly 预发布版本。桌面包内含 Soluna、`main.zip` 和绘图扩展（Windows 为 `snake.dll`，Linux 和 macOS 为 `snake.so`）。请完整解压，保留这三个文件在同一目录。

| 平台 | 启动方式 |
| --- | --- |
| Windows x64 | 双击 `Pebble.exe` |
| macOS Apple Silicon | 打开 `Pebble.command` |
| Linux x64 | 在解压目录运行 `./Pebble.command` |
| Android arm64-v8a / x86_64 | 安装 APK。每次构建使用新的调试签名，更新前需卸载旧版 |
| Web | 解压到支持 HTTPS 的静态站点，或直接[在线试玩](https://hanxi.cc/soluna-snake/) |
| 微信小游戏 | 在微信开发者工具中[导入压缩包里的 `wechat` 目录](docs/distribution.md#预览和提审) |

发布页附有 `SHA256SUMS`，可用于核对下载文件。各平台的昵称、排行榜和界面文字使用[系统字体](docs/online.md#系统字体)，下载包不含字体文件。Linux 用户若看到中文方框，请安装支持简体中文的字体，例如 Noto Sans CJK SC。

## 从源码运行

以下命令在 Linux x64 上构建并运行单机版。将下载的 [Soluna](https://github.com/cloudwu/soluna/releases/tag/nightly) 命名为 `soluna`，赋予执行权限并放进 `PATH`。准备 Git、GCC、Ninja 和 Python 3，在仓库根目录用 Bash 执行。首次构建会下载固定版本的 Soluna 源码和工具，并初始化 soluna-vg 和 libtess2 子模块。

```bash
unset SNAKE_WS
export RUNNER_TEMP="$PWD/dist/solo"
mkdir -p "$RUNNER_TEMP"
source tools/deps.sh
TARGET=linux OUT="$RUNNER_TEMP/desktop" bash tools/extension.sh
bash tools/assets.sh "$RUNNER_TEMP/desktop"
(cd "$RUNNER_TEMP/desktop" && soluna main.game)
```

单机版也要加载 `snake` 扩展。在同一构建目录下，改好 Lua 或重新生成路径表后，重新执行最后两行即可。修改 C 或着色器后，从编译扩展那行开始执行。联机版、其他平台和 LuaMake 版本问题见[客户端构建](docs/online.md#客户端构建)。

## 矢量素材

游戏美术随包提供 [VG 路径表](art/paths.lua)和 [Lua 形状定义](art/shapes.lua)，合计约 124 KiB。各端启动时用 [soluna-vg](https://github.com/hanxi/soluna-vg) 生成网格，运行时无需解析 SVG 或加载 PNG 贴图。[VG 渐变模块](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/README.md#gradient-paints)负责线性和径向渐变。原生端和 WebGPU 使用遮罩和色带，Web Canvas 和微信共用 VG 的 Canvas 2D 绘制代码。

日常构建直接使用仓库里的路径表。修改蛇身配色、绘制新图标或重新生成路径时，参见[矢量素材维护指南](docs/art.md)，其中包含源文件对照、生成命令和网格测试。

## 操作

| 动作 | 键盘 | 鼠标或触屏 |
| --- | --- | --- |
| 编辑昵称 | Enter 确认，Esc 取消 | 点击游客资料中的昵称 |
| 展开或收起排名 / 小地图 | — | 点击对应区域 |
| 联机游戏 | Enter 进入乱斗，O 进入经典 | 点击「技能乱斗」或「经典模式」 |
| 开始单机 | 空格或方向键、WASD | 点击「单机练习」 |
| 单机暂停、继续或重试 | 空格或 Enter | 点击右上角暂停或重试按钮 |
| 返回模式选择 | Esc 或 O | 点击右上角小房子 |
| 转向 | 方向键或 WASD | 拖动底部摇杆，或在地图上滑动 |
| 联机加速 | 按住 Shift | 点闪电切换加速和减速 |
| 施放主动技能 | 空格，再次按下可取消瞬移瞄准 | 点右下角技能，黑洞小蛇再点目标位置 |
| 乱斗复活 | 阵亡时按 R | 点击复活按钮 |
| 结算、再来一局 | 阵亡后按 Enter 结算，再按 Enter 重开 | 点击相应按钮 |
| 单机重置、联机退出 | R，联机阵亡时除外 | — |

## 开发与部署

- [本地部署](docs/online.md#本地启动)使用单节点 [SkyExt](https://github.com/hanxi/skyext) 和 MongoDB。无需 Redis 或 etcd。现有 Cloudflare Tunnel 的启动方式见[部署指南](docs/online.md#复用现有-cloudflare-tunnel)。
- 联机包需要打包[协议](shared/snake.sproto)、服务器地址和网络扩展。见[客户端构建](docs/online.md#客户端构建)。[Pages](.github/workflows/pages.yml) 和 [Nightly](.github/workflows/nightly.yml) 从仓库变量 `SNAKE_WS` 读取地址，留空时只打包单机入口。

## 许可

项目代码和原创美术使用 [MIT 许可证](LICENSE)。VG 的渐变材质改编自 Soluna Playground，遵循 [Apache-2.0](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/LICENSE.playground)。另见 [Soluna 运行时许可](web/LICENSE)、[soluna-vg 许可](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/LICENSE)、[libtess2 许可](https://github.com/memononen/libtess2/blob/8dbd6483e920311a58c9af10a10beb278efebc36/LICENSE.txt)、[GitHub Octicons 许可](art/LICENSE.octicons) 和 [静态字形所用的 Noto 字体许可](art/LICENSE.noto)。
