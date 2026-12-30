# soluna-snake

Pebble Snake 是一款用 [Soluna](https://github.com/cloudwu/soluna) 和 Lua 开发的贪吃蛇游戏。每吃到一个橙点，蛇身就会长一格，得分增加 10 分。撞墙或咬到自己时，本局结束。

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
| 开始、暂停、继续或结束后重开 | 空格或 Enter | 点击右上角按钮 |
| 转向 | 方向键或 WASD | 拖动右下角摇杆，或在棋盘上滑动 |
| 返回初始状态 | R | — |

网页版使用 Soluna WebAssembly 和 WebGPU。在线试玩需要浏览器和设备支持 WebGPU。

## 许可

项目代码和原创美术采用 [MIT 许可证](LICENSE)。Soluna 运行时的许可见 [web/LICENSE](web/LICENSE)。
