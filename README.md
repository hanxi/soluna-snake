# soluna-snake

Pebble Snake 是一款用 [Soluna](https://github.com/cloudwu/soluna) 和 Lua 开发的贪吃蛇游戏。橙点分为小、普通、大、稀有四档，分别值 5、10、20、40 分。每累计吃到 10 分，蛇身增长一节。地图无限延伸，镜头跟随蛇头。你可以穿过自身，撞到其他蛇时死亡并掉落食物。场上有 8 条会自动补位的 AI 蛇。

[在线试玩](https://hanxi.cc/soluna-snake/) · [设计参考视频 · @awe0_io](https://x.com/awe0_io/status/2137933366750265619/video/1)

## Nightly 下载

[下载最新版](https://github.com/hanxi/soluna-snake/releases/tag/nightly) · [查看构建记录](https://github.com/hanxi/soluna-snake/actions/workflows/nightly.yml)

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

从 [Soluna Releases](https://github.com/cloudwu/soluna/releases/tag/nightly) 下载适合你系统的可执行文件。将其命名为 `soluna`（Windows 下为 `soluna.exe`）并放入 `PATH`，然后在项目根目录运行：

```sh
soluna main.game
```

## 操作

| 动作 | 键盘 | 鼠标或触屏 |
| --- | --- | --- |
| 进入在线房间 | O | 点击「在线游戏」 |
| 开始单机 | 空格或 Enter | 点击「单机游戏」 |
| 单机暂停或继续、死亡后重试 | 空格或 Enter | 点击右上角暂停或重试按钮 |
| 返回模式选择 | Esc 或 O | 点击右上角小房子 |
| 转向 | 方向键或 WASD | 拖动底部居中的 360° 摇杆，或在地图上滑动 |
| 单机重置 | R | — |

网页版使用 Soluna WebAssembly 和 WebGPU。在线试玩需要浏览器和设备支持 WebGPU。

## 许可

项目代码和原创美术采用 [MIT 许可证](LICENSE)。Soluna 运行时的许可见 [web/LICENSE](web/LICENSE)。

## 在线模式

网络与协议依赖采用 Git 子模块 [soluna-net](https://github.com/hanxi/soluna-net) 和 [soluna-sproto](https://github.com/hanxi/soluna-sproto)。本地构建在线版前执行 `git submodule update --init --recursive`。

首页有「在线游戏」和「单机游戏」两个入口。在线自动分房，每房最多 16 人，人少时 AI 补位。在线对局不暂停，死亡后可在原房间重生。点击小房子离开房间并返回首页。

[make.lua](make.lua) 将两个库的源文件集合链接到同一个 snake_net 扩展。使用 luamake 1.11 和 Ninja，执行 `luamake -soluna_source /path/to/soluna` 可构建本机扩展。完整的客户端打包方法见[构建说明](docs/online.md#客户端构建)。

服务端使用 Skynet 和 Docker Compose，复用现有 Cloudflare Tunnel。设置仓库变量 `SNAKE_WS` 后，Web 和 Nightly 构建会加入在线功能。未配置时保持单机。详见[部署与验证](docs/online.md#复用现有-cloudflare-tunnel)和[协议定义](shared/snake.sproto)。
