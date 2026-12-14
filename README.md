# zj vs dd

原创像素风 2D 横版动作对战游戏，参考《死神vs火影》的快节奏攻防体验，正式发布前需逐项确认第三方素材授权。

## 玩家下载

请下载 Release 中 Assets 下的 **`zj-vs-dd-0.7.0-win64.zip`**。不要下载 GitHub 自动生成的 **Source code (zip)** 或 **Source code (tar.gz)**，源码包不包含游戏运行文件。

- [Windows 完整包](https://github.com/hidenleaves/zj-vs-dd/releases/download/client-latest/zj-vs-dd-0.7.0-win64.zip)
- [发布页](https://github.com/hidenleaves/zj-vs-dd/releases/tag/client-latest)

解压后双击 `启动游戏.cmd`。在源码目录直接运行时，根目录的 `启动游戏.cmd`、`启动预览.cmd` 和 `启动双人.cmd` 会优先查找本机 Godot 4.8 stable，从源码直接启动；只有找不到开发引擎时才下载并解压已发布的完整包。可用 `GODOT_BIN` 指定其他安装位置。

## 0.7.0 · 猫耳锁链开场与原声倒数

本地对战开场改为青橙双色像素锁链与猫耳电子锁。三档人声使用用户指定的 `three.wav`、`two.wav`、`one.wav` 原文件，分别在第 25、85、145 个逻辑帧响起；播放器仅调节响度来平衡三档，不改写 WAV。锁屏显示 `FIGHT` 时锁梁单侧弹开，链条退出后战斗模拟与 BGM 才开始。详见 [战斗 BGM 与倒计时](docs/战斗BGM与倒计时.md) 与 [开场素材记录](assets/arena/intro_sources.json)。

源码目录的三个启动入口统一改为优先使用本机 Godot 4.8 stable，避免本地测试反复下载完整包。已安装完整包或 `versus.exe` 的目录仍优先直接启动游戏。大师 AI 沿用 0.6.0，没有改动战斗数值或联机协议。

## 冒险模式首章 · 霓虹灵潮（开发中，尚未发布）

主菜单“冒险模式”现已接入第一章五张不同地图。选择五名角色之一连续挑战；生命跨战斗保留，每次胜利三选一回血、伤害或开局能量强化，最终挑战专家 ZJ。五张背景由云端生图工作流精修，屋脊、月台、瀑布石柱与天穹廊桥接入可跳跃落地的单面平台；每关有独立器乐循环和豆包语音合成 2.0 旁白。战败或通关结算历史最佳，胜利进度自动保存。规则、平台与音乐清单见 [冒险模式](docs/冒险模式.md)。

## 普通对战选图（本地开发版，尚未发布）

单人、本地双人、直连和房间服现在都能在开战前选择地图，共六张：霓虹天台、灵脉街口、残像回廊、月下楼台、灵瀑祭坛、天穹终端。单人和本地双人在选角页右上角循环切换；联网在房间内由 P1 / 房主用地图条左右切换，P2 同步看到结果并准备。五张主题地图会启用对应背景中的屋檐、月脊、石柱和廊桥，霓虹天台与回廊保留平地。直连两端和房间服使用同一张平台表，再战保留地图。

联机开局现在也会播放完整像素锁链开场和 `3-2-1-FIGHT` 倒计时。前端与房间服都以 245 个共同提交帧推进倒计时，双方画面同步，期间输入保持中立，解锁后才开始战斗。冒险和普通选图中，角色站在建筑上移动时会正确播放跑动帧，只有真正离地时才切换到跳跃帧。

直连协议已升级到 18，房间服协议升级到 15，旧服务端需要同步更新后再开放房间。

## 0.6.0 · 会预判与惩罚的大师

同帧互击先记录双方命中，再判定霸体。双方同时发动大招时只播放一次提示音，双方按正常速度出招。大招被打断会取消特写。KO 慢放期间停止伤害结算，双方倒地时间不同也会等到所有败者落地。详见 [战斗架构](docs/战斗架构.md)。

本地和联机均可选择砚秋。普攻三段 5 + 7 + 12，第二段命中后可消耗 50 能量接回锋。远攻留下墨影，持续和冷却均为 180 个逻辑帧（正常速度 3 秒）。墨影第 30 帧横扫，地面自由状态再按一次远攻可换位，残影在原身位置追加一次横扫。提前换位会立即首扫，两次至少间隔 8 帧。受击会打断墨影。绕后仍可双向防御墨影。大招首击命中才会追击。命中按角色区分轻重音色，格挡和精准格挡有独立提示。0.6.0 发布时的协议为直连 16、房间服 13；当前本地开发版已升级为直连 18、房间服 15。

大招开始时会在屏幕右下角显示角色奥义立绘。玄铃、ZJ、拳术师和砚秋使用本轮原创立绘，双方同时开大时并排显示。鸣人位置保留给用户提供的原图，目前不展示临时 Anime 角色立绘。

Windows 完整包优先使用 `启动游戏.cmd`。启动器会尝试 OpenGL，失败后自动切换 ANGLE/Direct3D 11，并保存本机成功模式。自动更新重启也会经过同一启动器。环境诊断与日志写入 `%LOCALAPPDATA%\zj-vs-dd`。详见 [Windows 启动兼容](docs/Windows启动兼容.md)。

单人模式新增简单、普通、困难、专家、大师五档电脑。每档使用独立延迟感知、效用评分、短期意图、概率失误和角色连招策略，可从主菜单右上角 `AI 难度` 调整并保存。镜像和不同角色各完成 10,000 局结果，详见 [人机难度](docs/人机难度.md)。

大师档会向前推演已经出现的招式起手，识别命中、格挡和挥空后的具体收招，并按对手角色与距离段统计玩家习惯。五名角色拥有独立战术：ZJ 均衡、拳术师贴身压制、玄铃中距离召唤、鸣人远近切换、砚秋墨影控场。

砚秋空挥普攻可以在合法窗口继续连接 1→2→3，即使没有命中对象也能完成连段。

锁链开场、猫耳电子锁、原声 `3/2/1` 与解锁后进入战斗 BGM 见上方 0.7.0 说明。

## 联网模式

主菜单第三项进入联网，页面顶部可切换两种方式。

- **大厅（专用服务器）**：一台闲置电脑运行无头服务端；玩家填写服务器地址后创建六位房间号，朋友按房间号加入或随机匹配。选角、选图、准备、再战都在房间内完成，房主不需要一直开着游戏。
- **直连**：房主即 P1，把本机 IP 和 UDP 端口（默认 24760）告诉对手，对手输入地址后加入。房间内由 P1 使用地图条切换本局地图。

两边都使用各自的 P1 键位，R 申请再战，Esc 离开。详见 [联机说明](docs/联机说明.md)。

## 专用服务器

服务端是同一个 Godot 工程的无头模式，不渲染画面，但按 60Hz 运行战斗模拟并提交双方输入：

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . -- --server --port 24760 --panel 8080
```

服务端默认绑定 `::`（IPv4/IPv6 双栈），同一局域网填 `lan=` 地址，跨网络可填启动日志里的 `ipv6=` 地址（防火墙与路由器需放行 UDP 24760）。浏览器打开 `http://127.0.0.1:8080/` 可查看在线人数、房间、RTT、运行时长和帧耗时。默认只监听本机；`--panel-bind 0.0.0.0` 才允许局域网查看。架构、协议、房间生命周期和已知限制见 [服务器架构](docs/服务器架构.md)。

闲置 Windows 电脑的部署包（含首次导入、循环重启、登录自启）由 `tools/build_server_package.ps1` 生成，使用说明见 [server/README.md](server/README.md)。

联网客户端进入大厅时会检查 GitHub Release 版本。发现新版后自动下载并校验 `versus.pck`，退出游戏后替换旧文件并重新启动。源码编辑器环境只显示版本提示。

## 当前状态

在选角页点击任一侧的 ZJ、拳术师、玄铃或鸣人头像。玄铃使用独立四段普攻，直拳、上勾拳后撤、通灵击飞、索敌飞踢。地面远攻 P1 按 U、P2 按单引号、手柄按 Y。详见 [操作和招式](docs/玄铃连击.md)。开始对战按钮聚焦时，A / D 切换 P1，左右方向键切换 P2 或电脑，回车开战。双方可以选同一角色。详见 [动画资源](assets/characters/xuanling/README.md) 与 [阶段验证](docs/阶段验证.md)。

双击 **启动预览.cmd** 打开主菜单，选择单人挑战电脑或本地双人。点击选角卡可切换机体，允许镜像对战。**启动双人.cmd** 直接开始 ZJ 对拳术师。

| 玩家 | 移动 | 跳跃 | 冲刺 | 普攻 | 防御 | 技能 |
|---|---|---|---|---|---|---|
| P1 | A / D | W | F | J | K | L |
| P2 | ← / → | ↑ | / | , | . | ; |

ZJ 起手快，普攻接触后可连按三段。拳术师有四段普攻，玄铃可召唤幽灵狼，鸣人可使用螺旋丸、螺旋手里剑和飞镖远攻。地面远攻 P1 按 U、P2 按单引号、手柄按 Y。技能消耗 50，满 100 时按住防御再按技能释放二段大招。鸣人的三段普攻已合并重复停顿帧、采用更紧凑的中间节奏，并加入承伤霸体，连段不会因受击中断。普通防御承受该次伤害的 10%，在对手命中瞬间按下防御可在 6 个战斗帧内完美格挡并免伤。玄铃、拳术师与鸣人使用各自角色动画，不再叠加旧机器人的通用护盾弧线。

非蓄力大招会播放提示音，并在释放前平移并放大战场镜头，将施法者放到画面中心用时停展示蓄力动作。HP 归零后不会立刻冻结，战斗模拟改为三分之一速度继续推进击退、浮空、落地与倒地姿势，对手真正倒地后才显示胜负并播放 KO 音效。数值为试调值。

Tab 键位帮助，Esc 暂停，R 重开，F1 判定框，F2 低特效。默认手柄 1 控制 P1，手柄 2 控制 P2。键位在主菜单调整。F8 开发者模式中修改任一数值会自动启用自定义参数，按「保存并应用」后下一局生效。

详见 [阶段验证](docs/阶段验证.md)。

## 步骤1独立预览

已建立 **Godot 4.8 stable + GDScript** 基础工程，并在 Windows / GTX 1080 Ti 上启动窗口和验证交互。

旧版 scenes/main.tscn 单独运行时的内容：
- 640×360 逻辑画布、默认 1280×720 窗口，整数缩放、最近邻过滤、Compatibility 渲染。
- 60Hz 逻辑 tick 计数；不是完整战斗模拟。
- 两个不同配色的**静态占位角色**，共用可替换的 `SpriteFrames` 入口。
- 两种 MIT 像素特效的播放、切换、自动预览与重置。

旧预览只用于素材检查。

![基础工程实机截图](docs/screenshots/foundation.png)

## 运行

在本机双击根目录 **`启动预览.cmd`**。

默认查找 `C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe`。其他电脑请安装官方 Godot **4.8 stable**，设置 `GODOT_BIN` 到自己的可执行文件，或使用：

```powershell
& .\tools\start.ps1 -GodotBin '你的Godot可执行文件路径'
# 打开编辑器：增加 -Editor
```

首次运行会导入素材并创建 `.godot/` 缓存，不需要 Node、ComfyUI、GAM 或视频模型。Godot 二进制不随仓库提交；`tools/build_server_package.ps1` 生成部署包时会复制本机 Godot 可执行文件（MIT）及其许可。

以下按键仅适用于旧预览。

| 操作 | 功能 |
|---|---|
| 播放按钮 / Space | 播放当前特效 |
| 切换按钮 / V | 切换并播放另一种特效 |
| 重置按钮 / R | 重置预览计数、特效选择与 tick |
| 自动开关 | 开关定时预览，不代表战斗逻辑 |
| Esc | 退出窗口 |

## 工程结构

```text
project.godot             引擎、主场景、60Hz、渲染、输入与联机自动加载
.godot-version            锁定 4.8.stable
scenes/                   主菜单、选角、联机大厅、对战、服务端空场景
scripts/                  界面、战斗、表现与联机脚本
scripts/net/              共享协议、房间注册表、无头服务端、管理面板
assets/characters/        角色图集及 SpriteFrames
assets/vfx/               特效图集及 SpriteFrames
assets/manifest.json      资产来源、固定提交、许可、哈希和检查记录
third_party/              第三方原始许可与声明
tests/                    规则、界面、联机与服务端检查
server/                   闲置电脑部署脚本与说明
tools/                    启动、资产检查、服务端打包工具
docs/                     验收记录、联机说明、服务器架构与截图
```

## 素材与后续替换

角色来自 Kenney / Godot 官方示例（CC0）；玄铃招式使用 PixelFX 离线序列，另有两套特效来自 Anormal VFX Pix（MIT），保留其 PixelFX / Sprite Fusion 上游声明。未导入 PixelFX 的非 MIT 字体，未执行这些素材仓库的脚本。详见 [第三方说明](THIRD_PARTY_NOTICES.md)。

原创角色玄铃已作为 ZJ 的可选外观接入。替换角色的 `SpriteFrames` 与锚点/缩放，不把未来的招式判定写进图片播放脚本。当前占位素材不代表最终画风或角色设计。

## 验证

Godot 命令示例（`$env:GODOT_BIN` 设为 4.8 stable 可执行文件）：

```powershell
& $env:GODOT_BIN --headless --path . --editor --import
& $env:GODOT_BIN --headless --path . --script res://tests/test_foundation.gd
& $env:GODOT_BIN --headless --path . --script res://tests/test_duel.gd
& $env:GODOT_BIN --headless --path . --script res://tests/test_hud.gd
& $env:GODOT_BIN --headless --path . --script res://tests/test_menu.gd
& $env:GODOT_BIN --headless --path . --script res://tests/test_online_ui.gd
& $env:GODOT_BIN --headless --path . --script res://tests/test_room_logic.gd
# 真实无头服务端 + 两个无头客户端，退出码 0 且打印 SERVER_TEST_OK
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_server_test.ps1
# 验证测试器确实失败：此命令应返回退出码1
& $env:GODOT_BIN --headless --path . --script res://tests/test_foundation.gd -- --force-failure
```

可选 Python 工具使用 Python 3.10+ 与 Pillow（见 `tools/requirements.txt`）；游戏运行不需要 Python。将 `python` 换为自己的 Python 解释器：

```powershell
python -I tools/verify_assets.py
# Windows 实机交互与截图：传普通GUI .exe，不要传 _console.exe 包装器
python -I tools/verify_window.py --godot '你的Godot_v4.8-stable_win64.exe路径'
```

已通过 194 项基础检查及实际窗口按钮/快捷键验证，具体范围和局限见 [步骤1验收](docs/步骤1验收.md)。Godot 的退出码不能替代日志检查，出现 `SCRIPT ERROR` 或 `ERROR:` 仍须视为失败。

## 开发基线

后续先阅读 [开发准则](开发准则.md) 和 [CLAUDE 开发约定](CLAUDE.md)。本地双人与单人对战、联网大厅与直连均已可运行；专用服务器已在本机以无头三进程验证，真实两台设备与跨网络环境仍待验证。

- 不提交密钥、账号配置、模型权重、本地缓存或构建输出。
- 正式游戏所需的合法 PNG、音效等可以纳入版本管理；来源和许可必须可追溯。
- GitHub 仓库：https://github.com/hidenleaves/zj-vs-dd 。
