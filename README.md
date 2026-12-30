# soluna-snake

[在线试玩 Pebble Snake](https://hanxi.cc/soluna-snake/) · [参考视频（X 上的 @awe0_io）](https://x.com/awe0_io/status/2137933366750265619/video/1)

一款用 Lua 编写的贪吃蛇小游戏。蛇身沿圆弧转弯，吃到橙点会长大。每个橙点得 10 分，撞墙或碰到自己就结束。

## 操作

- 按空格或点击右上角按钮开始、暂停和继续，结束后再次按下即可重开。
- 用方向键、WASD 或右下角的虚拟摇杆转向，也可以直接在棋盘上滑动。
- 按 R 回到初始状态。最高分保留到本次页面关闭或刷新。

## 运行

在项目根目录执行 `python3 serve.py`，浏览器打开 <http://localhost:2089/>。服务监听所有网络接口，局域网设备请使用 HTTPS 在线试玩链接。

[Soluna](https://github.com/cloudwu/soluna) 项目入口为 `main.game`。网页版通过 Soluna WebAssembly 运行 Lua，由 WebGPU 绘制。请使用支持 WebGPU 的浏览器，通过 HTTPS 或 localhost 访问。GitHub Pages 首次访问会注册 Service Worker 并自动刷新，以启用跨源隔离。

用 Lua 5.4 执行 `lua test.lua` 可测试移动、碰撞、计分和进食状态。

## 许可

项目原创代码和美术采用 [MIT](LICENSE)。Soluna 运行时保留[原许可](web/LICENSE)。
