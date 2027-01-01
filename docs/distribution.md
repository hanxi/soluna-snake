# PWA 和微信小游戏

<img src="../web/icons/192.png" width="96" alt="薄荷绿小蛇和橙子">

## 安装和更新 PWA

用 HTTPS 访问[游戏首页](https://hanxi.cc/soluna-snake/)，在浏览器菜单中选择安装应用或添加到主屏幕。iOS 可通过分享菜单添加。首次访问需联网，等 Service Worker 完成安装后再断网。缓存包含两套渲染器和游戏资源，单机练习可离线运行。账号、排行榜和多人对局仍需服务器。

按[联机指南](online.md#本地启动)构建，部署整个 `$RUNNER_TEMP/game`。支持子目录。保留 `revision.txt` 和 `isolate.js` 原路径，服务器应让浏览器重新验证该文件，避免长期缓存。Pages 和 Nightly 会注入提交和运行编号。自行部署同一提交的不同构建时，给 `GITHUB_RUN_ID` 设置不同的数字。

在支持离线缓存的浏览器或已安装的 PWA 中，打开大厅左下角「画质」，点击「检查更新」。按钮显示当前版本的短提交号。离线或下载失败时可联网后重试。启动、返回前台和前台每 30 分钟也会自动检查更新。新资源全部到齐后切换缓存。大厅自动刷新，游戏中等回到大厅再刷新。下载失败时旧版本继续可用。更新只清理当前路径的游戏缓存，不清理游客凭据。WebGPU 和 Canvas 共用一个 Service Worker。

## 打包微信小游戏

微信、Web 和桌面共用 `main.lua`、`game.lua`、`client/` 和 `shared/`。微信通过 WXWebAssembly 运行单线程 Lua，复用 Web Canvas 的批处理桥、蛇身绘制、sproto 和 soluna-net。微信宿主负责画布、触摸、安全区、声音、昵称输入、本机存储和二进制套接字。各平台本机凭据独立。小游戏更新下载完成后在大厅应用。

Linux 下准备 Emscripten 4.0.17、Git、Python 3、Node 22、Lua 5.4 和 LPeg。先初始化[联机依赖](online.md#本地启动)。指定本地 Soluna fork 时在引擎仓库运行 `git submodule update --init 3rd/lua`。在游戏仓库运行以下命令，使用空的输出目录。

```bash
export ENGINE="$(cd ../soluna-wechat && pwd)"
export RUNNER_TEMP="$PWD/dist"
export SNAKE_WS=wss://snake.hanxi.cc/ws/v2
mkdir -p "$RUNNER_TEMP"
bash tools/wechat.sh
node tests/wechat.cjs "$RUNNER_TEMP/wechat" online
```

不设 `ENGINE` 时会按 Web 构建的版本拉取依赖。若所用引擎尚无微信目标，构建脚本使用仓库内同步的 `wechat/compile.sh`、`host.js` 和 `socket.js`。不设 `SNAKE_WS` 时只打包单机，测试时省略 `online`。Nightly 读取同名仓库变量，生成 `soluna-snake-wechat.zip`。测试用 Node 模拟微信 API 并运行编译后的 WASM，联机测试只验证发包，不接入正式服务器。

## 预览和提审

1. 在微信开发者工具中以**小游戏**导入生成的 `wechat` 目录。源码目录缺少编译产物。默认配置使用 `touristappid`。用自己的小游戏 AppID 构建时设置环境变量或仓库变量 `WECHAT_APPID`。
2. 在小游戏后台配置 socket 合法域名 `wss://snake.hanxi.cc` 和 `wss://game.home.hanxi.cc:3443`。自建服务器请换成实际域名。游戏连接路径为 `/ws/v2`。网关会校验存在的 Origin 请求头，若真机返回 403，检查网关日志和来源配置。
3. 在真机检查首次登录、重启后游客身份、中文昵称、购买演示、技能乱斗、经典模式、单机练习、双指操作、切后台恢复和版本更新。游戏内蛇币购买目前是模拟功能，不接微信支付。提审前确认演示入口和说明适合发布版本。
4. 用[512 像素图标](../web/icons/512.png)准备头像。根据实际运营主体在后台完成游戏资料、资质、用户隐私和审核配置，再上传体验版并提交审核。不要在项目中保存 AppSecret 或上传密钥。
