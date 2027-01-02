# 矢量素材维护指南

游戏启动时用 [soluna-vg](https://github.com/hanxi/soluna-vg) 把 Lua 路径转成三角网格。仓库已包含生成好的 [art/paths.lua](../art/paths.lua)，[运行游戏](../README.md#从源码运行)和[打包客户端](online.md#客户端构建)都不需要安装 SVG 解析器。

## 修改哪份文件

| 要改的内容 | 源文件 | 改完后 |
| --- | --- | --- |
| 蛇脸、眨眼、舌头、围巾和斑纹 | [tools/snake.cjs](../tools/snake.cjs) | 重新生成路径表 |
| 角色头饰、技能图标、蛇币和球形小地图 | [tools/roles.cjs](../tools/roles.cjs) | 重新生成路径表 |
| 标题、按钮文字、数字、水果和 GitHub 图标 | [tools/menu.py](../tools/menu.py)、[tools/github.svg](../tools/github.svg) | 重新生成路径表 |
| 摇杆、阴影、光晕、按钮底板和蛇身圆片 | [art/shapes.lua](../art/shapes.lua) | 直接打包 |
| 角色配色、蛇头轮廓和斑纹间距 | [client/appearance.lua](../client/appearance.lua) | 直接打包 |
| PWA 安装图标和微信头像 | [web/icons/snake.svg](../web/icons/snake.svg) | [重新构建 Web 包](distribution.md#构建和部署-web) |

## 重新生成路径表

在 Linux 下准备 Git、C 编译器、Node.js、Python 3、Cairo、Python 包 `cairocffi`、Noto Sans CJK SC 字体、Lua 5.4 和匹配的开发头文件。在仓库根目录用 Bash 执行。

```bash
export RUNNER_TEMP="${RUNNER_TEMP:-$PWD/dist/art}"
mkdir -p "$RUNNER_TEMP"
bash tools/art.sh
git diff -- art/paths.lua
```

[tools/art.sh](../tools/art.sh) 在构建目录中拉取固定版本的 [soluna-svg](https://github.com/hanxi/soluna-svg) 和 NanoSVG，编译临时的 `svg.so`。三个绘图脚本输出临时 SVG，[tools/paths.lua](../tools/paths.lua) 将轮廓、填充、描边和渐变写入 `art/paths.lua`。请将源文件和重新生成的路径表一同提交。手改路径表的内容会在下次生成时被覆盖。

- 默认命令为 `lua`，头文件目录为 `/usr/include/lua5.4`。如果系统安装了多个版本，可用 `LUA=lua5.4 LUA_INCLUDE=/usr/include/lua5.4 bash tools/art.sh` 指定同一版本。
- 标题、静态按钮和数字在生成美术时转为 VG 轮廓。昵称、排行榜等动态文本在运行时使用[系统字体](online.md#系统字体)，无需打包字库。若提示 `Missing glyph` 或文字路径出现大面积意外变化，用 `fc-match 'Noto Sans CJK SC'` 检查实际选用的字体。

## 新增素材

1. 在上表对应的源文件中添加素材。生成脚本用文件名作为键，名称只用英文字母和数字，避免重名。直接写 Lua 形状时可参考 `art.direction` 和 `art.pad`，路径字段见 [VG 路径格式](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/docs/path_table.lua)。
2. 在 [main.lua](../main.lua) 的 `names` 中登记名称。仅联机使用的素材放进 `if endpoint then` 分支。角色图标 `powerN` 和头饰 `hatN` 按[角色表](../shared/catalog.lua)自动登记，普通小蛇没有头饰。
3. 用 `draw(name, x, y, scale)` 绘制。`x, y` 对应设计画布的中心，透明边距也计入宽高。替换同名素材时保留画布尺寸和中心，避免眼睛、帽子或阴影偏位。
4. 运行下方的网格检查，再重新打包预览。测试会遍历所有素材，实际启动时只加载当前模式登记的名称，所以还要进入使用新素材的界面。

例如，在 `art/shapes.lua` 末尾的 `return art` 之前加入下面的定义，就能画一个由浅黄过渡到橙色的圆。这里 [`vg.paint`](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/vg/paint.lua) 提供的 `linear(x, y, dx, dy, stops)` 的后两个坐标参数是方向向量，渐变从 `(24, 4)` 延伸到 `(24, 44)`。

```lua
art.sun = {
    width = 48, height = 48,
    disc(24, 24, 20, linear(24, 4, 0, 40, {
        {0, 0xffffd66b}, {1, 0xfff46b14},
    })),
}
```

在 `names` 中加入 `"sun"` 后，可在绘制函数中调用 `draw("sun", x, y, 1)`。这种直接写入 Lua 的形状无需运行 `tools/art.sh`。

## 渐变与缓存

[client/vector.lua](../client/vector.lua) 将整份素材交给 `vg.geometry`。VG 为每个输出部件保留对应的 `fill_gradient` 或 `stroke_gradient`，可通过 `part.paint` 读取。单条路径的 `tolerance` 可以覆盖全局细分精度。

[渐变接口](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/README.md#gradient-paints)支持线性和径向渐变，默认延展方式为 `pad`，还可选 `repeat` 或 `reflect`。将色标按位置从小到大排列，位置范围为 0 到 1。色标使用完整的 `0xAARRGGBB`，例如 `0x00ffffff` 表示透明白色。线性渐变的方向向量不能为零，径向渐变需要可逆的变换矩阵。

- **桌面、Android 和 WebGPU** 使用带抗锯齿数据的网格，相同几何只上传一次。[VG 渐变模块](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/vg/gradient.lua)复用 [Soluna Playground](https://github.com/hanxi/soluna_playground) 的方案，每张离屏纹理最多放 8 个遮罩。色带占 3 行，[着色器](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/src/gradient.glsl)采样中间一行，避免非整数像素倍率下混入相邻颜色。水果等高频素材在首帧绘制后缓存，蛇身各层共用一张圆片遮罩。
- **Web Canvas 和微信** 只传递三角形顶点坐标。[VG 的 Canvas 适配器](https://github.com/hanxi/soluna-vg/blob/4802720dd458a5bf43d7172c995208bc7c203385/src/vg_canvas.c)从 WASM 内存读取网格，用反向变换还原渐变，在启动时将素材画到离屏画布。[游戏端绘图脚本](../web/lite/vectors.js)负责画布缓存和蛇身轨迹。[两端的构建脚本](../tools/canvas.sh)通过 `--pre-js` 将同一份脚本编入 Web 的 `lite.js` 和微信的 `soluna.js`。

## 检查网格与画面

在 Linux x64 上准备 Git、GCC、Ninja 和 Python 3，在仓库根目录执行。无需图形窗口、服务器或已安装的 Soluna 可执行文件。

```bash
export RUNNER_TEMP="${RUNNER_TEMP:-$PWD/dist/art}"
mkdir -p "$RUNNER_TEMP"
source tools/deps.sh
TARGET=test OUT="$RUNNER_TEMP/check" bash tools/extension.sh
"$RUNNER_TEMP/check/vectors"
```

[测试入口](../tests/vectors.c)直接链接 VG 和引擎的 Lua，运行[系统字体选择测试](../tests/systemfont.lua)和[网格测试](../tests/vectors.lua)。网格测试检查两种网格格式、渐变参数、角色素材、缓存尺寸和 [main.game](../main.game) 中的 `shape_vertex_max`。只改 Lua 或路径表后，可在仓库根目录直接重跑最后一行。

迁移时全量检查覆盖 89 份素材、77 个渐变，去重后占用 360,219 个顶点，上限为 393,216。接近上限时先检查重复轮廓和曲线细分精度。给大面积柔和阴影设置较大的 `tolerance` 可以减少顶点，示例见 `art/shapes.lua` 的 `raised`。

网格测试模拟 GPU 提交。验收画面时，分别用 [Canvas](http://127.0.0.1:8000/?lite=1) 和 [WebGPU 优先](http://127.0.0.1:8000/?lite=0) 打开[本地构建](distribution.md#构建和部署-web)，在左下角画质菜单确认实际渲染方式。检查标题、蛇身高光和摇杆中心的透明区域，再切换横竖屏和画质查看渐变边缘。头饰和技能图标可在[联机版](online.md#本地启动)的角色图鉴中逐个预览。

## 素材体积

迁移前以 [f8f5c67](https://github.com/hanxi/soluna-snake/tree/f8f5c67dbcc792d320fc5f6857f5dc3492611353/art) 的 84 张游戏 PNG 为基准，迁移后统计 `art/paths.lua` 和 `art/shapes.lua`。下表只比较美术数据，未计入引擎、扩展、音效、字体、安装图标和文档截图。

| 统计方式 | 迁移前 | 迁移后 | 减少 |
| --- | ---: | ---: | ---: |
| 源文件合计 | 929,984 字节 | 126,661 字节 | 86.4% |
| ZIP 压缩（Deflate 级别 6） | 890,942 字节 | 35,081 字节 | 96.1% |
