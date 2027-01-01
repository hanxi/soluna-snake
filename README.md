# 贪吃蛇大冒险（Pebble Snake）

[安装 PWA、微信小游戏打包与提审](docs/distribution.md)

[在线试玩](https://hanxi.cc/soluna-snake/) · [高清试玩](https://hanxi.cc/soluna-snake/?quality=high) · [直接打开兼容版](https://hanxi.cc/soluna-snake/?lite=1) · [下载 Nightly](https://github.com/hanxi/soluna-snake/releases/tag/nightly) · [联机与部署](docs/online.md)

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
| <img src="art/power1.png" width="28" alt=""> 普通小蛇 | 20000 | 吃果实成长，初始拥有 |
| <img src="art/power2.png" width="28" alt=""> 货车小贪吃蛇 | 20000 | 开局 3 分钟撞蛇不死，其他蛇撞你会死，仍可被技能击中 |
| <img src="art/power3.png" width="28" alt=""> 黑洞小蛇 | 20000 | 选择视野内空地，整条蛇瞬移，10 次 |
| <img src="art/power4.png" width="28" alt=""> 火龙小蛇 | 20000 | 沿前进方向发射火球，击杀第一个命中的目标，5 次 |
| <img src="art/power5.png" width="28" alt=""> 炸弹小蛇 | 20000 | 向前投弹，落地 1 秒后爆炸，击杀圈内敌人，5 次 |
| <img src="art/power6.png" width="28" alt=""> 雪人小蛇 | 20000 | 发射雪球，冻结命中目标 10 秒，10 枚 |
| <img src="art/power7.png" width="28" alt=""> 透明小蛇 | 20000 | 开局自动隐身 5 分钟，其他蛇看不到你，技能打不到你，仍要避开蛇身 |
| <img src="art/power8.png" width="28" alt=""> 法术小蛇 | 20000 | 初始可发射一次豌豆，每次分裂数量翻倍，最多 128 颗，每颗击杀一个目标 |
| <img src="art/power9.png" width="28" alt=""> 吸管小蛇 | 20000 | 每局 5 次。吸走最近的 500 颗葡萄（不足时吸走全部，不计分或增长），变身地鼠 20 秒，免疫攻击并可撞击敌人。 |
| <img src="art/power10.png" width="28" alt=""> 无敌小蛇 | 1000000 | 无限次，手动开启后持续至死亡。免疫碰撞和技能，两条开启无敌的小蛇相撞时双方死亡。 |
| <img src="art/power11.png" width="28" alt=""> 飞行小蛇 | 100000 | 每局一次，起飞后再按技能轰炸地球并降落，消灭除自己和已开启无敌的小蛇外的所有蛇。 |

网页版自动选择 WebGPU 或 Canvas，可在首页左下角切换画质。详见[浏览器兼容模式](docs/online.md#浏览器兼容模式)。右下角的 GitHub 按钮打开[项目仓库](https://github.com/hanxi/soluna-snake)。

## Nightly 下载

[查看构建记录](https://github.com/hanxi/soluna-snake/actions/workflows/nightly.yml)

每天北京时间 03:00 触发构建，成功后更新同一个 Nightly 预发布版本。桌面包内含 Soluna 和游戏资源，请完整解压后运行。

| 平台 | 启动方式 |
| --- | --- |
| Windows x64 | 双击 `Pebble.exe` |
| macOS Apple Silicon | 打开 `Pebble.command` |
| Linux x64 | 在解压目录运行 `./Pebble.command` |
| Android arm64-v8a / x86_64 | 安装 APK。每次构建使用新的调试签名，更新前需卸载旧版 |
| Web | 解压到支持 HTTPS 的静态站点，或直接[在线试玩](https://hanxi.cc/soluna-snake/) |

发布页附有 `SHA256SUMS`，可用于核对下载文件。

## 从源码运行

从 [Soluna Releases](https://github.com/cloudwu/soluna/releases/tag/nightly) 下载适合你系统的可执行文件。将其命名为 `soluna`（Windows 下为 `soluna.exe`）并放入 `PATH`，在项目根目录运行以下命令可启动单机版。

```sh
soluna main.game
```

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
- 蛇的[造型和配色](client/appearance.lua)由各端共用。[蛇身](tools/snake.cjs)和[角色、蛇币及小地图](tools/roles.cjs)的 PNG 已随项目提供。重新生成时在安装了 `@resvg/resvg-js` 2.6.2 的 Node.js 环境中运行 `node tools/snake.cjs` 和 `node tools/roles.cjs`。

## 许可

项目代码和原创美术使用 [MIT 许可证](LICENSE)。另见 [Soluna 运行时许可](web/LICENSE)、[GitHub Octicons 许可](art/LICENSE.octicons) 和 [Noto Sans SC 字体许可](client/fonts/OFL.txt)。
