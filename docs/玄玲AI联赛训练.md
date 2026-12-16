# 玄玲 AI 联赛训练

这份训练直接调用游戏里的 `Duel`、`StagePlatforms` 和 `AIController`，每局使用真实角色、六张地图、双方座位和完整战斗规则。训练参数只调整 AI 的观察、决策与行动权重，不改招式帧数、伤害、判定框或联机协议。

旧训练器的测试胜率主要说明新参数能否打赢默认参数，随机陪练也统一走通用脚本档案。它没有检验新参数能否击败已经训练好的玄玲冠军，所以适合从零建立基线，不适合继续微调。

## 联赛对手

使用 `--league 1` 时，每个对手配置位都有明确用途。

| 类别 | 对局数 | 行为 |
|---|---:|---|
| 原生 AI | 60 | 不注入参数，五个对手角色、六张地图、双方座位各打一次 |
| 旧冠军 | 60 | 与旧玄玲交手，六张地图、双方座位各用五组独立种子 |
| 随机陪练 | 每个配置 60 | 通用行为档案作用于五个对手角色，检验泛化能力 |

`--opponent-pool-size N` 至少为 3。一个完整周期有 `60 * N` 局，其中 `N - 2` 个是随机陪练。请求局数不足一个周期时会向上补齐，保证类别和数据均衡。

训练、验证、测试使用各自独立的随机池和种子。旧冠军固定不变，原生 AI 使用游戏当前实现，随机陪练在验证和测试阶段重新生成。

## 适应度与晋级

`league_v1` 适应度为：

- 总体胜率 30%
- 击败旧冠军的胜率 20%
- 击败原生 AI 的胜率 15%
- 击败随机陪练的胜率 10%
- 最差角色对局胜率 10%
- 最差地图胜率 5%
- 伤害优势 10%
- 超时率和平局率各扣 10%

验证阶段比较训练档案、训练最佳、初始 schema 和旧冠军。测试阶段将验证胜出的候选与旧冠军放在同一批新种子上比较。

候选只有同时满足以下条件才会晋级：总体胜率至少提高 2 个百分点、联赛适应度更高、最差角色对局胜率下降不超过 5 个百分点、最差地图胜率下降不超过 5 个百分点、超时率上升不超过 1 个百分点。

`test.json` 同时记录同局配对的胜负、标准差和近似 95% 区间。`recommended.json` 和最终 `best_params.json` 始终是可部署版本。没有候选通过时，两者都会保留旧冠军。`selected_params.json` 保存未晋级的验证候选，便于分析。

## 推荐命令

先检查训练的调度、指标和对手池逻辑：

```powershell
Set-Location -LiteralPath 'C:\Users\admin\Desktop\zj-vs-dd-项目整理\源码\zj vs dd'
node tools/test_xuanling_pso.js
```

从当前 `0.8.1` 后保存的冠军继续增强：

```powershell
node tools/xuanling_pso.js `
  --league 1 `
  --init-params tools/pso_runs/full-20261216/best_params.json `
  --particles 24 `
  --generations 30 `
  --matches 360 `
  --validate-matches 360 `
  --test-matches 720 `
  --opponent-pool-size 6 `
  --workers 4 `
  --seed 20261216 `
  --out-dir tools/pso_runs/league-01
```

训练会写入检查点。需要继续时指定原目录和累计代数：

```powershell
node tools/xuanling_pso.js `
  --resume tools/pso_runs/league-01 `
  --generations 50
```

每一代保存 `checkpoint.json`、`history.json` 和 `training_best_params.json`。验证保存 `validation.json`，测试保存 `test.json` 与 `summary.json`。每个阶段的对手池和调度位于 `opponent_pools/`，可用于复现。

## 0.9.1 游戏内启用

正式发布的冠军覆盖值位于 `resources/ai/xuanling_pso_champion.json`。单人模式选择地狱难度、电脑选择玄铃时，竞技场会自动调用 `AIParams.merge()` 处理这份文件并启用 `玄玲-PSO`。`tools/pso_runs/` 下的训练检查点和日志仍只属于本地实验产物，不进入资源包。

显式传入 `--ai-params=<json>` 时使用外部文件覆盖内置冠军，便于继续测试新训练结果。日志前缀 `PSO_AI_PARAMS_LOADED` 会标明 `source=hell_auto` 或 `source=command_line`。

0.9.2 起 schema 将 `profile.reaction` 的默认、最小和最大值统一固定为 4 帧，因此自动加载和命令行加载都会得到 4 帧反应。训练产物中的历史反应值不会覆盖当前游戏规则。

0.9.3 起该固定值调整为 1 帧，自动加载与命令行加载都直接使用当前 schema 的 1 帧约束。

## 小规模冒烟

```powershell
node tools/xuanling_pso.js `
  --league 1 `
  --init-params tools/pso_runs/full-20261216/best_params.json `
  --particles 2 `
  --generations 1 `
  --matches 180 `
  --validate-matches 180 `
  --test-matches 180 `
  --opponent-pool-size 3 `
  --workers 2 `
  --out-dir tools/pso_runs/league-smoke
```

冒烟结果只用于确认代码链路。它已经验证候选从 60.0% 提升到 61.1% 时会被正确的 2 个百分点晋级门槛拒绝，并保留旧冠军权重。正式训练应使用至少 360 局测试，重要发布可提高到 720 或 1080 局。
