# 第三方素材与许可

本页记录项目素材的上游来源、使用范围和分发注意事项。`tools/build_server_package.ps1` 生成的 Windows 部署包会附带未修改的官方 Godot 4.8 stable 可执行文件及其 MIT 许可（见第 4 节）。以下内容是来源记录，不是执行第三方代码或发布其他资产的授权。

## 1. Anormal VFX Pix — MIT

- 来源：<https://github.com/AlanUncommon/anormal-vfx-pix>
- 固定提交：`6ad3f58496fb6773433fb064c257a8c3a9756dbf`
- Copyright (c) 2026 anormalmath。
- 原始许可：[LICENSE](third_party/anormal/LICENSE)。
- 原始上游声明：[NOTICE.md](third_party/anormal/NOTICE.md)。
- 使用文件：原仓库 `docs/assets/dimensional_slash.gif` 与 `docs/assets/black_hole.gif`，转换为本仓库 `assets/vfx/*_sheet.png`。
- 转换：将透明 GIF 拆成 PNG 图集；去除精确4倍像素放大；保留每帧40ms的原始时序，不使用尾部空白格。次元斩35帧，黑洞46帧，每帧128×128。
- 使用范围：用于预览与原型对战中的命中火花、通灵法阵，伤害判定由战斗逻辑另行计算。

上游声明包含 PixelFX / Sprite Fusion 的 MIT 版权与许可（Patch、Hugo Duprez）。已随素材保留。分发时不要删掉这些许可文件。

## 2. Kenney Abstract Platformer — CC0 1.0

- 作者与来源：Kenney，Abstract Platformer（2016）。
- 取自 Godot 官方示例仓库固定提交 `64e8cd6dd1495acf1dfa1461d632b9b18abeab0e`。
- 原图：<https://github.com/godotengine/godot-demo-projects/blob/64e8cd6dd1495acf1dfa1461d632b9b18abeab0e/2d/dodge_the_creeps/art/playerGrey_walk1.png>。
- 原仓库对图片的 CC0 声明：[SOURCE-README.md](third_party/kenney/SOURCE-README.md) 的 License 章节。
- CC0 文本：<https://creativecommons.org/publicdomain/zero/1.0/>。
- 本仓库改动：108×135 最近邻缩小为24×30，运行时使用不同颜色与镜像显示。
- 注意：这是单帧静态占位，不是战斗角色动作集；未复制示例的音频或字体，不能把示例全部内容都视为CC0。
- 原示例代码 MIT 文本另存 [DEMO-CODE-LICENSE](third_party/kenney/DEMO-CODE-LICENSE)，这里只保留来源上下文，不表示角色图片受该代码许可替代。

## 3. PixelFX 战斗特效

- 来源：<https://github.com/patch-gg/pixelfx>。
- 核查提交：`5294518ce7c72e48b6100a744596e0acf57f2826`。
- 其代码/效果许可为 MIT，但 `gallery/fonts/PatchPixel-Regular.woff2` 属单独版权，不在 MIT 范围。
- 玄铃使用 lightning-strike、portal、rune-circle、uppercut、thrust、fire/fire-breath、hit-spark 的离线渲染帧。保留 third_party/pixelfx/LICENSE 和 NOTICE.md。未使用 PatchPixel 字体。
- UI 使用 Windows 系统字体查询，不在仓库中打包 Microsoft 或 PatchPixel 字体。

所有实际纳入资产的文件哈希、图集切分、帧数、来源链接和检查记录见 [assets/manifest.json](assets/manifest.json)。

## Arena

