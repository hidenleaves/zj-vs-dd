#!/usr/bin/env node
"use strict";

const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawn } = require("node:child_process");

const SCRIPT_DIR = __dirname;
const DEFAULT_REPO = path.resolve(SCRIPT_DIR, "..");
const DEFAULT_SCHEMA = path.join(SCRIPT_DIR, "xuanling_params_schema.json");
const DEFAULT_GODOT = "C:\\全局工具\\godot-4.8-stable\\app\\Godot_v4.8-stable_win64_console.exe";

const OPTION_DEFS = {
  repo: { type: "string", default: process.env.ZJDD_REPO || DEFAULT_REPO },
  godot: { type: "string", default: process.env.GODOT_BIN || DEFAULT_GODOT },
  schema: { type: "string", default: DEFAULT_SCHEMA },
  league: { type: "int", default: 0 },
  initParams: { type: "string", default: "" },
  groups: { type: "string", default: "all" },
  particles: { type: "int", default: 40 },
  generations: { type: "int", default: 80 },
  matches: { type: "int", default: 360 },
  workers: { type: "int", default: Math.min(4, os.cpus().length || 1) },
  maxFrames: { type: "int", default: 7200 },
  level: { type: "int", default: 4 },
  seed: { type: "int", default: 20261215 },
  seedOffset: { type: "int", default: 0 },
  wStart: { type: "float", default: 0.9 },
  wEnd: { type: "float", default: 0.4 },
  c1: { type: "float", default: 1.5 },
  c2: { type: "float", default: 1.5 },
  vmaxFrac: { type: "float", default: 0.2 },
  topology: { type: "string", default: "auto" },
  patience: { type: "int", default: 20 },
  timeout: { type: "float", default: 600 },
  outDir: { type: "string", default: "" },
  resume: { type: "string", default: "" },
  validateMatches: { type: "int", default: 360 },
  validateSeedOffset: { type: "int", default: 100000 },
  testMatches: { type: "int", default: 360 },
  testSeedOffset: { type: "int", default: 500000 },
  opponentPoolSize: { type: "int", default: 6 },
  validationOpponentPoolSize: { type: "int", default: 0 },
  testOpponentPoolSize: { type: "int", default: 0 },
  topK: { type: "int", default: 5 },
};

function kebab(name) {
  return name.replace(/[A-Z]/g, (c) => `-${c.toLowerCase()}`);
}

function usage() {
  return `Usage:
  node tools/xuanling_pso.js [options]

Examples:
  node tools/xuanling_pso.js --particles 4 --generations 2 --matches 180 --workers 2 --groups profile,role,utility,xuanling --validate-matches 0 --test-matches 0 --out-dir tools/pso_runs/js-smoke
  node tools/xuanling_pso.js --groups reaction,matchup --init-params tools/pso_runs/stage1/best_params.json --out-dir tools/pso_runs/stage2
  node tools/xuanling_pso.js --resume tools/pso_runs/stage2 --generations 100
  node tools/xuanling_pso.js --league 1 --init-params tools/pso_runs/full-20261216/best_params.json --particles 16 --generations 20 --out-dir tools/pso_runs/league-01

Options:
${Object.entries(OPTION_DEFS).map(([name, def]) => `  --${kebab(name)} <${def.type}>  default: ${def.default}`).join("\n")}

Schedule semantics:
  matches is a minimum target. It is rounded up so every opponent configuration
  plays every character on every map once per round. Each new round swaps seats.
  Training uses one fixed pool/schedule for comparable pbest/gbest scores.
  Validation ranks Top-K elites plus the schema baseline on unseen opponents.
  Testing compares the selected parameters with the baseline on a fresh pool.

League semantics (--league 1):
  Requires --init-params. Each cycle contains an unmodified native-AI opponent,
  five seeded mirror matches per map/seat against the previous champion, and
  fresh randomized sparring profiles against all characters. Candidate vs
  champion uses the real Xuanling profile; sparring profiles use behavior.*.
  Validation and test create new sparring profiles and seeds. A candidate is
  recommended only after passing the held-out promotion checks; best_params.json
  is the recommended weights (the previous champion when no candidate passes).`;
}

function parseArgs(argv) {
  const args = Object.fromEntries(Object.entries(OPTION_DEFS).map(([k, v]) => [k, v.default]));
  const lookup = new Map(Object.keys(OPTION_DEFS).map((k) => [kebab(k), k]));
  for (let i = 0; i < argv.length; i += 1) {
    const token = argv[i];
    if (token === "--help" || token === "-h") {
      console.log(usage());
      process.exit(0);
    }
    if (!token.startsWith("--")) throw new Error(`Unexpected argument: ${token}`);
    const equal = token.indexOf("=");
    const flag = token.slice(2, equal >= 0 ? equal : undefined);
    const name = lookup.get(flag);
    if (!name) throw new Error(`Unknown option: --${flag}\n\n${usage()}`);
    let raw = equal >= 0 ? token.slice(equal + 1) : argv[++i];
    if (raw === undefined) throw new Error(`Missing value for --${flag}`);
    const type = OPTION_DEFS[name].type;
    if (type === "int") {
      if (!/^-?\d+$/.test(raw)) throw new Error(`--${flag} expects an integer, got ${raw}`);
      args[name] = Number.parseInt(raw, 10);
    } else if (type === "float") {
      const value = Number(raw);
      if (!Number.isFinite(value)) throw new Error(`--${flag} expects a number, got ${raw}`);
      args[name] = value;
    } else {
      args[name] = raw;
    }
  }
  const positive = ["particles", "generations", "matches", "workers", "maxFrames", "patience", "opponentPoolSize", "topK"];
  for (const key of positive) {
    if (!Number.isSafeInteger(args[key]) || args[key] < 1) throw new Error(`--${kebab(key)} must be a positive integer`);
  }
  for (const key of ["validateMatches", "testMatches"]) {
    if (!Number.isSafeInteger(args[key]) || args[key] < 0) throw new Error(`--${kebab(key)} must be a non-negative integer`);
  }
  if (args.league !== 0 && args.league !== 1) throw new Error("--league must be 0 or 1");
  if (!["auto", "global", "ring"].includes(args.topology)) throw new Error("--topology must be auto, global or ring");
  if (!(args.vmaxFrac > 0) || !(args.timeout > 0)) throw new Error("vmax-frac and timeout must be positive");
  return args;
}

