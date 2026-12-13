# 战斗 BGM 与像素锁链倒计时

## 出场倒计时

本地单人和同屏模式会在进入 Arena 后播放 245 个逻辑帧的出场画面：

- 像素铁门从上下闭合，左右链条向中央锁具汇聚。
- 中央使用 5×7 像素字体显示 `3`、`2`、`1`，每个数字约一秒，并在第 25、85、145 逻辑帧分别播放对应人声。
- 数字切换时使用像素抖动、扫描线和金属框脉冲。
- 最后显示 `FIGHT` 并解锁，随后战斗模拟才开始推进。
- 联机模式继续使用服务器同步倒计时，客户端不额外冻结战斗，避免网络帧不一致。

实现位于 `scripts/presentation/battle_intro.gd`，由 `scripts/arena.gd` 控制生命周期。低特效模式会关闭数字抖动。

## 倒计时人声

- 文件：`assets/audio/combat/count_3.wav`、`count_2.wav`、`count_1.wav`。
- 三个独立 `AudioStreamPlayer` 路由到 `SFX` 总线，播放音量暂定 -5 dB。
- `BattleIntro.countdown_changed` 只在数字进入对应区间时各发一次信号，Arena 根据 `"3"`、`"2"`、`"1"` 播放对应音轨。
- 当前音色使用 Windows `System.Speech` 的 `Microsoft Zira Desktop` 本地英文语音作为审听草稿，再经过降调、静音裁剪、短混响、金属瞬态和立体声响度整理。
- 处理后使用本地 `openai/whisper-tiny.en` 复核，`three`、`two`、`one` 三档均能从成品转写为对应英文或数字。
- 快速 GAM Stable Audio 三批共 12 个候选未能稳定说出目标单词，因此没有采用。Windows SAPI 导出语音用于公开发布前仍需单独确认再分发许可。

## 战斗 BGM

- 文件：`assets/audio/music/battle_bgm_128.wav`
- 来源：本地 GAM Stable Audio 3 Medium 工作流。
- 任务：`359ace390b46437c98067d2598d36298`
- 采用 seed：`51823`
- 时长：10 秒，循环导入。
- 估算节奏：127 BPM。
- 响度：约 -23.1 LUFS，True Peak 约 -3.6 dBFS。
- 循环边界：首尾采样差为 0。
- 音乐从 `FIGHT` 解锁时开始，通过 `Music` 总线播放。`Music` 音量设置继续由主菜单控制。

另外三版候选保留在验收附件中，方便比较。完整提示词、候选哈希和测量数据见 `assets/audio/music/battle_bgm_sources.json`。

本轮本地审阅页包含对齐实装逻辑帧的 3/2/1 人声预览与三档单独试听，发布前由用户完成听感和授权确认。