assets/arena/*.webp — Godot Engine contributors, MIT. [Godot 2D Platformer](https://github.com/godotengine/godot-demo-projects/tree/64e8cd6dd1495acf1dfa1461d632b9b18abeab0e/2d/platformer). See third_party/godot-demo/LICENSE.md and assets/manifest.json.

## Fray debug icon

assets/arena/hitbox_2d.svg — Copyright (c) 2022 Pyxus, MIT.
[Original](https://github.com/Pyxus/fray/blob/ab186b335f1fc42837092d16971dca8f4e580b18/assets/icons/hitbox_2d.svg) · [license](third_party/fray/LICENSE).

## 4. Godot Engine — 部署包附带

- `tools/build_server_package.ps1` 生成的 Windows 服务端部署包附带官方 Godot 4.8 stable `Godot_v4.8-stable_win64_console.exe`，未修改。仓库不提交该二进制。
- Godot Engine，MIT License。Copyright (c) 2014-present Godot Engine contributors；Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur。
- 官方来源：<https://godotengine.org/>，发布页 <https://github.com/godotengine/godot/releases/tag/4.8-stable>。
- 打包时把许可文本放在 `Godot/LICENSE.txt`，并在部署包 README 中说明其来源与许可。
- 对战私测包由 `packaging/windows/duel_preview.py` 构建，附带同一官方版本的 Windows 主程序与控制台程序，分别更名为 `versus.exe` 和 `versus_console.exe`。网页私测包使用官方 Web 导出模板。两包根目录均有 `GODOT-LICENSE.txt`。
- 许可全文：<https://github.com/godotengine/godot/blob/4.8-stable/LICENSE.txt>。

## 普通鸣人及技能素材

角色动作、技能图和 `DefineSprite_305` 飞镖帧来自用户提供的本地素材包，来源与帧号见 [素材说明](assets/characters/naruto/README.md)。未核实公开再分发许可，项目代码许可不涵盖这些素材。

## 系统与战斗音效

战斗命中、大招提示、开战和 KO 音效来自用户提供的本地音频包，文件映射见 [音效说明](assets/audio/README.md)。未核实公开再分发许可，项目代码许可不涵盖这些音频。

## 生成音乐与倒计时音效

- 战斗 BGM 由本地 GAM Stable Audio 3 Medium 工作流生成，固定任务、seed、提示词、哈希和响度记录见 [battle_bgm_sources.json](assets/audio/music/battle_bgm_sources.json)。
- 倒计时 `3`、`2`、`1` 由用户在 2026-12-14 从本机 BVN 全部音频试听目录指定。工程保存的是原版 Mono 16-bit PCM WAV，没有改写音频内容；设备响度平衡与哈希见 [count_voices_sources.json](assets/audio/combat/count_voices_sources.json)。该目录的来源和许可说明来自用户提供的参考包，公开再分发许可仍须单独核实。
- 用户此前明确授权将审阅后的角色、音效、BGM 和倒计时人声随客户端发布；项目代码许可不替代这些素材各自的来源记录。

## 浮生劫卷一手书

冒险标题、署名、送信簿及账页使用 Ma Shan Zheng 的字形子集 Fusheng Brush。Copyright 2018 The Ma Shan Zheng Project Authors。原件来自 [Google Fonts 固定提交](https://github.com/google/fonts/tree/406197b91ff39a93061c2c2eeaee67ddf2ae1f0d/ofl/mashanzheng)。加工脚本为 `tools/inn/lettering.py`。子集保留 [SIL Open Font License 1.1](https://raw.githubusercontent.com/google/fonts/406197b91ff39a93061c2c2eeaee67ddf2ae1f0d/ofl/mashanzheng/OFL.txt)，字体内部和源码 `assets/inn/letters/OFL-Brush.txt` 都有许可全文。网页发布包根目录的 `OFL-Brush.txt` 与正文用的 `OFL.txt` 一并保留。

## 灵契对决 · 六境连战与对战表现

六境连战的场景、立绘、徽章、街市物件、信使、场地立柱、机械外甲、蓄力特效和决胜字标由本轮使用 OpenAI ImageGen 制作。教程立绘与天台远景参照项目已有设定。五段新声音由 `tools/review/six_music.py` 合成。选图缩略图取自运行中的场地，保留原场地的来源与许可要求。详见源码中的[制作记录](docs/对战素材.md)与[文件清单](assets/duel_manifest.json)。本地试玩没有改变既有素材的授权范围。

## 青崖终结奥义《孤剑·无归》

握剑、抬眸画面、对白和部分音效取自用户提供的《青崖剑使终结奥义动画制作.mp4》，原片标有豆包 AI 生成。项目使用 OpenAI ImageGen 分层画稿合成剑刃倒影和墨痕。原始视频未收入仓库。项目代码许可不涵盖外部素材。来源、使用范围与校验值见[终结片清单](assets/characters/qingya/finish/manifest.json)。

### 对战展示立绘
assets/ui/headshots 下的 zj、boxer、xuanling、yanqiu、xuanyi、qingya 六张 PNG 由 OpenAI ImageGen 依据项目现有角色图重绘，按角色拆分导出。原设计权属沿用项目原有记录。鸣人素材未重绘。

### 砚秋终结短片《眸中千里》
原片由用户提供，文件名为《青崖剑使终结奥义动画制作.mp4》，实际内容为砚秋的瞳孔山水及瀑布，原片标有豆包 AI 生成。保留来源标识，调整影调、收尾和音量，两秒版保留用户提供的《砚秋水墨锦鲤山水画卷.mp3》中的“天地为画”原声。资源位于 assets/characters/yanqiu/finish。原素材权利归相应权利人。

### 三人接力选角舞台
assets/ui/select_fx/cards/ 中的卷轴底图由 OpenAI ImageGen 生成，六张角色半身像由同一工具参考项目现有角色头像重绘并拆分导出。其他角色图、地图预览、对决标志及确认音沿用项目已有资源与来源记录。

## 对战倒计时英文播报

Kenney, [Voiceover Pack (Fighter)](https://kenney.nl/assets/voiceover-pack-fighter)，[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。从 [CC0 Sounds 镜像](https://cc0-sounds.exi.software/download/kenney_voiceoverfighter/) 取得 Audio/3.ogg、2.ogg、1.ogg。裁剪、降调、均衡、动态处理并加入自制低频冲击，输出为 assets/audio/combat/count_3.wav、count_2.wav、count_1.wav。
