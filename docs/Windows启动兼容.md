# Windows 完整包启动兼容

## 先确认下载的是完整包

GitHub Release 页面会同时显示完整游戏包和自动生成的源码压缩包。玩家需要下载 Assets 中的 `zj-vs-dd-*-win64.zip`。`Source code (zip)` 与 `Source code (tar.gz)` 不包含 `versus.exe` 或 `versus.pck`，不能用于直接启动游戏。

源码目录根部的 `启动游戏.cmd` 会读取当前 `project.godot` 版本，自动下载对应完整包到桌面、解压并启动。`一键下载完整包.cmd` 提供同一流程的显式入口。

## 玩家入口

- `启动游戏.cmd`：推荐入口。
- `启动双人.cmd`、`启动预览.cmd`：兼容旧说明的别名，均转发到同一个启动器。
- `启动故障诊断.cmd`：收集系统、显卡、文件、杀毒软件和最近启动日志。
- 中文 `.cmd` 只负责转发。真正的启动逻辑位于纯 ASCII 的 `launch-game.cmd` 和 `environment\Launch-Game.ps1`，避免非 UTF-8 代码页把中文批处理参数拆坏。

## 启动流程

1. 检查 `versus.exe`、`versus.pck`、64 位系统和 Windows 版本。
2. 首次优先使用 `gl_compatibility + opengl3`。
3. 进程提前退出或日志包含初始化错误时，自动改用 `opengl3_angle`，即 ANGLE 经 Direct3D 11 渲染。
4. 成功模式保存到 `%LOCALAPPDATA%\zj-vs-dd\renderer.txt`，后续优先复用。
5. 日志保存到 `%LOCALAPPDATA%\zj-vs-dd\logs`。
6. 自动更新完成后通过 `启动游戏.cmd` 重启，避免重新落入不兼容的渲染路径。

## 环境边界

- 支持 Windows 10/11 64 位。
- Windows 7/8、32 位 Windows 和缺少 Direct3D 11/OpenGL 3.3 的旧显卡无法由启动器补足驱动能力。
- Godot 4.8 可执行文件直接导入的系统 DLL 中没有 `vcruntime140.dll` 或 `msvcp140.dll`，因此完整包不强制安装 VC++ 2015-2022 运行库。
- 建议玩家安装最新显卡驱动。启动器能切换渲染后端，不能替代缺失的系统组件或显卡驱动。

## 验证

- Windows PowerShell 5.1 语法解析通过，自检可读取 Windows Build、系统位数、显卡和 `d3dcompiler_47.dll`。
- 真实 OpenGL 路径到达 `MENU_READY modes=7`，成功模式保存为 `opengl3`。
- 真实 ANGLE 路径到达 `MENU_READY modes=7`，日志识别为 `ANGLE 2.1.1 / Direct3D11`。
- 模拟 OpenGL 失败时自动切换 ANGLE，退出码为 0，模式保存为 `angle`。
- 在模拟玩家包中运行中文 `启动双人.cmd`，成功转发到兼容启动器并自动切换 ANGLE。
