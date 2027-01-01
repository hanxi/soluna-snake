# Pebble Snake

[在线试玩](https://hanxi.cc/soluna-snake/) · [高清试玩](https://hanxi.cc/soluna-snake/?quality=high) · [直接打开兼容版](https://hanxi.cc/soluna-snake/?lite=1) · [下载 Nightly](https://github.com/hanxi/soluna-snake/releases/tag/nightly) · [联机与部署](docs/online.md)

| 模式选择 | 单机游戏 | 在线游戏 |
| :---: | :---: | :---: |
| <a href="docs/screenshots/menu.png"><img src="docs/screenshots/menu.png" alt="首页编辑昵称和选择游戏模式" width="280"></a> | <a href="docs/screenshots/offline.png"><img src="docs/screenshots/offline.png" alt="戴橙色围巾的白蛇在多条彩色 AI 蛇之间转向" width="280"></a> | <a href="docs/screenshots/online.png"><img src="docs/screenshots/online.png" alt="在线满房对局的玩家昵称和排行榜" width="280"></a> |

用 [Soluna](https://github.com/cloudwu/soluna) 和 Lua 开发的贪吃蛇游戏。网页版根据浏览器能力和节省流量设置选择 WebGPU 多线程版或 Canvas 兼容版。微信内置浏览器也会检测实际能力，详情见[浏览器兼容模式](docs/online.md#浏览器兼容模式)。首页右下角的 GitHub 按钮通过 `soluna.url.open` 打开[项目仓库](https://github.com/hanxi/soluna-snake)。视觉设计参考 @awe0_io 的贪吃蛇视频。

- **网页画质** 打开首页左上角的「画质」可查看渲染方式、分辨率和进入兼容版的原因。两版都能切换省电、自动和高清。手机发热时建议选省电。
- **认出自己的蛇** 戴橙色围巾、背上有薄荷色斑点的白蛇是你。蛇信指向前进方向。
- **在线游戏**自动加入有空位的房间。默认每房最多 16 人，人数少时 AI 补位。地图大小为 4000 × 4000，越过边缘会从另一侧出现。死亡后可在原房间重生，联机时无法暂停。
- **昵称与排名** 点击首页铅笔修改昵称，支持 1～12 个汉字、英文字母或数字。房间排行榜只统计真人，橙色为自己。点击榜单可查看全部名次。
- **单机游戏**使用无限地图，镜头跟随蛇头，8 条 AI 蛇自动补位。无需连接游戏服务器。
- **计分**左上角大数字是当前得分，皇冠旁是最高分。单机保留到退出程序，联机保留到离开本次会话。橙点分值为 5、10、20、40，每累计 10 分增长一节。蛇可以穿过自身，撞到其他蛇会死亡并掉落食物。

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
| 编辑昵称 | Enter 确认，Esc 取消 | 点击昵称，输入后点击别处保存 |
| 展开或收起排名 | — | 点击排行榜 |
| 进入在线房间 | O | 点击「在线游戏」 |
| 开始单机 | 空格、Enter 或方向键、WASD | 点击「单机游戏」 |
| 单机暂停或继续、死亡后重试 | 空格或 Enter | 点击右上角暂停或重试按钮 |
| 返回模式选择 | Esc 或 O | 点击右上角小房子 |
| 转向 | 方向键或 WASD | 拖动底部居中的 360° 摇杆，或在地图上滑动 |
| 单机重置、联机退出 | R | — |

## 开发与部署

先运行 `git submodule update --init --recursive`。根目录的 [make.lua](make.lua) 将 [soluna-net](https://github.com/hanxi/soluna-net) 和 [soluna-sproto](https://github.com/hanxi/soluna-sproto) 链接为 `snake_net`。联机版还需要打包[协议](shared/snake.sproto)、服务器地址和对应平台的扩展，详见[客户端构建](docs/online.md#客户端构建)。

[Pages](.github/workflows/pages.yml) 和 [Nightly](.github/workflows/nightly.yml) 从仓库变量 `SNAKE_WS` 读取连接地址。联机使用 `wss://snake.hanxi.cc/ws/v2`，旧版需要更新。留空时只显示单机入口。[Skynet 服务](server/gateway.lua) 通过 [Docker Compose](compose.yaml) 部署，使用[现有 Cloudflare Tunnel](docs/online.md#复用现有-cloudflare-tunnel) 提供 WSS。

蛇的[造型和配色](client/appearance.lua)由各端共用。[角色贴图脚本](tools/snake.cjs)生成的 PNG 已随仓库提供。修改矢量图案时，在装有 `@resvg/resvg-js` 2.6.2 的 Node.js 环境中运行 `node tools/snake.cjs` 即可重新生成。

## 许可

项目代码和原创美术使用 [MIT 许可证](LICENSE)。另见 [Soluna 运行时许可](web/LICENSE)、[GitHub Octicons 许可](art/LICENSE.octicons) 和 [Noto Sans SC 字体许可](client/fonts/OFL.txt)。
