# PWA 和微信小游戏

<img src="../web/icons/snake.svg" width="96" alt="薄荷绿小蛇和橙子">

## 安装和更新 PWA

用 HTTPS 访问[游戏首页](https://hanxi.cc/soluna-snake/)，在浏览器菜单中选择安装应用或添加到主屏幕。iOS 可通过分享菜单添加。首次访问需联网，等 Service Worker 完成安装后再断网。缓存包含两套渲染器和游戏资源，单机练习可离线运行。兼容版可以先加载较小的运行文件进入大厅，随后 Service Worker 仍会缓存两套渲染器。首次下载流量会受 HTTP 压缩和浏览器缓存影响。账号、排行榜和多人对局仍需服务器。

打开大厅左下角的画质菜单，点击「检查更新」。较窄的窗口只显示滑杆图标。按钮显示当前版本的短提交号，离线或下载失败时可联网后重试。启动、返回前台和前台每 30 分钟也会自动检查更新。新资源全部到齐后切换缓存。大厅自动刷新，游戏中等回到大厅再刷新。下载失败时旧版本继续可用。更新只清理当前路径的游戏缓存，不清理游客凭据。WebGPU 和 Canvas 共用一个 Service Worker。

## 构建和部署 Web

在 Linux x64 上准备 Git、GCC、G++、Ninja、Python 3、Node.js 22、zip、unzip 和 `rsvg-convert`（Debian / Ubuntu 的 `librsvg2-bin`），并启用 Emscripten 4.0.17。以下命令从仓库根目录构建单机版，联机版见[本地启动](online.md#本地启动)。

```bash
unset SNAKE_WS
export RUNNER_TEMP="$PWD/dist/web-solo"
export GITHUB_SHA="$(git rev-parse HEAD)"
export GITHUB_RUN_ID="$(date +%s)"
bash .github/web.sh
python3 -m http.server 8000 --bind 127.0.0.1 --directory "$RUNNER_TEMP/game"
```

打开[本地游戏](http://127.0.0.1:8000/)。[构建脚本](../.github/web.sh)会执行[网格检查](art.md#检查网格与画面)和 [PWA 包测试](../tests/pwa.mjs)，并同时生成两套渲染器。两者共用 [VG 美术数据](art.md)，都可以运行单机或联机版本。

| 渲染方式 | 美术数据与运行文件 |
| --- | --- |
| WebGPU | `main.zip` 保存 Lua 脚本、VG 路径和材质配置。`soluna.js`、`soluna.wasm` 与包含 VG 和渐变着色器的 `snake.wasm` 配套构建。浏览器通过 OffscreenCanvas 提供系统字形。 |
| Canvas | `lite.wasm` 静态链接 VG 与 Canvas 适配器，嵌入路径表和 `vg/paint.lua`。`lite.js` 和 `player.js` 负责启动、画布管理和系统文字绘制。 |

[Soluna 的 WebAssembly 宿主](https://github.com/hanxi/soluna/blob/c1b2ef1c7651d6a16cf41ff26f07e2a2b079292b/src/platform/wasm/README.md)在链接时处理 WebGPU 的空绑定组和动态偏移。[网页入口](../web/index.html)通过 `createApp` 的 `solunaRequestFrame` 和 `solunaGetPixelRatio` 回调接入游戏的[帧率和画质设置](../web/frames.js)。构建脚本直接复制引擎生成的 `soluna.js` 和 `soluna.wasm`。

两个渲染器都使用[系统字体](online.md#系统字体)。[PWA 测试](../tests/pwa.mjs)会检查字体文件和 VG 模块的打包范围。[Nightly 校验](../tests/packages.py)还会检查各平台的安装包和内层 `main.zip`。

部署整个 `$RUNNER_TEMP/game` 目录，支持子目录。源码中的 `web/` 缺少构建产物。更新素材时，整套替换同一次构建的文件，只更新 `main.zip` 会让 Canvas 继续显示旧图。PWA 所需的 180、192、512 像素 PNG 安装图标由 [snake.svg](../web/icons/snake.svg) 在打包时生成，独立于游戏素材。

保留 `revision.txt` 和 `isolate.js` 的相对路径，让浏览器重新验证这两个文件。Pages 和 Nightly 自动注入提交和运行编号。自行部署同一提交的不同构建时，为每次构建设置不同的 `GITHUB_RUN_ID`，让离线缓存能够识别更新。

## 打包微信小游戏

微信通过 WXWebAssembly 运行单线程 Lua，与 Web 兼容版共用 [Soluna Canvas 宿主](https://github.com/hanxi/soluna/blob/c1b2ef1c7651d6a16cf41ff26f07e2a2b079292b/canvas/README.md)。引擎负责 Lua 启动、事件分发、图层、矩形和系统文字。[游戏扩展](../web/lite/extension.c)注册 VG、皮肤和蛇身轨迹接口。[绘图脚本](../web/lite/vectors.js)随两端的 JS 模块一起编译。

`soluna.wasm` 嵌入路径表和 `vg/paint.lua`。联机版还链接 sproto 和 soluna-net。各平台本机凭据独立。小游戏更新下载完成后在大厅应用。

在 Linux x64 上准备 Emscripten 4.0.17、Git、Ninja、Python 3 和 Node.js 22。以下示例打包联机版，还需要 Lua 5.4 和 LPeg。在游戏仓库根目录执行，切换版本时使用新的输出目录。

```bash
git submodule update --init --recursive 3rd/soluna-net 3rd/soluna-sproto
export RUNNER_TEMP="$PWD/dist/wx-online"
export SNAKE_WS=wss://snake.hanxi.cc/ws/v2
mkdir -p "$RUNNER_TEMP"
bash tools/wechat.sh
node tests/wechat.cjs "$RUNNER_TEMP/wechat" ${SNAKE_WS:+online}
```

单机版可跳过网络子模块初始化，把设置地址的一行换成 `unset SNAKE_WS`，并改用 `dist/wx-solo`。最后一行会自动选择测试模式。[测试脚本](../tests/wechat.cjs)用 Node 模拟微信 API，运行编译后的 WASM，检查 VG 网格、渐变、单机入口和更新流程。联机测试还会模拟登录发包、中文昵称输入和登录前的圆角提示，不连接正式服务器。

[tools/wechat.sh](../tools/wechat.sh) 默认拉取固定版本的 Soluna 并初始化 VG。编译脚本、微信画布宿主和 WebSocket 适配由 [Soluna 微信目标](https://github.com/hanxi/soluna/blob/c1b2ef1c7651d6a16cf41ff26f07e2a2b079292b/wechat/README.md)提供。[小游戏入口](../wechat/game.js)负责游戏素材、游客存储和更新时机。Nightly 生成 `soluna-snake-wechat.zip`。

### 使用本地引擎

显式设置 `ENGINE` 后，微信构建会跳过 `tools/deps.sh`。本地分支需要同时提供 `canvas/compile.sh` 和 `wechat/compile.sh`。如已将该分支检出到相邻的 `soluna` 目录，先在游戏仓库运行下列命令，再执行上面的打包步骤。

```bash
export ENGINE="$(cd ../soluna && pwd)"
git -C "$ENGINE" submodule update --init 3rd/lua bin/luamake-bin
git submodule update --init --recursive 3rd/soluna-vg
```

执行 `unset ENGINE` 可恢复使用默认引擎。

## 预览和提审

1. 在微信开发者工具中以**小游戏**导入生成的 `wechat` 目录。源码目录缺少编译产物。默认配置使用 `touristappid`。用自己的小游戏 AppID 构建时设置环境变量或仓库变量 `WECHAT_APPID`。
2. 在小游戏后台配置 socket 合法域名 `wss://snake.hanxi.cc` 和 `wss://game.home.hanxi.cc:3443`。自建服务器请换成实际域名。游戏连接路径为 `/ws/v2`。网关会校验存在的 Origin 请求头，若真机返回 403，检查网关日志和来源配置。
3. 在真机检查首次登录、重启后游客身份、中文昵称、购买演示、技能乱斗、经典模式、单机练习、双指操作、切后台恢复和版本更新。游戏内蛇币购买目前是模拟功能，不接微信支付。提审前确认演示入口和说明适合发布版本。
4. Nightly 在微信压缩包的 `icons/512.png` 提供头像。它和 PWA 安装图标都在打包时从[矢量源文件](../web/icons/snake.svg)生成。根据实际运营主体在后台完成游戏资料、资质、用户隐私和审核配置，再上传体验版并提交审核。不要在项目中保存 AppSecret 或上传密钥。