class RNG {
  constructor(seed) {
    this.state = (Number(seed) >>> 0) || 0x6d2b79f5;
  }

  next() {
    this.state = (this.state + 0x6d2b79f5) >>> 0;
    let t = this.state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  uniform(min, max) {
    return min + (max - min) * this.next();
  }

  int(min, max) {
    return Math.floor(this.uniform(min, max + 1));
  }

  pick(values) {
    return values[this.int(0, values.length - 1)];
  }

  shuffle(values) {
    for (let i = values.length - 1; i > 0; i -= 1) {
      const j = this.int(0, i);
      [values[i], values[j]] = [values[j], values[i]];
    }
    return values;
  }
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

function atomicWriteJson(file, value, pretty = false) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const temp = `${file}.${process.pid}.${Date.now()}.${Math.floor(Math.random() * 1e9)}.tmp`;
  fs.writeFileSync(temp, JSON.stringify(value, null, pretty ? 2 : 0), "utf8");
  fs.renameSync(temp, file);
}

function loadSchema(file) {
  const data = readJson(file);
  if (!data.params || typeof data.params !== "object" || Array.isArray(data.params) || !Object.keys(data.params).length) {
    throw new Error(`Schema has no params: ${file}`);
  }
  return data.params;
}

function selectedKeys(schema, groupsArg) {
  const wanted = ["all", "*", ""].includes(groupsArg.trim().toLowerCase())
    ? null
    : new Set(groupsArg.split(",").map((s) => s.trim()).filter(Boolean));
  const keys = Object.entries(schema)
    .filter(([, info]) => info.optimize !== false && (!wanted || wanted.has(info.group)))
    .map(([key]) => key);
  if (!keys.length) throw new Error(`No optimizable parameters selected by groups=${groupsArg}`);
  return keys;
}

function baseParams(schema) {
  const result = {};
  for (const [key, info] of Object.entries(schema)) {
    if (info.type === "int") result[key] = Number.parseInt(info.default, 10);
    else if (info.type === "bool") result[key] = Boolean(info.default);
    else result[key] = Number(info.default);
  }
  return result;
}

function mergeKnownParams(schema, base, overrides) {
  const result = { ...base };
  if (!overrides || typeof overrides !== "object" || Array.isArray(overrides)) {
    throw new Error("Initial parameter JSON must be an object");
  }
  for (const key of Object.keys(schema)) {
    if (Object.prototype.hasOwnProperty.call(overrides, key)) result[key] = overrides[key];
  }
  return repairValues(schema, result);
}

function toNorm(schema, key, value) {
  const info = schema[key];
  if (info.type === "bool") return value ? 1 : 0;
  const lo = Number(info.min);
  const hi = Number(info.max);
  if (hi <= lo) return 0;
  return Math.min(1, Math.max(0, (Number(value) - lo) / (hi - lo)));
}

function fromNorm(schema, key, norm) {
  const info = schema[key];
  const n = Math.min(1, Math.max(0, norm));
  if (info.type === "bool") return n >= 0.5;
  const value = Number(info.min) + n * (Number(info.max) - Number(info.min));
  return info.type === "int" ? Math.round(value) : value;
}

function repairValues(schema, values) {
  for (const [key, info] of Object.entries(schema)) {
    if (!Object.prototype.hasOwnProperty.call(values, key)) continue;
    const lo = Number(info.min);
    const hi = Number(info.max);
    if (info.type === "int") values[key] = Math.round(Math.min(hi, Math.max(lo, Number(values[key]))));
    else if (info.type === "bool") values[key] = Boolean(values[key]);
    else values[key] = Math.min(hi, Math.max(lo, Number(values[key])));
  }
  const orderedPairs = [
    ["profile.decision_min", "profile.decision_max", false],
    ["role.ideal_min", "role.ideal_max", true],
    ["xuanling.ranged_gap_min", "xuanling.ranged_gap_max", true],
    ["threat.active_min", "threat.active_max", false],
    ["vulnerable.recovery_min", "vulnerable.recovery_max", false],
    ["master.punish_ranged_gap_min", "master.punish_ranged_gap_max", true],
  ];
  for (const [minKey, maxKey, strict] of orderedPairs) {
    if (!values[minKey] && values[minKey] !== 0) continue;
    if (!values[maxKey] && values[maxKey] !== 0) continue;
    const invalid = strict ? values[maxKey] <= values[minKey] : values[maxKey] < values[minKey];
    if (invalid) values[maxKey] = Math.min(Number(schema[maxKey].max), values[minKey] + (strict ? 1 : 0));
  }
  const buckets = ["habit.distance_bucket_0", "habit.distance_bucket_1", "habit.distance_bucket_2", "habit.distance_bucket_3"];
  for (let i = 1; i < buckets.length; i += 1) {
    if (values[buckets[i]] < values[buckets[i - 1]]) values[buckets[i]] = values[buckets[i - 1]];
  }
  return values;
}

function makeOpponentPool(schema, defaults, requestedSize, rng, includeAnchor = true) {
  const size = Math.max(1, requestedSize);
  const pool = [];
  if (includeAnchor) pool.push({ ...defaults });
  const styles = ["balanced", "aggressive", "defensive", "zoner", "brawler", "erratic"];
  while (pool.length < size) {
    const cfg = { ...defaults };
    const style = rng.pick(styles);
    let vals;
    if (style === "aggressive") {
      vals = { defense: rng.uniform(0.35, 0.65), combo: rng.uniform(0.55, 0.90), punish: rng.uniform(0.40, 0.85), mistake: rng.uniform(0.08, 0.22), habit: rng.uniform(0.10, 0.60), aggression: rng.uniform(0.75, 0.95) };
    } else if (style === "defensive") {
      vals = { defense: rng.uniform(0.75, 0.95), combo: rng.uniform(0.35, 0.75), punish: rng.uniform(0.45, 0.85), mistake: rng.uniform(0.05, 0.18), habit: rng.uniform(0.20, 0.70), aggression: rng.uniform(0.30, 0.55) };
    } else if (style === "zoner") {
      vals = { defense: rng.uniform(0.50, 0.80), combo: rng.uniform(0.40, 0.85), punish: rng.uniform(0.35, 0.75), mistake: rng.uniform(0.08, 0.20), habit: rng.uniform(0.15, 0.65), aggression: rng.uniform(0.45, 0.70) };
    } else if (style === "brawler") {
      vals = { defense: rng.uniform(0.40, 0.70), combo: rng.uniform(0.70, 0.95), punish: rng.uniform(0.55, 0.90), mistake: rng.uniform(0.05, 0.18), habit: rng.uniform(0.15, 0.65), aggression: rng.uniform(0.70, 0.92) };
    } else if (style === "erratic") {
      vals = { defense: rng.uniform(0.30, 0.85), combo: rng.uniform(0.30, 0.90), punish: rng.uniform(0.20, 0.75), mistake: rng.uniform(0.15, 0.35), habit: rng.uniform(0.05, 0.40), aggression: rng.uniform(0.35, 0.85) };
    } else {
      vals = { defense: rng.uniform(0.45, 0.85), combo: rng.uniform(0.45, 0.90), punish: rng.uniform(0.30, 0.80), mistake: rng.uniform(0.06, 0.22), habit: rng.uniform(0.10, 0.60), aggression: rng.uniform(0.45, 0.80) };
    }
    for (const [key, value] of Object.entries(vals)) cfg[`behavior.${key}`] = value;
    cfg["behavior.reaction"] = rng.int(9, 20);
    const decisionMin = rng.int(4, 12);
    cfg["behavior.decision_min"] = decisionMin;
    cfg["behavior.decision_max"] = Math.min(18, decisionMin + rng.int(1, 7));
    for (const [key, info] of Object.entries(schema)) {
      const span = Number(info.max) - Number(info.min);
      if (info.group === "utility") {
        cfg[key] = Number(info.default) + rng.uniform(-0.15, 0.15) * span;
      } else if (info.group === "master") {
        if (key.includes("roll") || key.includes("chance")) cfg[key] = rng.uniform(0.45, 1.0);
        else cfg[key] = Number(info.default) + rng.uniform(-0.10, 0.10) * span;
      } else if (info.group === "reaction") {
        if (key.endsWith(".guard_prob_scale") || key.endsWith(".jump_prob_scale")) cfg[key] = rng.uniform(0.65, 1.35);
        else cfg[key] = rng.uniform(-0.12, 0.12);
      } else if (["habit", "threat", "vulnerable"].includes(info.group) && info.optimize !== false) {
        cfg[key] = Number(info.default) + rng.uniform(-0.10, 0.10) * span;
      }
    }
    cfg["intent.guard_hold_frames"] = rng.int(6, 24);
    cfg["role.ideal_min"] = Number(cfg["role.ideal_min"]) + rng.uniform(-20, 20);
    cfg["role.ideal_max"] = Number(cfg["role.ideal_max"]) + rng.uniform(-35, 35);
    for (const key of ["role.approach_bias", "role.retreat_bias", "role.dash_bias", "role.attack_bias", "role.skill_bias", "role.ranged_bias", "role.ultimate_bias"]) {
      if (key in cfg) cfg[key] = Number(cfg[key]) + rng.uniform(-0.05, 0.05);
    }
    pool.push(repairValues(schema, cfg));
  }
  return pool;
}

function makeBalancedSchedule(poolSize, requestedMatches, seed) {
  const combosPerOpponent = 5 * 6;
  const roundSize = poolSize * combosPerOpponent;
  const rounds = Math.max(1, Math.ceil(requestedMatches / roundSize));
  const rng = new RNG(seed);
  const schedule = [];
  for (let round = 0; round < rounds; round += 1) {
    for (let opponent = 0; opponent < poolSize; opponent += 1) {
      const combos = [];
      for (let character = 0; character < 5; character += 1) {
        for (let map = 0; map < 6; map += 1) {
          combos.push({
            left_character: 2,
            right_character: character,
            map_id: map,
            left_seat: (character + map + opponent + round) % 2,
            right_params_index: opponent,
          });
        }
      }
      rng.shuffle(combos);
      for (const entry of combos) {
        entry.seed_index = schedule.length;
        schedule.push(entry);
      }
    }
  }
  return { schedule, rounds, roundSize };
}

const LEAGUE_CHAMPION_REPLAYS = 5;

function makeLeagueOpponentPool(schema, defaults, poolSize, rng, champion) {
  if (poolSize < 3) throw new Error("League needs at least three opponent slots");
  // Slot 0 is the unmodified native AI. Slot 1 is the previous champion.
  // Remaining slots are fresh behavior-driven sparring profiles.
  const sparring = makeOpponentPool(schema, defaults, poolSize - 2, rng, false);
  return [{}, { ...champion }, ...sparring];
}

function makeLeagueSchedule(poolSize, requestedMatches, seed) {
  if (poolSize < 3) throw new Error("League needs at least three opponent slots");
  const rng = new RNG(seed);
  const cycleSize = 60 * poolSize;
  const rounds = Math.max(1, Math.ceil(requestedMatches / cycleSize));
  const schedule = [];
  for (let round = 0; round < rounds; round += 1) {
    const block = [];
    // Native AI: every playable opposing character, map and seat.
    for (let character = 0; character < 5; character += 1) {
      for (let map = 0; map < 6; map += 1) {
        for (let seat = 0; seat < 2; seat += 1) {
          block.push({
            left_character: 2, right_character: character, map_id: map, left_seat: seat,
            right_params_index: 0, group: "native",
          });
        }
      }
    }
    // Previous champion: Xuanling specialist on every map and seat, repeated
    // with distinct game seeds so one deterministic roll cannot dominate.
    for (let replay = 0; replay < LEAGUE_CHAMPION_REPLAYS; replay += 1) {
      for (let map = 0; map < 6; map += 1) {
        for (let seat = 0; seat < 2; seat += 1) {
          block.push({
            left_character: 2, right_character: 2, map_id: map, left_seat: seat,
            right_params_index: 1, specialist: true, group: "champion",
          });
        }
      }
    }
    // Random sparring: generic behavior profile applied to every character.
    for (let opponent = 2; opponent < poolSize; opponent += 1) {
      for (let character = 0; character < 5; character += 1) {
        for (let map = 0; map < 6; map += 1) {
          for (let seat = 0; seat < 2; seat += 1) {
            block.push({
              left_character: 2, right_character: character, map_id: map, left_seat: seat,
              right_params_index: opponent, group: "sparring",
            });
          }
        }
      }
    }
    rng.shuffle(block);
    for (const entry of block) {
      entry.seed_index = schedule.length;
      schedule.push(entry);
    }
  }
  return { schedule, rounds, roundSize: cycleSize };
}

function metrics(payload, elapsed, league = false) {
  const matches = Math.max(1, Number(payload.matches || 0));
  const leftWins = Number(payload.left_wins || 0);
  const rightWins = Number(payload.right_wins || 0);
  const draws = Number(payload.draws || 0);
  const timeouts = Number(payload.timeouts || 0);
  const winRate = leftWins / matches;
  const mapRates = Object.values(payload.map_stats || {})
    .filter((entry) => Number(entry.matches || 0) > 0)
    .map((entry) => Number(entry.left_wins || 0) / Number(entry.matches));
  const avgMap = mapRates.length ? mapRates.reduce((a, b) => a + b, 0) / mapRates.length : winRate;
  const leftDamage = Number(payload.left_damage || 0);
  const rightDamage = Number(payload.right_damage || 0);
  const damageAdv = Math.max(-1, Math.min(1, (leftDamage - rightDamage) / (100 * matches)));
  const timeoutRate = timeouts / matches;
  const drawRate = draws / matches;
  const roleRates = {};
  for (const [key, entry] of Object.entries(payload.role_pairs || {})) {
    if (Number(entry.matches || 0) > 0) roleRates[key] = Number(entry.left_wins || 0) / Number(entry.matches);
  }
  const roleValues = Object.values(roleRates);
  const worstRole = roleValues.length ? Math.min(...roleValues) : winRate;
  const worstMap = mapRates.length ? Math.min(...mapRates) : avgMap;
  const groupStats = {};
  for (const [name, entry] of Object.entries(payload.opponent_groups || {})) {
    const count = Math.max(0, Number(entry.matches || 0));
    groupStats[name] = {
      matches: count,
      win_rate: count ? Number(entry.left_wins || 0) / count : 0,
      timeout_rate: count ? Number(entry.timeouts || 0) / count : 0,
      draw_rate: count ? Number(entry.draws || 0) / count : 0,
    };
  }
  const baselineFitness = 0.55 * winRate + 0.15 * avgMap + 0.10 * worstMap
    + 0.10 * worstRole + 0.10 * damageAdv - 0.10 * (timeoutRate + drawRate);
  // League fitness explicitly rewards beating the incumbent and the native AI,
  // in addition to broad performance against unseen sparring profiles.
  const leagueFitness = 0.30 * winRate
    + 0.20 * (groupStats.champion ? groupStats.champion.win_rate : winRate)
    + 0.15 * (groupStats.native ? groupStats.native.win_rate : winRate)
    + 0.10 * (groupStats.sparring ? groupStats.sparring.win_rate : winRate)
    + 0.10 * worstRole + 0.05 * worstMap + 0.10 * damageAdv
    - 0.10 * (timeoutRate + drawRate);
  const fitness = league ? leagueFitness : baselineFitness;
  return {
    fitness,
    fitness_mode: league ? "league_v1" : "baseline_v1",
    win_rate: winRate,
    avg_map_rate: avgMap,
    worst_map_rate: worstMap,
    worst_role_rate: worstRole,
    damage_adv: damageAdv,
    timeout_rate: timeoutRate,
    draw_rate: drawRate,
    left_wins: leftWins,
    right_wins: rightWins,
    draws,
    timeouts,
    matches,
    left_damage: leftDamage,
    right_damage: rightDamage,
    role_rates: roleRates,
    map_rates: mapRates,
    map_stats: payload.map_stats || {},
    group_stats: groupStats,
    right_params_pool_size: payload.right_params_pool_size || 0,
    schedule_size: payload.schedule_size || 0,
    elapsed_sec: Number(elapsed.toFixed(3)),
  };
}

function compareMetrics(candidate, baseline, candidateOutcomes = null, baselineOutcomes = null) {
  const difference = candidate.win_rate - baseline.win_rate;
  const n1 = Math.max(1, candidate.matches);
  const n0 = Math.max(1, baseline.matches);
  const standardError = Math.sqrt(
    candidate.win_rate * (1 - candidate.win_rate) / n1
    + baseline.win_rate * (1 - baseline.win_rate) / n0,
  );
  const result = {
    win_rate_difference: difference,
    fitness_difference: candidate.fitness - baseline.fitness,
    win_rate_difference_ci95_approx: [difference - 1.96 * standardError, difference + 1.96 * standardError],
    candidate_win_rate: candidate.win_rate,
    baseline_win_rate: baseline.win_rate,
  };
  if (Array.isArray(candidateOutcomes) && Array.isArray(baselineOutcomes)
      && candidateOutcomes.length === baselineOutcomes.length
      && candidateOutcomes.length === candidate.matches
      && baselineOutcomes.length === baseline.matches) {
    const n = candidateOutcomes.length;
    const diffs = candidateOutcomes.map((value, index) => Number(value) - Number(baselineOutcomes[index]));
    const mean = diffs.reduce((sum, value) => sum + value, 0) / Math.max(1, n);
    const variance = n > 1 ? diffs.reduce((sum, value) => sum + (value - mean) ** 2, 0) / (n - 1) : 0;
    const standardErrorPaired = Math.sqrt(variance / Math.max(1, n));
    result.paired = {
      candidate_only_wins: diffs.filter((value) => value === 1).length,
      baseline_only_wins: diffs.filter((value) => value === -1).length,
      tied_results: diffs.filter((value) => value === 0).length,
      win_rate_difference: mean,
      standard_error_approx: standardErrorPaired,
      win_rate_difference_ci95_approx: [
        mean - 1.96 * standardErrorPaired,
        mean + 1.96 * standardErrorPaired,
      ],
    };
  }
  return result;
}

class Evaluator {
  constructor(args) {
    this.args = args;
    this.repo = path.resolve(args.repo);
    this.godot = path.resolve(args.godot);
    if (!fs.existsSync(this.godot)) throw new Error(`Godot executable not found: ${this.godot}`);
    if (!fs.existsSync(path.join(this.repo, "project.godot"))) throw new Error(`Godot project not found: ${this.repo}`);
    this.tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), "xuanling_pso_js_"));
    this.counter = 0;
  }

  close() {
    fs.rmSync(this.tmpRoot, { recursive: true, force: true });
  }

  async evaluate(fullParams, context) {
    this.counter += 1;
    const candidatePath = path.join(this.tmpRoot, `candidate_${process.pid}_${this.counter}.json`);
    fs.writeFileSync(candidatePath, JSON.stringify(fullParams), "utf8");
    const commandArgs = [
      "--headless", "--audio-driver", "Dummy",
      "--script", "res://tests/benchmark_ai_shard.gd", "--",
      `--left=${this.args.level}`,
      `--right=${this.args.level}`,
      "--mode=xuanling",
      "--map=all",
      `--matches=${context.matches}`,
      `--max-frames=${this.args.maxFrames}`,
      `--seed-offset=${context.seedOffset}`,
      `--left-params=${candidatePath}`,
      `--right-params-pool=${context.poolPath}`,
      `--schedule=${context.schedulePath}`,
    ];
    const started = Date.now();
    try {
      const payload = await this.runGodot(commandArgs);
      if (payload.matches !== context.matches ||
          payload.left_wins + payload.right_wins + payload.draws + payload.timeouts !== context.matches)
        throw Error("Incomplete match results");
      return { payload, metrics: metrics(payload, (Date.now() - started) / 1000, Boolean(this.args.league)) };
    } finally {
      fs.rmSync(candidatePath, { force: true });
    }
  }

  runGodot(commandArgs) {
    return new Promise((resolve, reject) => {
      const child = spawn(this.godot, commandArgs, { cwd: this.repo, windowsHide: true });
      let stdout = "";
      let stderr = "";
      let timedOut = false;
      let settled = false;
      const timer = setTimeout(() => {
        timedOut = true;
        child.kill();
      }, this.args.timeout * 1000);
      child.stdout.setEncoding("utf8");
      child.stderr.setEncoding("utf8");
      child.stdout.on("data", (chunk) => { stdout += chunk; });
      child.stderr.on("data", (chunk) => { stderr += chunk; });
      child.on("error", (error) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        reject(error);
      });
      child.on("close", (code) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        if (timedOut) {
          reject(new Error(`Godot evaluation timed out after ${this.args.timeout}s`));
          return;
        }
        if (code !== 0 || /SCRIPT ERROR|^ERROR:/m.test(stderr + "\n" + stdout)) {
          reject(new Error(`Godot exited ${code}\nSTDOUT:\n${stdout.slice(-3000)}\nSTDERR:\n${stderr.slice(-3000)}`));
          return;
        }
        const line = stdout.split(/\r?\n/).find((entry) => entry.startsWith("AI_SHARD_RESULT "));
        if (!line) {
          reject(new Error(`No AI_SHARD_RESULT in Godot output\nSTDOUT:\n${stdout.slice(-3000)}\nSTDERR:\n${stderr.slice(-3000)}`));
          return;
        }
        try {
          resolve(JSON.parse(line.slice("AI_SHARD_RESULT ".length)));
        } catch (error) {
          reject(new Error(`Invalid AI_SHARD_RESULT JSON: ${error.message}`));
        }
      });
    });
  }
}

