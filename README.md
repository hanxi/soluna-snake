# soluna-snake

[在线试玩 Pebble Snake](https://hanxi.github.io/soluna-snake/) · [参考视频（X 上的 @awe0_io）](https://x.com/awe0_io/status/2137933366750265619/video/1)

一款用 Lua 编写的贪吃蛇小游戏。蛇身沿圆弧转弯，吃到橙点会长大。每个橙点得 10 分，撞墙或碰到自己就结束。

## 操作

- 按空格或点击右上角按钮开始、暂停和继续，结束后再次按下即可重开。
- 用方向键、WASD 或右下角的虚拟摇杆转向。
- 按 R 回到初始状态。最高分保留到本次页面关闭或刷新。

## 运行

在项目根目录执行 `python3 serve.py`，浏览器打开 <http://localhost:2089/>。服务监听所有网络接口，局域网设备可通过主机 IP 访问。

[Soluna](https://github.com/cloudwu/soluna) 项目入口为 `main.game`。浏览器默认通过 Fengari 和 Canvas 运行同一份 `main.lua` 与 `game.lua`。GitHub Pages 使用这个静态版本，由 `web/canvas.js` 提供绘图和输入接口，未加载 Soluna 引擎。实验性的 Soluna WebGPU 模式仅供本地调试，访问 `http://localhost:2089/?soluna`，部分设备可能白屏。

用 Lua 5.4 执行 `lua test.lua` 可测试移动、碰撞、计分和进食状态。

## 许可

项目原创代码和美术采用 [MIT](LICENSE)。第三方运行时保留各自许可，见 [Soluna](web/LICENSE) 和 [Fengari Web](web/LICENSE.fengari)。
