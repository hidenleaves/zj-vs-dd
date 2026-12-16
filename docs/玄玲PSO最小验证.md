# 玄玲 AI PSO 最小验证

> 0.9.3 发布前校对：当前 schema 为 377 个参数、357 个可优化参数，`profile.reaction` 固定为 1 帧。下文除历史实测记录外，已按当前值更新；新增的冠军联赛训练见《玄玲AI联赛训练》。

本页记录玄玲单角色参数化与 PSO 最小验证链路。范围：

- 只训练玄玲一套参数，不按难度拆分；
- 玄玲反应力固定为 **1 帧（60Hz 下约 16.7ms）**，不交给 PSO 调整；
- 参数覆盖玄玲自身决策、对手招式反应、对手角色匹配、地图与平台特征；
- 对未知对手使用 `matchup.default` 和通用招式分类回退，不写死新角色 ID；
- 游戏机制数据（招式帧数、伤害、判定框、平台坐标、物理速度）不进入 PSO。

## 1. 参数注册表

唯一数据源：

- `tools/build_xuanling_schema.py`：生成参数表；
- `tools/xuanling_params_schema.json`：共 377 个参数，357 个可优化，`profile.reaction` 固定为 1；`behavior.*` 参数用于随机对手脚本而非 PSO 优化；
- `scripts/combat/ai_params.gd`：GDScript 读取 schema，合并覆盖值并做边界/窗口合法性修复；
- `tools/check_xuanling_params.py`：检查 `ai_controller.gd` 使用的参数键全部在 schema 中存在，且没有未引用参数。

参数分组：

| 分组 | 内容 |
|---|---|
| `profile` | 决策间隔、防御、连招、惩罚、失误、习惯、进攻性；`reaction` 固定 1 |
| `behavior` | 随机对手脚本专用行为参数（反应、决策间隔、防御/连招/惩罚/失误/习惯/进攻），不参与 PSO 优化 |
| `role` | 玄玲理想距离、接近/后退/冲刺/普攻/技能/远程/大招偏置 |
| `utility` | 行动评分、防御、预判、失误噪声、重复动作加成等 |
| `intent` | 各动作意图保持帧数 |
| `threat` | 对手攻击威胁强度估计 |
| `vulnerable` | 对手硬直/倒地/收招破绽估计 |
| `master` | 大师模式起手预测、防御/跳跃概率、收招惩罚窗口与评分 |
| `habit` | 对手习惯学习、距离分桶、动作先验、EMA |
| `xuanling` | 玄玲技能距离、远程波窗口、狼在场倾向、move3 连段权重 |
| `reaction` | 9 类攻击（melee/rush/pierce/projectile/low_wave/air/multi_hit/ultimate/summon）的防御/跳跃/后退/攻击偏置与概率倍率 |
| `matchup` | `default` + 5 个已知角色的可选距离/行动偏置；未知角色回退到 `default` |
| `map` | 平台/高台/版边/空中/对空/落地惩罚等共享参数，以及 6 张地图的少量覆盖参数 |

## 2. GDScript 侧改动

- `scripts/combat/ai_controller.gd`
  - `configure_params(overrides, generic_profile=false)` 注入 PSO 参数；`generic_profile=true` 时使用 `behavior.*` 作为对手脚本 profile，可作用于任意角色（包括玄铃镜像对手）；
  - 未注入时保持原有默认行为；
  - 玄玲激活 PSO 参数时，`profile()` 使用单套参数并固定 `reaction = 1`；
  - `_capture()` 增加平台、地图 ID、位置、落地、冲刺冷却、狼在场、对手高度等特征；
  - 新增 `_opponent_role_id()`（未知角色返回 `default`）与 `_opponent_attack_type()`（按招式数据推导攻击类型，而不是按角色名分支）；
  - 评分与大师战术接入 reaction / matchup / map 偏置。
- `scripts/combat/duel.gd`
  - 增加 `map_id` 字段，供 AI/基准测试读取地图 ID。
- `tests/benchmark_ai_shard.gd`
  - 支持 `--left-params=<json>`、`--right-params=<json>`、`--right-params-pool=<json>`、`--map=<0..5|all>`、`--seed-offset=<int>`、`--mode=xuanling`；
  - `right-params-pool` 是 JSON 数组，每 5 局（对 5 个对手角色各一局）切换一个对手配置；
  - `xuanling` 模式下左侧固定玄玲候选参数，右侧循环 5 个对手角色；
  - 输出增加 `map_stats` 和 `right_params_pool_size`，用于按地图统计和确认随机对手池生效。
- `tests/test_ai_params.gd`
  - 验证 schema 加载、反应固定 9、边界修复、未知对手回退、招式分类、地图平台特征，以及配置参数后的短对局。

## 3. Python PSO 训练器

`tools/xuanling_pso.py`，纯标准库实现：

- 粒子数、轮数、惯性权重、认知/社会系数、速度上限、早停、全局/环形拓扑均可配置；
- 每个候选参数写入临时 JSON，调用 Godot headless 评测；
- 同代所有粒子使用相同的对局、地图、种子和随机对手池（共同随机数）；
- 每代生成一个对手池（`--opponent-pool-size`，默认 6）：第 0 个是固定默认 AI 锚点，其余是随机脚本对手，覆盖均衡/激进/防守/远程/近战/失误型风格，随机化 `behavior.*`、utility/master 权重、反应分类型偏置、守招时长和玄铃镜像角色参数；
- 对手池配置保存到 `<out-dir>/opponent_pools/gen_XXX.json`，便于复现；
- 验证阶段使用独立种子和未出现在训练中的 held-out 随机对手池（`opponent_pools/validation.json`）；
- `--groups` 选择优化分组，正式可分组分阶段跑，`all` 表示全部 355 个可优化参数；
- 适应度：
  - 55% 全体对手平均胜率
  - 15% 6 张地图平均胜率
  - 10% 最差地图胜率
  - 10% 最差对手胜率
  - 10% 伤害差优势
  - -10% 超时/平局率
