# Windows 完整包启动环境

- 双击 `启动游戏.cmd`。启动器先使用 OpenGL 3 兼容渲染，进程提前退出时自动尝试 ANGLE/Direct3D 11。
- 成功的渲染模式写入 `%LOCALAPPDATA%\zj-vs-dd\renderer.txt`，后续启动优先使用该模式。
- 引擎、标准输出和错误输出写入 `%LOCALAPPDATA%\zj-vs-dd\logs`。
- `启动故障诊断.cmd` 生成系统、显卡、文件哈希、杀毒软件和最近启动日志报告。
- 支持 Windows 10/11 64 位。程序不直接依赖 VC++ 2015-2022 运行库，缺失 OpenGL 3.3 的旧显卡由 ANGLE 路径处理。
- 自动更新器识别包内 `启动游戏.cmd` 后，会通过启动器重新进入游戏，保留兼容模式选择。
