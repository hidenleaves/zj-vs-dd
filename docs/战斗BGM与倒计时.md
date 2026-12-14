# 战斗 BGM 与像素锁链倒计时

## 出场倒计时

单人、同屏、直连和房间服都会在进入 Arena 后播放 245 帧的出场画面：

- 像素闸门从上下闭合，两条粗链扣住猫耳电子锁。左链使用 P1 的薄荷青，右链使用 P2 的橙色。
- 中央使用 5×7 像素字体显示 `3`、`2`、`1`，每个数字约一秒，并在第 25、85、145 逻辑帧分别播放对应人声。
- 锁体两侧的指示灯随数字逐格熄灭。数字切换时链环上的高光向中央移动，锁体轻微回弹。
- 第 205 帧显示 `FIGHT`，锁梁右侧弹开，链条从两侧退出。第 245 帧开场结束，战斗模拟与音乐开始。
- 联机客户端载入后先停在锁定的第 0 帧，双方都就绪并收到 `go` 后，按共同提交的网络帧推进同一套锁链动画。直连与房间服的 `COUNT_IN` 均为 245，和 `BattleIntro.TOTAL_FRAMES` 一致。前 245 帧输入强制中立且不推进战斗模拟，`3`、`2`、`1` 人声与 `FIGHT` 解锁画面因此在两端保持同步，随后才消费第一帧实时输入并进入 BGM。

实现位于 `scripts/presentation/battle_intro.gd`，由 `scripts/arena.gd` 控制生命周期。关闭震屏会停用锁体抖动与数字缩放，关闭闪烁会停用动态星光，低特效模式同时停用这两组效果。

锁体、锁梁和双行锁链图集均使用最近邻采样。原始图由内置图像生成工具生成，经过切片、透明度清理和像素调色。尺寸、锚点、提示词与文件校验值见 [开场素材记录](../assets/arena/intro_sources.json)。

## 倒计时人声

- 文件：`assets/audio/combat/count_3.wav`、`count_2.wav`、`count_1.wav`，分别由用户指定的试听目录中 `three.wav`、`two.wav`、`one.wav` 原样替换。
- 三个独立 `AudioStreamPlayer` 路由到 `SFX` 总线。播放增益分别为 -7.5、-4、-4 dB，用来平衡原版 `three.wav` 比其他两档高约 3.5 dB 的响度。增益只作用于播放器，不改写 WAV。
- `BattleIntro.countdown_changed` 只在数字进入对应区间时各发一次信号，Arena 根据 `"3"`、`"2"`、`"1"` 播放对应音轨。
- 三档都是原始 24 kHz、单声道、16-bit PCM，时长约 0.609、0.527、0.499 秒。Godot 使用无损 PCM 导入，未裁剪、变调、加混响或做归一化。
- 来源路径、源文件与工程文件的 SHA-256、时长、增益和导入方式见 [倒计时素材记录](../assets/audio/combat/count_voices_sources.json)。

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