- 输出 `best_params.json`、`history.json`、`summary.json`；`--validate-matches` 使用独立 `--validate-seed-offset` 复测。

## 3.1 用训练结果与玩家对战

本地启动游戏时可直接把 PSO 参数注入单人模式 CPU，并跳过菜单进入战斗：

```powershell
Push-Location 'C:\Users\admin\Desktop\zj-vs-dd-项目整理\源码\zj vs dd'
C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64.exe --path . `
  -- --pso-battle --ai-params=C:/Users/admin/AppData/Local/Temp/zjdd_pso_best_params.json
Pop-Location
```

- `--pso-battle`：设置单人模式、P1 为默认 ZJ、CPU 为玄铃、难度索引 4，并直接进入 `arena.tscn`；
- `--ai-params=<json>`：加载 PSO 生成的扁平参数文件，仅对玄铃 AI 生效；
- 加载成功时日志输出 `PSO_AI_PARAMS_LOADED path=... keys=...`。

### 推荐命令

小规模冒烟：

```powershell
Push-Location 'C:\Users\admin\Desktop\zj-vs-dd-项目整理\源码\zj vs dd'
D:\qwen3vl-local\py311\python.exe tools\build_xuanling_schema.py
D:\qwen3vl-local\py311\python.exe tools\check_xuanling_params.py
D:\qwen3vl-local\py311\python.exe tools\xuanling_pso.py `
  --particles 8 --generations 2 --matches 30 --workers 2 `
  --groups profile,role,utility,xuanling --max-frames 1800 `
  --out-dir tools\pso_runs\smoke
Pop-Location
```

正式分阶段（按推荐算法参数）：

```powershell
# 阶段 1：玄玲自身 + 通用战术
python tools\xuanling_pso.py --particles 40 --generations 80 --matches 150 --workers 4 `
  --groups profile,role,utility,intent,threat,vulnerable,master,habit,xuanling `
  --out-dir tools\pso_runs\stage1 --validate-matches 300

# 阶段 2：对手反应与 matchup（可单独跑或与阶段 1 合并）
python tools\xuanling_pso.py --particles 25 --generations 50 --matches 150 --workers 4 `
  --groups reaction,matchup --out-dir tools\pso_runs\stage2 --validate-matches 300

# 阶段 3：地图与平台
python tools\xuanling_pso.py --particles 30 --generations 50 --matches 120 --workers 4 `
  --groups map --out-dir tools\pso_runs\stage3 --validate-matches 300

# 阶段 4：全参数联合微调
python tools\xuanling_pso.py --particles 50 --generations 60 --matches 150 --workers 4 `
  --groups all --out-dir tools\pso_runs\joint --validate-matches 1000
```

> 注：`--groups all` 为 355 维，初始阶段建议先用上面的分组命令。初始粒子包含 schema 默认参数，避免结果比基线更差。

## 4. 已执行的最小验证

环境：Windows 11，Godot 4.8 stable headless，Python 3.11（`D:\qwen3vl-local\py311\python.exe`）。

已通过：

- `python tools/build_xuanling_schema.py`：366 params / 355 optimizable；
- `python tools/check_xuanling_params.py`：`PARAM_AUDIT_OK ... unreferenced=0`；
- `tests/test_ai.gd`：`AI checks=2822 failures=0`；
- `tests/test_ai_params.gd`：`AI_PARAM checks=224 failures=0 params=375`；
- 基准测试 xuanling 模式 + 6 地图 + 参数 JSON 注入：`AI_SHARD_RESULT` 正常输出；
- PSO 冒烟（固定对手）：已完成，独立 seed 验证正常输出；
- PSO 冒烟（随机对手池）：`--particles 6 --generations 2 --matches 30 --groups profile,role,utility,intent,threat,vulnerable,master,habit,xuanling --workers 2 --opponent-pool-size 6 --validation-opponent-pool-size 6`，162 维，环形拓扑，约 17 秒完成；
  - 训练最佳适应度 0.39780，训练胜率 50.0%；
  - held-out 随机对手池验证：`validation_fitness=0.49103`，`left_wins=18/30`（60.0%），`right_wins=8`，`timeouts=3`，最差对手胜率 `1/6≈16.7%`，最差地图胜率 40.0%；
  - 验证前 6 个随机对手脚本的 `behavior.reaction` 分别为 9/16/10/14/20/15，防御、进攻、失误等参数也已分化。

验证胜率来源：`benchmark_ai_shard.gd --mode=xuanling --map=all --matches=30`。左侧为带 PSO 参数的玄铃，右侧依次循环 5 个对手角色；训练每代使用 6 个随机脚本对手池（含默认锚点），验证使用 6 个未参与训练的随机脚本对手，左右座位交换；`left_wins` 为玄铃实际获胜局数，平局/超时不算胜。小样本 30 局只能验证链路和方向，不代表正式强度或真人强度。
