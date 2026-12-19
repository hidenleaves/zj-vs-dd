# 客栈惊梦音源登记

原创制作人 Codex，按本项目任务创作。全部位于 assets/inn/audio/。制作源为本机 artifacts/battleV2/score.py，固定随机种子 801。音符序列、琴弦非谐振、气鸣滑音、钟鼓瞬态、带通噪声和延迟混响均由数学合成，无外部采样、音乐引用、语音克隆或生成服务。无外部下载链接，无第三方音源署名、修改或商业使用附加条件。NumPy、SciPy 和 FFmpeg 仅用于离线生成与编码，不随游戏分发。现有格斗音轨与角色配音属于既有资产，授权须另行审查。

|文件|用途|
|---|---|
|song_dream.ogg、song_inn.ogg|残梦及屋顶、客房及大厅|
|song_river.ogg、song_ruin.ogg|小镇与竹径、寺院与主殿|
|song_hidden.ogg、song_end.ogg|灵兽与密室、落幕|
|song_fight.ogg、song_boss.ogg|普通战斗、血月首领|
|air_wind.ogg、air_inn.ogg|山风、客栈低语与木响|
|air_brook.ogg、air_woods.ogg|水流与远鸟、竹林风声及近鸟|
|air_vault.ogg、air_night.ogg|机械脉冲、夜虫|
|wood.wav、stone.wav、grass.wav、jump.wav|分地表脚步和跃起|
|open.wav、close.wav、move.wav、ok.wav、save.wav|界面开关、移动、确认、存档|
|door.wav、pick.wav、box.wav、use.wav|木门、拾取、宝箱、药品|
|art.wav、quest.wav、secret.wav、bell.wav、moon.wav|武学、任务、密室、古钟、血月|

合计 32 文件，2,939,687 字节，24 kHz 单声道。八段音乐和六段底噪使用 Ogg Vorbis，短音使用 PCM16。双播放器交叉过渡，八个短声道限流。六总线在冒险退出后还原，冒险独立音量配置存储于 user://inn_mix.cfg。Godot 4.8 Dummy 驱动实际依次调用十二个地点、全部短音，播放计时正常推进，旧播放器停播，退出总线数量恢复。此验证不代替真人试听或浏览器实测。
