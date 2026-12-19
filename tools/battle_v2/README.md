# 战斗 V2 复测

在项目根目录执行。Godot 4.8，Python 3.12，只有动图导出依赖 Pillow。脚本将结果放在 artifacts/battleV2，先放入空白 .gdignore 防止编辑器导入录制文件。选择没有启用本地自定义调校的用户目录进行录制。旧版在独立的 bdbe145 检出中复制 benchmark_v2.gd 和 render_battle_v2.gd，不复制新战斗代码。

    python tools/battle_v2/run.py GODOT final 200 all 0
    python tools/battle_v2/run.py GODOT extra 800 0,6,7,14 200
    python tools/battle_v2/run.py GODOT extraB 800 5,9,13,20 200
    python tools/battle_v2/run.py GODOT hell 24 all 0 hell
    python tools/battle_v2/stats.py final
    python tools/battle_v2/suite.py GODOT
    GODOT --headless -s tests/test_battle_v2.gd -- artifacts/battleV2/probes.json
    GODOT --resolution 640x360 --disable-vsync --audio-driver Dummy -s tests/render_battle_v2.gd -- ABSOLUTE_CAPTURE_DIR

GODOT 使用引擎可执行文件路径。录制输出目录分别为 old、after、clean，重定向标准输出到同级同名 .log，clean 命令末尾追加 clean 参数。gallery.py 的参数为报告目录。report.py 同样传入报告目录，需先把 raw.zip 展开在 artifacts/battleV2，包含历史各轮数据。若跨系统重放，按分片文件名、角色和编号对齐。先前的赛果不可覆盖作新一轮记录。

原始 JSONL 每行依次为局号、组号、反应延迟、地图、初距、种子、总帧、逻辑帧、胜者、左血、右血、两侧指标。主实验角色顺序沿用 roster.gd。配对按 0 到 6 的两两组合词典序从零编号。种子取 721000 + 小槽位 × 100000 + 大槽位 × 10000 + floor(局号/2) × 43，各控制器追加自身槽位 × 7。同组交换席位，镜像相关样本不能视作独立玩家。

旧版回滚分支 rollback/pre-battle-v2。建议使用 git worktree add --detach ../zj-baseline bdbe145 检查旧版本，保留当前工作区。联机需同版本。没有部署步骤。
