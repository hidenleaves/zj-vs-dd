# 客栈惊梦音源登记

原创制作人 Codex，按本项目任务创作。全部位于 assets/inn/audio/。制作源为本机 artifacts/battleV2/score_v2.py 及同目录 air_v2.py，固定随机种子 801。音符序列、琴弦非谐振、气鸣滑音、钟鼓瞬态、带通噪声和延迟混响均由数学合成，无外部采样、音乐引用、语音克隆或生成服务。无外部下载链接，无第三方音源署名、修改或商业使用附加条件。NumPy、SciPy 和 FFmpeg 仅用于离线生成与编码，不随游戏分发。现有格斗音轨与角色配音属于既有资产，授权须另行审查。

|文件|用途|
|---|---|
|song_dream.ogg、song_inn.ogg|残梦及屋顶、客房及大厅|
|song_river.ogg、song_ruin.ogg|小镇与竹径、寺院与主殿|
|song_hidden.ogg、song_end.ogg|灵兽与密室、落幕|
|song_fight.ogg、song_boss.ogg、song_phase.ogg|普通战斗、血月首领、二阶段 156 拍变奏|
|air_wind.ogg、air_inn.ogg|山风、客栈低语与木响|
|air_brook.ogg、air_woods.ogg|水流与远鸟、竹林风声及近鸟|
|air_vault.ogg、air_night.ogg|机械脉冲、夜虫|
|wood.wav、stone.wav、grass.wav、jump.wav|分地表脚步和跃起|
|open.wav、close.wav、move.wav、ok.wav、save.wav、speech.wav|界面开关、移动、确认、存档、对话轻响|
|door.wav、pick.wav、box.wav、use.wav|木门、拾取、宝箱、药品|
|art.wav、quest.wav、secret.wav、bell.wav、moon.wav|武学、任务、密室、古钟、血月|

合计 34 文件，3,323,352 字节，24 kHz 单声道。九段音乐和六段底噪使用 Ogg Vorbis，短音使用 PCM16。双播放器交叉过渡，八个短声道限流。六总线在冒险退出后还原，冒险独立音量配置存储于 user://inn_mix.cfg。Godot 4.8 Dummy 驱动实际依次调用十三个播放状态、全部短音，播放计时正常推进，旧播放器停播，退出总线数量恢复。此验证不代替真人试听或浏览器实测。

V2 逐项分段抽听了初版 32 个、修订版 34 个音源，未逐曲完整听完。原有音乐使用相同音色与时值，改为随场景变化的拨弦位置、泛音衰减、吹管倚音、呼吸及鼓组加花，以环形卷积保留跨循环的尾韵。九首音乐统一均方根幅度约 0.18，播放轨再按探索或战斗设置增益，1.05 秒等功率过渡。单独回听 15 段循环边界，将环境声两端的淡出淡入改成一秒交叠，消除接缝处的间断。降低鸟声和尖锐虫声，分别增加溪水气泡和竹林摩擦，缩短交互尾音。使用 Dummy 驱动验证节点释放后保留 0.45 秒供混音缓冲排空。

悬月台登场沿用项目 assets/audio/combat/voices/xuanyi.wav，语音总线按原音高播放。未生成新的人声，也未扩大已有录音的授权范围。
