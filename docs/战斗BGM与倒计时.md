# 开场人声与霓虹天台配乐

## 开场

单人、同屏、直连和房间服的正式对战使用相同的 245 帧开场。按每秒 60 帧计，场地和双方阵容先入画，开场期间只有报数和开战人声。

| 逻辑帧 | 画面与声音 |
| --- | --- |
| 25、85、145 | 依次显示「3」「2」「1」，分别播放 Three、Two、One |
| 205 | 墨字「战」出现，播放原有的 Fight |
| 245 | 开场结束，输入解锁，场地配乐和环境声渐入 |

`BattleIntro.countdown_changed` 负责三次报数，`unlocked` 通知「战」出现，`finished` 通知对局开始。直连和房间服都按共同提交帧推进。遇到跨帧提交时，经过第 205 帧只触发一次开战语音。开场输入中立，战斗模拟从开场结束后开始。重开会先停止上一局声音。训练和教学延续直接开始的流程。

数字使用 Kenney 的 [Voiceover Pack (Fighter)](https://kenney.nl/assets/voiceover-pack-fighter) 英文原音，保留降调、均衡和动态处理。三段只含人声，没有叠加低频冲击或金属敲击。每段为 0.96 秒的 48 kHz、16 位单声道 PCM，三个播放器分别走 `SFX` 总线，增益均为 −4 dB。原文件校验值、裁剪点、处理参数及成品见[倒计时素材记录](../assets/audio/combat/count_voices_sources.json)。

## 霓虹天台

《越过灯海》在 128 BPM 的四拍节奏上交替使用拨弦、管乐音色与电子低音。32 小节共 60 秒，首尾循环。延迟和混响跨过末小节回到开头。原始 WAV 为 48 kHz、16 位立体声，循环区间从采样 0 开始，到 2,880,000 之前为止。游戏通过 `Music` 总线播放。独立的风声、车流仍由 `StageAmbience` 在 `SFX` 总线按原电平播放。其他五张地图使用各自的主题音乐。

配乐只用本地合成，工程文件路径保留为 `assets/audio/music/battle_bgm_128.wav`。测量数据和成品校验值见[配乐记录](../assets/audio/music/battle_bgm_sources.json)。

## 复现与检查

在工程根目录执行。配乐脚本依赖 NumPy 和 SciPy。重建报数需要 FFmpeg 和包含 `3.ogg`、`2.ogg`、`1.ogg` 的原音目录。省略配乐的 `--out` 会写入工程，报数脚本校验原音后会更新工程文件。

```powershell
python tools/review/neon_score.py --out neon-preview.wav
python tools/review/rebuild_countdown.py path/to/Audio --ffmpeg ffmpeg
godot --headless --path . --import
godot --headless --path . --script res://tests/test_battle_intro.gd
godot --headless --path . --script res://tests/test_stage_audio.gd
godot --headless --path . --script res://tests/test_finisher_cue.gd
```
