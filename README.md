# zj vs dd

原创像素风 2D 横版动作对战游戏，参考《死神vs火影》的快节奏攻防体验，使用原创或合法授权素材。

## 联网模式

主菜单第三项进入双人直连房间。房主创建房间，将大厅显示的 IP 和 UDP 端口（默认 24760）告诉对手。对手输入同一地址和端口后加入。各自选角并准备，两边都使用各自的 P1 键位。R 申请再战，双方同意后重开，Esc 离开。详见 [联机说明](docs/联机说明.md)。

## 当前状态

在选角页点击任一侧的 ZJ、DD 或玄铃头像。玄铃使用独立四段普攻，直拳、上勾拳后撤、通灵击飞、索敌飞踢。地面远攻 P1 按 U、P2 按单引号、手柄按 Y。详见 [操作和招式](docs/玄铃连击.md)。开始对战按钮聚焦时，A / D 切换 P1，左右方向键切换 P2 或电脑，回车开战。双方可以选同一角色。详见 [动画资源](assets/characters/xuanling/README.md) 与 [阶段验证](docs/阶段验证.md)。

双击 **启动预览.cmd** 打开主菜单，选择单人挑战电脑或本地双人。点击选角卡可切换机体，允许镜像对战。**启动双人.cmd** 直接开始 ZJ 对 DD。

| 玩家 | 移动 | 跳跃 | 冲刺 | 普攻 | 防御 | 技能 |
|---|---|---|---|---|---|---|
| P1 | A / D | W | F | J | K | L |
| P2 | ← / → | ↑ | / | , | . | ; |

ZJ 起手快，普攻接触后可连按三段。DD 攻距长，技能击飞后可跳起追击一次。技能消耗 50，满 100 时按住防御再按技能打出两段大招。数值为试调值。

Tab 键位帮助，Esc 暂停，R 重开，F1 判定框，F2 低特效。默认手柄 1 控制 P1，手柄 2 控制 P2。键位在主菜单调整。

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

首次运行会导入素材并创建 `.godot/` 缓存，不需要 Node、ComfyUI、GAM 或视频模型。Godot 二进制不随仓库提交。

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
project.godot             引擎、主场景、60Hz、渲染和预览操作配置
.godot-version            锁定 4.8.stable
scenes/                   主场景、角色视觉和特效预览子场景
scripts/                  主界面和纯表现脚本（无战斗规则）
assets/characters/        静态占位图及 SpriteFrames
assets/vfx/               特效图集及 SpriteFrames
assets/manifest.json      资产来源、固定提交、许可、哈希和检查记录
third_party/              第三方原始许可与声明
tests/test_foundation.gd  基础工程行为检查
tools/                    启动、资产检查和 Windows GUI 验证工具
docs/                     验收记录和实际窗口截图
```

## 素材与后续替换

角色来自 Kenney / Godot 官方示例（CC0）；玄铃招式使用 PixelFX 离线序列，另有两套特效来自 Anormal VFX Pix（MIT），保留其 PixelFX / Sprite Fusion 上游声明。未导入 PixelFX 的非 MIT 字体，未执行这些素材仓库的脚本。详见 [第三方说明](THIRD_PARTY_NOTICES.md)。

原创角色玄铃已作为 ZJ 的可选外观接入。替换角色的 `SpriteFrames` 与锚点/缩放，不把未来的招式判定写进图片播放脚本。当前占位素材不代表最终画风或角色设计。

## 验证

Godot 命令示例（`$env:GODOT_BIN` 设为 4.8 stable 可执行文件）：

```powershell
& $env:GODOT_BIN --headless --path . --editor --import
& $env:GODOT_BIN --headless --path . --script res://tests/test_foundation.gd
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

后续先阅读 [开发准则](开发准则.md) 和 [CLAUDE 开发约定](CLAUDE.md)。本地双人和单人对战已可运行，实机手柄与双人手感待验证。

- 不提交密钥、账号配置、模型权重、本地缓存或构建输出。
- 正式游戏所需的合法 PNG、音效等可以纳入版本管理；来源和许可必须可追溯。
- GitHub 私有仓库：https://github.com/hidenleaves/zj-vs-dd 。未经确认不改为公开仓库。