async function evaluateMany(evaluator, candidates, workers, context) {
  const results = new Array(candidates.length);
  let nextIndex = 0;
  let firstError = null;
  async function worker() {
    while (!firstError) {
      const index = nextIndex++;
      if (index >= candidates.length) return;
      try {
        results[index] = await evaluator.evaluate(candidates[index], context);
      } catch (error) {
        firstError = error;
      }
    }
  }
  await Promise.all(Array.from({ length: Math.min(workers, candidates.length) }, () => worker()));
  if (firstError) throw firstError;
  return results;
}

function addArchive(archive, fullParams, fitness, generation, source) {
  const serialized = JSON.stringify(fullParams);
  if (archive.some((entry) => JSON.stringify(entry.params) === serialized)) return;
  archive.push({ params: fullParams, fitness, generation, source });
  archive.sort((a, b) => b.fitness - a.fitness);
  if (archive.length > 40) archive.length = 40;
}

function timestamp() {
  const now = new Date();
  const pad = (n) => String(n).padStart(2, "0");
  return `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}-${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
}

function prepareEvaluation(evaluatorArgs, schemaDefaults, schema, poolsDir, name, poolSize, requestedMatches, seed, includeAnchor) {
  let pool;
  let made;
  if (evaluatorArgs.league) {
    pool = makeLeagueOpponentPool(schema, schemaDefaults, poolSize, new RNG(seed), evaluatorArgs.champion);
    made = makeLeagueSchedule(poolSize, requestedMatches, seed + 17);
  } else {
    pool = makeOpponentPool(schema, schemaDefaults, poolSize, new RNG(seed), includeAnchor);
    made = makeBalancedSchedule(poolSize, requestedMatches, seed + 17);
  }
  const poolPath = path.join(poolsDir, `${name}.json`);
  const schedulePath = path.join(poolsDir, `${name}_schedule.json`);
  atomicWriteJson(poolPath, pool);
  atomicWriteJson(schedulePath, { version: 1, name, schedule: made.schedule });
  if (made.schedule.length !== requestedMatches) {
    console.log(`[schedule] ${name}: requested ${requestedMatches}, using ${made.schedule.length} for balanced coverage`);
  }
  return {
    poolPath,
    schedulePath,
    matches: made.schedule.length,
    seedOffset: evaluatorArgs.seedOffset,
    rounds: made.rounds,
    poolSize,
  };
}

async function main(argv) {
  const args = parseArgs(argv);
  const schema = loadSchema(path.resolve(args.schema));
  const keys = selectedKeys(schema, args.groups);
  const schemaDefaults = baseParams(schema);
  let initialFull = args.initParams
    ? mergeKnownParams(schema, schemaDefaults, readJson(path.resolve(args.initParams)))
    : repairValues(schema, { ...schemaDefaults });
  const dim = keys.length;
  const topology = args.topology === "auto" ? (dim > 80 ? "ring" : "global") : args.topology;
  const outDir = path.resolve(args.resume || args.outDir || path.join(SCRIPT_DIR, "pso_runs", `run-${timestamp()}`));
  const poolsDir = path.join(outDir, "opponent_pools");
  fs.mkdirSync(poolsDir, { recursive: true });

  let checkpoint = null;
  if (args.resume) {
    checkpoint = readJson(path.join(outDir, "checkpoint.json"));
    if (JSON.stringify(checkpoint.keys) !== JSON.stringify(keys)) throw new Error("Resume schema/groups do not match checkpoint keys");
    args.particles = checkpoint.positions.length;
    initialFull = repairValues(schema, checkpoint.initialFull || initialFull);
    const resumeOptions = checkpoint.trainOptions || checkpoint.train || {};
    if (Number.isSafeInteger(resumeOptions.matches)) args.matches = resumeOptions.matches;
    if (Number.isSafeInteger(resumeOptions.opponentPoolSize)) args.opponentPoolSize = resumeOptions.opponentPoolSize;
    if (Number.isSafeInteger(resumeOptions.seed)) args.seed = resumeOptions.seed;
    if (Number.isSafeInteger(resumeOptions.seedOffset)) args.seedOffset = resumeOptions.seedOffset;
  }

  if (checkpoint) args.league = checkpoint.league || 0;
  if (args.league) {
    if (!checkpoint && !args.initParams) throw Error("League requires --init-params");
    if ([args.opponentPoolSize, args.validationOpponentPoolSize || args.opponentPoolSize,
         args.testOpponentPoolSize || args.opponentPoolSize].some(n => n < 3))
      throw Error("League needs at least three opponent slots");
    if (!args.validateMatches || !args.testMatches) throw Error("League needs validation and test");
    args.champion = initialFull;
  }
  const rng = new RNG(args.seed);
  let positions = [];
  let velocities = [];
  let pbestPos;
  let pbestFit;
  let gbestFit = -Infinity;
  let gbestPos;
  let gbestMetrics = null;
  let bestParticle = 0;
  let noImprove = 0;
  let history = [];
  let archive = [];
  let nextGeneration = 0;

  if (checkpoint) {
    ({ positions, velocities, pbestPos, pbestFit, gbestFit, gbestPos, gbestMetrics, bestParticle, noImprove, history, archive, nextGeneration } = checkpoint);
    rng.state = checkpoint.rngState >>> 0;
  } else {
    const baseNorm = keys.map((key) => toNorm(schema, key, initialFull[key]));
    for (let i = 0; i < args.particles; i += 1) {
      const localSearch = args.league && i > 0 && i % 5 !== 0;
      positions.push(i === 0
        ? [...baseNorm]
        : localSearch
          ? baseNorm.map((x) => Math.min(1, Math.max(0, x + rng.uniform(-0.08, 0.08))))
          : Array.from({ length: dim }, () => rng.next()));
      velocities.push(Array.from(
        { length: dim },
        () => rng.uniform(args.league ? -0.04 : -0.15, args.league ? 0.04 : 0.15),
      ));
    }
    pbestPos = positions.map((p) => [...p]);
    pbestFit = Array(args.particles).fill(-Infinity);
    gbestPos = [...positions[0]];
  }

  function buildFull(position) {
    const full = { ...initialFull };
    for (let i = 0; i < keys.length; i += 1) full[keys[i]] = fromNorm(schema, keys[i], position[i]);
    return repairValues(schema, full);
  }

  const trainPoolPath = path.join(poolsDir, "train.json");
  const trainSchedulePath = path.join(poolsDir, "train_schedule.json");
  let train;
  if (checkpoint) {
    const savedSchedule = readJson(trainSchedulePath);
    const actualMatches = Array.isArray(savedSchedule) ? savedSchedule.length : savedSchedule.schedule.length;
    train = { poolPath: trainPoolPath, schedulePath: trainSchedulePath, matches: actualMatches, seedOffset: args.seedOffset };
  } else {
    train = prepareEvaluation(args, schemaDefaults, schema, poolsDir, "train", args.opponentPoolSize, args.matches, args.seed * 1009 + 13, true);
    train.seedOffset = args.seedOffset;
  }

  console.log(`[PSO] dim=${dim} groups=${args.groups} topology=${topology} particles=${args.particles} generations=${args.generations} matches=${train.matches} opponents=${args.opponentPoolSize}`);
  console.log(`[PSO] out_dir=${outDir} resume_from_generation=${nextGeneration + 1}`);
  const evaluator = new Evaluator(args);

  function saveCheckpoint() {
    atomicWriteJson(path.join(outDir, "checkpoint.json"), {
      version: 1,
      keys,
      positions,
      velocities,
      pbestPos,
      pbestFit,
      gbestFit,
      gbestPos,
      gbestMetrics,
      bestParticle,
      noImprove,
      history,
      archive,
      nextGeneration,
      rngState: rng.state >>> 0,
      initialFull,
      train: { matches: train.matches, opponentPoolSize: args.opponentPoolSize },
      league: args.league,
      trainOptions: {
        matches: train.matches,
        opponentPoolSize: args.opponentPoolSize,
        seed: args.seed,
        seedOffset: args.seedOffset,
      },
    });
    atomicWriteJson(path.join(outDir, "history.json"), history, true);
    atomicWriteJson(path.join(outDir, "best_params.json"), buildFull(gbestPos), true);
  }

  try {
    for (let generation = nextGeneration; generation < args.generations; generation += 1) {
      const generationStarted = Date.now();
      const fulls = positions.map(buildFull);
      const results = await evaluateMany(evaluator, fulls, args.workers, train);
      const fits = results.map((result) => result.metrics.fitness);
      let generationBest = 0;
      for (let i = 1; i < fits.length; i += 1) if (fits[i] > fits[generationBest]) generationBest = i;
      for (let i = 0; i < args.particles; i += 1) {
        if (fits[i] > pbestFit[i]) {
          pbestFit[i] = fits[i];
          pbestPos[i] = [...positions[i]];
        }
      }
      if (fits[generationBest] > gbestFit) {
        gbestFit = fits[generationBest];
        gbestPos = [...positions[generationBest]];
        gbestMetrics = results[generationBest].metrics;
        bestParticle = generationBest;
        noImprove = 0;
      } else {
        noImprove += 1;
      }
      addArchive(archive, fulls[generationBest], fits[generationBest], generation + 1, "generation_best");
      addArchive(archive, buildFull(gbestPos), gbestFit, generation + 1, "global_best");
      const fraction = generation / Math.max(1, args.generations - 1);
      const w = args.wStart + (args.wEnd - args.wStart) * fraction;
      const meanFitness = fits.reduce((a, b) => a + b, 0) / fits.length;
      history.push({
        generation: generation + 1,
        w,
        train_pool_file: train.poolPath,
        train_schedule_file: train.schedulePath,
        gbest_fitness: gbestFit,
        generation_best_fitness: fits[generationBest],
        mean_fitness: meanFitness,
        gbest_metrics: gbestMetrics,
        fitnesses: fits,
      });
      console.log(`[gen ${String(generation + 1).padStart(3, "0")}/${args.generations}] best=${gbestFit.toFixed(5)} gen=${fits[generationBest].toFixed(5)} mean=${meanFitness.toFixed(5)} win=${gbestMetrics.win_rate.toFixed(3)} worst_role=${gbestMetrics.worst_role_rate.toFixed(3)} worst_map=${gbestMetrics.worst_map_rate.toFixed(3)} timeout=${gbestMetrics.timeout_rate.toFixed(3)} t=${((Date.now() - generationStarted) / 1000).toFixed(1)}s`);

      const stop = noImprove >= args.patience || generation === args.generations - 1;
      if (!stop) {
        for (let i = 0; i < args.particles; i += 1) {
          let socialBest = gbestPos;
          if (topology === "ring") {
            const left = (i - 1 + args.particles) % args.particles;
            const right = (i + 1) % args.particles;
            const neighborhood = [i, left, right];
            const bestNeighbor = neighborhood.reduce((best, current) => pbestFit[current] > pbestFit[best] ? current : best, i);
            socialBest = pbestPos[bestNeighbor];
          }
          for (let d = 0; d < dim; d += 1) {
            let velocity = w * velocities[i][d]
              + args.c1 * rng.next() * (pbestPos[i][d] - positions[i][d])
              + args.c2 * rng.next() * (socialBest[d] - positions[i][d]);
            velocity = Math.max(-args.vmaxFrac, Math.min(args.vmaxFrac, velocity));
            let newPosition = positions[i][d] + velocity;
            if (newPosition < 0 || newPosition > 1) {
              newPosition = Math.min(1, Math.max(0, newPosition));
              velocity *= -0.5;
            }
            positions[i][d] = newPosition;
            velocities[i][d] = velocity;
          }
        }
      }
      nextGeneration = generation + 1;
      saveCheckpoint();
      if (stop) {
        if (noImprove >= args.patience) console.log(`[PSO] early stop: patience=${args.patience}`);
        break;
      }
    }

    const trainingBestFull = buildFull(gbestPos);
    atomicWriteJson(path.join(outDir, "training_best_params.json"), trainingBestFull, true);
    let selectedFull = trainingBestFull;
    let selectedMetrics = gbestMetrics;
    let selectionSource = "training";
    let validationSummary = null;

    if (args.validateMatches > 0) {
      const validationPoolSize = args.validationOpponentPoolSize > 0 ? args.validationOpponentPoolSize : args.opponentPoolSize;
      const validation = prepareEvaluation(args, schemaDefaults, schema, poolsDir, "validation", validationPoolSize, args.validateMatches, args.seed + 900000 + args.validateSeedOffset, false);
      validation.seedOffset = args.validateSeedOffset;
      const candidates = archive.slice(0, args.topK).map((entry) => ({ params: entry.params, source: entry.source, trainingFitness: entry.fitness }));
      candidates.push({ params: trainingBestFull, source: "training_best", trainingFitness: gbestFit });
      candidates.push({ params: repairValues(schema, { ...schemaDefaults }), source: "schema_baseline", trainingFitness: null });
      if (args.league) candidates.unshift({ params: initialFull, source: "champion", trainingFitness: null });
      const unique = [];
      const seen = new Set();
      for (const candidate of candidates) {
        const id = JSON.stringify(candidate.params);
        if (!seen.has(id)) {
          seen.add(id);
          unique.push(candidate);
        }
      }
      console.log(`[validation] candidates=${unique.length} matches=${validation.matches} opponent_slots=${validationPoolSize}`);
      const validationResults = await evaluateMany(evaluator, unique.map((candidate) => candidate.params), args.workers, validation);
      let bestIndex = 0;
      for (let i = 1; i < validationResults.length; i += 1) {
        if (validationResults[i].metrics.fitness > validationResults[bestIndex].metrics.fitness) bestIndex = i;
      }
      selectedFull = unique[bestIndex].params;
      selectedMetrics = validationResults[bestIndex].metrics;
      selectionSource = unique[bestIndex].source;
      validationSummary = {
        matches: validation.matches,
        seed_offset: args.validateSeedOffset,
        opponent_pool_size: validationPoolSize,
        selected_index: bestIndex,
        selected_source: selectionSource,
        candidates: unique.map((candidate, index) => ({
          index,
          source: candidate.source,
          training_fitness: candidate.trainingFitness,
          validation_metrics: validationResults[index].metrics,
        })),
      };
      atomicWriteJson(path.join(outDir, "validation.json"), validationSummary, true);
      console.log(`[validation] selected=${selectionSource} fitness=${selectedMetrics.fitness.toFixed(5)} win=${selectedMetrics.win_rate.toFixed(3)}`);
    }

    let testSummary = null;
    let deployableFull = selectedFull;
    let deployableSource = selectionSource;
    if (args.testMatches > 0) {
      const testPoolSize = args.testOpponentPoolSize > 0 ? args.testOpponentPoolSize : args.opponentPoolSize;
      const test = prepareEvaluation(args, schemaDefaults, schema, poolsDir, "test", testPoolSize, args.testMatches, args.seed + 1700000 + args.testSeedOffset, true);
      test.seedOffset = args.testSeedOffset;
      const baselineFull = args.league ? initialFull : repairValues(schema, { ...schemaDefaults });
      console.log(`[test] selected vs ${args.league ? "champion" : "schema baseline"}, matches=${test.matches} opponents=${testPoolSize}`);
      const testResults = await evaluateMany(evaluator, [selectedFull, baselineFull], args.workers, test);
      const [candidate, incumbent] = testResults.map(r => r.metrics);
      const comparison = compareMetrics(
        candidate,
        incumbent,
        testResults[0].payload.left_results,
        testResults[1].payload.left_results,
      );
      const passes = args.league && candidate.win_rate >= incumbent.win_rate + 0.02 &&
        candidate.fitness > incumbent.fitness &&
        candidate.worst_role_rate >= incumbent.worst_role_rate - 0.05 &&
        candidate.worst_map_rate >= incumbent.worst_map_rate - 0.05 &&
        candidate.timeout_rate <= incumbent.timeout_rate + 0.01;
      if (args.league) {
        deployableFull = passes ? selectedFull : initialFull;
        deployableSource = passes ? selectionSource : "champion";
        atomicWriteJson(path.join(outDir, "recommended.json"), deployableFull, true);
        console.log("[league] recommendation=" + (passes ? "candidate" : "champion"));
      }
      testSummary = {
        baseline: args.league ? "champion" : "schema",
        promoted: args.league ? passes : null,
        recommended_source: args.league ? deployableSource : null,
        matches: test.matches,
        seed_offset: args.testSeedOffset,
        opponent_pool_size: testPoolSize,
        selected_metrics: testResults[0].metrics,
        baseline_metrics: testResults[1].metrics,
        comparison,
      };
      atomicWriteJson(path.join(outDir, "test.json"), testSummary, true);
      console.log(`[test] selected_win=${testResults[0].metrics.win_rate.toFixed(3)} baseline_win=${testResults[1].metrics.win_rate.toFixed(3)} delta=${testSummary.comparison.win_rate_difference.toFixed(3)}`);
    }

    atomicWriteJson(path.join(outDir, "selected_params.json"), selectedFull, true);
    atomicWriteJson(path.join(outDir, "best_params.json"), deployableFull, true);
    const summary = {
      dim,
      keys,
      groups: args.groups,
      league: Boolean(args.league),
      fitness_mode: gbestMetrics ? gbestMetrics.fitness_mode : null,
      init_params: args.initParams || null,
      particles: args.particles,
      generations: args.generations,
      completed_generations: history.length,
      train_matches: train.matches,
      topology,
      opponent_pool_size: args.opponentPoolSize,
      training_best_fitness: gbestFit,
      training_best_metrics: gbestMetrics,
      training_best_particle: bestParticle,
      selection_source: selectionSource,
      selected_metrics: selectedMetrics,
      recommended_source: deployableSource,
      recommended_metrics: testSummary ? testSummary[
        deployableSource === "champion" && args.league ? "baseline_metrics" : "selected_metrics"
      ] : selectedMetrics,
      validation: validationSummary,
      test: testSummary,
    };
    atomicWriteJson(path.join(outDir, "summary.json"), summary, true);
    atomicWriteJson(path.join(outDir, "checkpoint.json"), {
      version: 1,
      keys,
      positions,
      velocities,
      pbestPos,
      pbestFit,
      gbestFit,
      gbestPos,
      gbestMetrics,
      bestParticle,
      noImprove,
      history,
      archive,
      nextGeneration,
      rngState: rng.state >>> 0,
      initialFull,
      train: { matches: train.matches, opponentPoolSize: args.opponentPoolSize },
      league: args.league,
      trainOptions: {
        matches: train.matches,
        opponentPoolSize: args.opponentPoolSize,
        seed: args.seed,
        seedOffset: args.seedOffset,
      },
    });
    console.log(`[PSO] DONE selection=${selectionSource} recommended=${deployableSource} best_params=${path.join(outDir, "best_params.json")}`);
    return 0;
  } finally {
    evaluator.close();
  }
}

if (require.main === module) {
  main(process.argv.slice(2)).then((code) => {
    process.exitCode = code;
  }).catch((error) => {
    console.error(`[PSO] ERROR ${error.stack || error.message}`);
    process.exitCode = 1;
  });
}

module.exports = {
  RNG,
  makeBalancedSchedule,
  makeLeagueOpponentPool,
  makeLeagueSchedule,
  repairValues,
  metrics,
  compareMetrics,
  main,
};
