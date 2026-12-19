# 战斗音效

以下 WAV 来自用户提供的本地素材包 `音效预览/系统与战斗音效`，未核实公开再分发许可。项目代码许可不涵盖这些音频。

| 项目文件 | 原始文件 | 用途 |
|---|---|---|
| `combat/attack_light.wav` | `Attack10.wav` | 普通命中与格挡 |
| `combat/attack_heavy.wav` | `Attack09.wav` | 高伤害命中 |
| `combat/ultimate_cue.wav` | `m魔法-爆气-重-004.wav` | 已停用的旧提示素材 |
| `combat/round_start.wav` | `fight.wav` | 进入战斗与重开 |
| `combat/ko.wav` | `ko.wav` | 胜负结算 |
| `combat/count_3.wav` | `three.wav` | 开场倒数 3 |
| `combat/count_2.wav` | `two.wav` | 开场倒数 2 |
| `combat/count_1.wav` | `one.wav` | 开场倒数 1 |

音频原文件未做内容改写。`count_3.wav`、`count_2.wav`、`count_1.wav` 由用户从项目整理目录内的 `参考资料/bvn-open-source-ref/全部音频/试听.html` 指定，与上述本地包中的同名源文件逐字节一致。三档成品哈希与播放增益见 [count_voices_sources.json](combat/count_voices_sources.json)。Godot 以无损 PCM 导入 WAV，并按 `SFX` 总线播放。
