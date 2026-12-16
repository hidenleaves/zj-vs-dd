#!/usr/bin/env python3
"""Minimal PSO trainer for Xuanling AI parameters.

The trainer is pure Python standard library; it launches Godot headless workers
which evaluate candidate parameter JSON files with benchmark_ai_shard.gd.

Smoke example:
    python tools/xuanling_pso.py --particles 8 --generations 2 --matches 30 \
        --groups profile,role,utility,xuanling --workers 2 --out-dir tools/pso_runs/smoke

Full staged example:
    python tools/xuanling_pso.py --particles 40 --generations 80 --matches 150 \
        --groups profile,role,utility,intent,threat,vulnerable,master,habit,xuanling \
        --workers 4 --out-dir tools/pso_runs/stage1
"""
from __future__ import annotations

import argparse
import json
import math
import os
import random
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_REPO = SCRIPT_DIR.parent
DEFAULT_SCHEMA = SCRIPT_DIR / "xuanling_params_schema.json"
DEFAULT_GODOT = Path(r"C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe")


def load_schema(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    params = data.get("params")
    if not isinstance(params, dict) or not params:
        raise ValueError(f"Schema has no params: {path}")
    return params


def selected_keys(schema: dict, groups_arg: str) -> list[str]:
    if groups_arg.strip().lower() in ("all", "*", ""):
        wanted = None
    else:
        wanted = {g.strip() for g in groups_arg.split(",") if g.strip()}
    keys = []
    for key, info in schema.items():
        if not bool(info.get("optimize", True)):
            continue
        if wanted is not None and info.get("group") not in wanted:
            continue
        keys.append(key)
    if not keys:
        raise ValueError(f"No optimizable parameters selected by groups={groups_arg!r}")
    return keys


def base_params(schema: dict) -> dict:
    out = {}
    for key, info in schema.items():
        value = info["default"]
        typ = info.get("type", "float")
        if typ == "int":
            value = int(value)
        elif typ == "bool":
            value = bool(value)
        else:
            value = float(value)
        out[key] = value
    return out


def to_norm(schema: dict, key: str, value: float) -> float:
    info = schema[key]
    lo = float(info["min"])
    hi = float(info["max"])
    if hi <= lo:
        return 0.0
    return min(1.0, max(0.0, (float(value) - lo) / (hi - lo)))


def from_norm(schema: dict, key: str, norm: float) -> float:
    info = schema[key]
    lo = float(info["min"])
    hi = float(info["max"])
    value = lo + min(1.0, max(0.0, norm)) * (hi - lo)
    if info.get("type") == "int":
        return int(round(value))
    return value


def repair_values(schema: dict, values: dict) -> dict:
    """Clamp/reorder coupled fields before sending to GDScript."""
    for key, info in schema.items():
        if key not in values:
            continue
        lo, hi = float(info["min"]), float(info["max"])
        value = values[key]
        if info.get("type") == "int":
            value = int(round(min(hi, max(lo, float(value)))))
        elif info.get("type") == "bool":
            value = bool(value)
        else:
            value = float(min(hi, max(lo, float(value))))
        values[key] = value
    if values.get("profile.decision_max", 0) < values.get("profile.decision_min", 0):
        values["profile.decision_max"] = values["profile.decision_min"]
    if values.get("role.ideal_max", 0) <= values.get("role.ideal_min", 0):
        values["role.ideal_max"] = min(float(schema["role.ideal_max"]["max"]),
                                       values["role.ideal_min"] + 1.0)
    if values.get("xuanling.ranged_gap_max", 0) <= values.get("xuanling.ranged_gap_min", 0):
        values["xuanling.ranged_gap_max"] = min(float(schema["xuanling.ranged_gap_max"]["max"]),
                                                values["xuanling.ranged_gap_min"] + 1.0)
    buckets = ["habit.distance_bucket_0", "habit.distance_bucket_1",
               "habit.distance_bucket_2", "habit.distance_bucket_3"]
    for i in range(1, len(buckets)):
        if buckets[i] in values and buckets[i - 1] in values:
            if values[buckets[i]] < values[buckets[i - 1]]:
                values[buckets[i]] = values[buckets[i - 1]]
    return values


def make_opponent_pool(schema: dict, defaults: dict, size: int,
                       rng: random.Random, include_anchor: bool = True) -> list[dict]:
    """Generate one randomized script-opponent pool for a generation.

    Config 0 can be the fixed schema-default anchor (legacy master behaviour);
    remaining slots are varied scripted opponents with randomized profile,
    reaction latency, defensive/offensive weights and reaction biases.
    """
    size = max(1, size)
    pool: list[dict] = []
    if include_anchor:
        pool.append(dict(defaults))
    styles = ["balanced", "aggressive", "defensive", "zoner", "brawler", "erratic"]
    while len(pool) < size:
        cfg = dict(defaults)
        style = rng.choice(styles)
        if style == "aggressive":
            vals = {
                "defense": rng.uniform(0.35, 0.65),
                "combo": rng.uniform(0.55, 0.90),
                "punish": rng.uniform(0.40, 0.85),
                "mistake": rng.uniform(0.08, 0.22),
                "habit": rng.uniform(0.10, 0.60),
                "aggression": rng.uniform(0.75, 0.95),
            }
        elif style == "defensive":
            vals = {
                "defense": rng.uniform(0.75, 0.95),
                "combo": rng.uniform(0.35, 0.75),
                "punish": rng.uniform(0.45, 0.85),
                "mistake": rng.uniform(0.05, 0.18),
                "habit": rng.uniform(0.20, 0.70),
                "aggression": rng.uniform(0.30, 0.55),
            }
        elif style == "zoner":
            vals = {
                "defense": rng.uniform(0.50, 0.80),
                "combo": rng.uniform(0.40, 0.85),
                "punish": rng.uniform(0.35, 0.75),
                "mistake": rng.uniform(0.08, 0.20),
                "habit": rng.uniform(0.15, 0.65),
                "aggression": rng.uniform(0.45, 0.70),
            }
        elif style == "brawler":
            vals = {
                "defense": rng.uniform(0.40, 0.70),
                "combo": rng.uniform(0.70, 0.95),
                "punish": rng.uniform(0.55, 0.90),
                "mistake": rng.uniform(0.05, 0.18),
                "habit": rng.uniform(0.15, 0.65),
                "aggression": rng.uniform(0.70, 0.92),
            }
        elif style == "erratic":
            vals = {
                "defense": rng.uniform(0.30, 0.85),
                "combo": rng.uniform(0.30, 0.90),
                "punish": rng.uniform(0.20, 0.75),
                "mistake": rng.uniform(0.15, 0.35),
                "habit": rng.uniform(0.05, 0.40),
                "aggression": rng.uniform(0.35, 0.85),
            }
        else:
            vals = {
                "defense": rng.uniform(0.45, 0.85),
                "combo": rng.uniform(0.45, 0.90),
                "punish": rng.uniform(0.30, 0.80),
                "mistake": rng.uniform(0.06, 0.22),
                "habit": rng.uniform(0.10, 0.60),
                "aggression": rng.uniform(0.45, 0.80),
            }
        for key, value in vals.items():
            cfg[f"behavior.{key}"] = value
        cfg["behavior.reaction"] = rng.randint(9, 20)
        dmin = rng.randint(4, 12)
        cfg["behavior.decision_min"] = dmin
        cfg["behavior.decision_max"] = min(18, dmin + rng.randint(1, 7))
        # Small coherent perturbations around schema defaults for scoring constants.
        for key, info in schema.items():
            group = info.get("group")
            if group == "utility":
                span = float(info["max"]) - float(info["min"])
                value = float(info["default"]) + rng.uniform(-0.15, 0.15) * span
                cfg[key] = value
            elif group == "master":
                if "roll" in key or "chance" in key:
                    cfg[key] = rng.uniform(0.45, 1.0)
                else:
                    span = float(info["max"]) - float(info["min"])
                    cfg[key] = float(info["default"]) + rng.uniform(-0.10, 0.10) * span
            elif group == "reaction":
                if key.endswith(".guard_prob_scale") or key.endswith(".jump_prob_scale"):
                    cfg[key] = rng.uniform(0.65, 1.35)
                else:
                    cfg[key] = rng.uniform(-0.12, 0.12)
            elif group in ("habit", "threat", "vulnerable") and info.get("optimize", True):
                span = float(info["max"]) - float(info["min"])
                cfg[key] = float(info["default"]) + rng.uniform(-0.10, 0.10) * span
        cfg["intent.guard_hold_frames"] = rng.randint(6, 24)
        # Slightly vary Xuanling's own role profile when it appears as mirror opponent.
        if "role.ideal_min" in cfg and "role.ideal_max" in cfg:
            cfg["role.ideal_min"] = float(cfg["role.ideal_min"]) + rng.uniform(-20.0, 20.0)
            cfg["role.ideal_max"] = float(cfg["role.ideal_max"]) + rng.uniform(-35.0, 35.0)
        for key in ["role.approach_bias", "role.retreat_bias", "role.dash_bias",
                    "role.attack_bias", "role.skill_bias", "role.ranged_bias",
                    "role.ultimate_bias"]:
            if key in cfg:
                cfg[key] = float(cfg[key]) + rng.uniform(-0.05, 0.05)
        pool.append(repair_values(schema, cfg))
    return pool


def write_opponent_pool(path: Path, pool: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(pool, ensure_ascii=False), encoding="utf-8")


class Evaluator:
    def __init__(self, args, schema: dict):
        self.args = args
        self.schema = schema
        self.repo = Path(args.repo).resolve()
        self.godot = Path(args.godot)
        if not self.godot.exists():
            raise FileNotFoundError(f"Godot executable not found: {self.godot}")
        self.tmp_root = Path(tempfile.mkdtemp(prefix="xuanling_pso_"))
        self.counter = 0
        self.counter_lock = threading.Lock()

    def close(self):
        shutil.rmtree(self.tmp_root, ignore_errors=True)

    def evaluate(self, full_params: dict, seed_offset: int | None = None,
                 opponent_pool_path: str | None = None) -> dict:
        # Each worker gets its own file to avoid races.
        with self.counter_lock:
            self.counter += 1
            file_id = self.counter
        path = self.tmp_root / f"candidate_{file_id}.json"
        path.write_text(json.dumps(full_params, ensure_ascii=False), encoding="utf-8")
        offset = self.args.seed_offset if seed_offset is None else seed_offset
        cmd = [
            str(self.godot), "--headless", "--audio-driver", "Dummy",
            "--script", "res://tests/benchmark_ai_shard.gd", "--",
            f"--left={self.args.level}",
            f"--right={self.args.level}",
            "--mode=xuanling",
            "--map=all",
            f"--matches={self.args.matches}",
            f"--max-frames={self.args.max_frames}",
            f"--seed-offset={offset}",
            f"--left-params={path.as_posix()}",
        ]
        if opponent_pool_path:
            cmd.append(f"--right-params-pool={opponent_pool_path}")
        started = time.time()
        try:
            proc = subprocess.run(
                cmd,
                cwd=str(self.repo),
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=self.args.timeout,
            )
        except subprocess.TimeoutExpired as exc:
            raise RuntimeError(f"Godot evaluation timed out after {self.args.timeout}s") from exc
        elapsed = time.time() - started
        if proc.returncode != 0:
            raise RuntimeError(
                f"Godot exited {proc.returncode}\nSTDOUT:\n{proc.stdout[-2000:]}\n"
                f"STDERR:\n{proc.stderr[-2000:]}"
            )
        payload = None
        for line in proc.stdout.splitlines():
            if line.startswith("AI_SHARD_RESULT "):
                payload = json.loads(line[len("AI_SHARD_RESULT "):])
                break
        if payload is None:
            raise RuntimeError(
                f"No AI_SHARD_RESULT in Godot output\nSTDOUT:\n{proc.stdout[-2000:]}\n"
                f"STDERR:\n{proc.stderr[-2000:]}"
            )
        metrics = self._metrics(payload, elapsed)
        return {"payload": payload, "metrics": metrics}

    @staticmethod
    def _metrics(payload: dict, elapsed: float) -> dict:
        matches = max(1, int(payload.get("matches", 0)))
        left_wins = int(payload.get("left_wins", 0))
        right_wins = int(payload.get("right_wins", 0))
        draws = int(payload.get("draws", 0))
        timeouts = int(payload.get("timeouts", 0))
        win_rate = left_wins / matches
        map_rates = []
        for entry in payload.get("map_stats", {}).values():
            m = int(entry.get("matches", 0))
            if m > 0:
                map_rates.append(int(entry.get("left_wins", 0)) / m)
        avg_map = sum(map_rates) / len(map_rates) if map_rates else win_rate
        left_damage = float(payload.get("left_damage", 0))
        right_damage = float(payload.get("right_damage", 0))
        damage_adv = max(-1.0, min(1.0, (left_damage - right_damage) / (100.0 * matches)))
        timeout_rate = timeouts / matches
        draw_rate = draws / matches
        role_rates = {}
        for key, entry in payload.get("role_pairs", {}).items():
            m = int(entry.get("matches", 0))
            if m > 0:
                role_rates[str(key)] = int(entry.get("left_wins", 0)) / m
        worst_role = min(role_rates.values()) if role_rates else win_rate
        worst_map = min(map_rates) if map_rates else avg_map
        fitness = (
            0.55 * win_rate
            + 0.15 * avg_map
            + 0.10 * worst_map
            + 0.10 * worst_role
            + 0.10 * damage_adv
            - 0.10 * (timeout_rate + draw_rate)
        )
        return {
            "fitness": fitness,
            "win_rate": win_rate,
            "avg_map_rate": avg_map,
            "worst_map_rate": worst_map,
            "worst_role_rate": worst_role,
            "damage_adv": damage_adv,
            "timeout_rate": timeout_rate,
            "draw_rate": draw_rate,
            "left_wins": left_wins,
            "right_wins": right_wins,
            "draws": draws,
            "timeouts": timeouts,
            "matches": matches,
            "left_damage": left_damage,
            "right_damage": right_damage,
            "role_rates": role_rates,
            "map_rates": map_rates,
            "map_stats": payload.get("map_stats", {}),
            "right_params_pool_size": payload.get("right_params_pool_size", 0),
            "elapsed_sec": round(elapsed, 3),
        }


def evaluate_many(evaluator: Evaluator, full_param_dicts: list[dict],
                  workers: int, seed_offset: int | None = None,
                  opponent_pool_path: str | None = None) -> list[dict]:
    results: list[dict | None] = [None] * len(full_param_dicts)
    with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        futures = {
            pool.submit(evaluator.evaluate, params, seed_offset, opponent_pool_path): i
            for i, params in enumerate(full_param_dicts)
        }
        for future in as_completed(futures):
            idx = futures[future]
            results[idx] = future.result()
    return [r for r in results if r is not None]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Minimal PSO trainer for Xuanling AI")
    parser.add_argument("--repo", default=os.environ.get("ZJDD_REPO", str(DEFAULT_REPO)))
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", str(DEFAULT_GODOT)))
    parser.add_argument("--schema", default=str(DEFAULT_SCHEMA))
    parser.add_argument("--groups", default="all",
                        help="Comma-separated schema groups, or 'all'")
    parser.add_argument("--particles", type=int, default=40)
    parser.add_argument("--generations", type=int, default=80)
    parser.add_argument("--matches", type=int, default=100,
                        help="Matches per candidate; 30 gives balanced 5 opponents x 6 maps")
    parser.add_argument("--workers", type=int, default=min(4, os.cpu_count() or 1))
    parser.add_argument("--max-frames", type=int, default=7200)
    parser.add_argument("--level", type=int, default=4, help="Fixed AI difficulty index")
    parser.add_argument("--seed", type=int, default=20261215)
    parser.add_argument("--seed-offset", type=int, default=0)
    parser.add_argument("--w-start", type=float, default=0.9)
    parser.add_argument("--w-end", type=float, default=0.4)
    parser.add_argument("--c1", type=float, default=1.5)
    parser.add_argument("--c2", type=float, default=1.5)
    parser.add_argument("--vmax-frac", type=float, default=0.20)
    parser.add_argument("--topology", choices=["auto", "global", "ring"], default="auto")
    parser.add_argument("--patience", type=int, default=20)
    parser.add_argument("--timeout", type=float, default=600.0)
    parser.add_argument("--out-dir", default="")
    parser.add_argument("--validate-matches", type=int, default=0,
                        help="If >0, re-evaluate best params on a held-out seed offset")
    parser.add_argument("--validate-seed-offset", type=int, default=100000)
    parser.add_argument("--opponent-pool-size", type=int, default=6,
                        help="Random script opponents per generation (includes fixed anchor)")
    parser.add_argument("--validation-opponent-pool-size", type=int, default=0,
                        help="Random opponents for held-out validation; 0 uses --opponent-pool-size")
    args = parser.parse_args(argv)

    schema = load_schema(Path(args.schema))
    keys = selected_keys(schema, args.groups)
    defaults_full = base_params(schema)
    dim = len(keys)
    topology = args.topology
    if topology == "auto":
        topology = "ring" if dim > 80 else "global"

    out_dir = Path(args.out_dir) if args.out_dir else (
        SCRIPT_DIR / "pso_runs" / time.strftime("run-%Y%m%d-%H%M%S"))
    out_dir.mkdir(parents=True, exist_ok=True)
    print(f"[PSO] dim={dim} groups={args.groups} topology={topology} "
          f"particles={args.particles} generations={args.generations} matches={args.matches} "
          f"opponent_pool={args.opponent_pool_size}")
    print(f"[PSO] out_dir={out_dir}")
    sys.stdout.flush()

    # One particle starts at the schema defaults so the run begins at a valid baseline.
    base_norm = [to_norm(schema, k, defaults_full[k]) for k in keys]

    rng = random.Random(args.seed)
    positions: list[list[float]] = []
    velocities: list[list[float]] = []
    for i in range(args.particles):
        if i == 0:
            pos = list(base_norm)
        else:
            pos = [rng.random() for _ in range(dim)]
        positions.append(pos)
        velocities.append([rng.uniform(-0.15, 0.15) for _ in range(dim)])

    pbest_pos = [list(p) for p in positions]
    pbest_fit = [-math.inf] * args.particles
    pbest_metrics: list[dict | None] = [None] * args.particles
    gbest_fit = -math.inf
    gbest_pos = list(positions[0])
    gbest_metrics: dict | None = None
    history = []
    best_particle = 0
    no_improve = 0
    evaluator = Evaluator(args, schema)

    def build_full(pos: list[float]) -> dict:
        full = dict(defaults_full)
        for k, n in zip(keys, pos):
            full[k] = from_norm(schema, k, n)
        # Keep non-selected coupled fields consistent too.
        full = repair_values(schema, full)
        return full

    try:
        pools_dir = out_dir / "opponent_pools"
        pools_dir.mkdir(parents=True, exist_ok=True)
        for gen in range(args.generations):
            gen_start = time.time()
            pool_rng = random.Random(args.seed * 1009 + gen * 7919 + 13)
            opponent_pool = make_opponent_pool(
                schema, defaults_full, args.opponent_pool_size, pool_rng, include_anchor=True)
            pool_path = pools_dir / f"gen_{gen + 1:03d}.json"
            write_opponent_pool(pool_path, opponent_pool)
            fulls = [build_full(p) for p in positions]
            results = evaluate_many(
                evaluator, fulls, args.workers, opponent_pool_path=pool_path.as_posix())
            fits = [float(r["metrics"]["fitness"]) for r in results]
            gen_best_idx = max(range(args.particles), key=lambda i: fits[i])
            for i in range(args.particles):
                if fits[i] > pbest_fit[i]:
                    pbest_fit[i] = fits[i]
                    pbest_pos[i] = list(positions[i])
                    pbest_metrics[i] = results[i]["metrics"]
            if fits[gen_best_idx] > gbest_fit:
                gbest_fit = fits[gen_best_idx]
                gbest_pos = list(positions[gen_best_idx])
                gbest_metrics = results[gen_best_idx]["metrics"]
                best_particle = gen_best_idx
                no_improve = 0
            else:
                no_improve += 1
            frac = gen / max(1, args.generations - 1)
            w = args.w_start + (args.w_end - args.w_start) * frac
            mean_fit = sum(fits) / len(fits)
            gen_metrics = gbest_metrics or {}
            print(f"[gen {gen + 1:03d}/{args.generations}] best_fit={gbest_fit:.5f} "
                  f"gen_best={fits[gen_best_idx]:.5f} mean={mean_fit:.5f} "
                  f"win={gen_metrics.get('win_rate', 0):.3f} "
                  f"map={gen_metrics.get('avg_map_rate', 0):.3f} "
                  f"worst_role={gen_metrics.get('worst_role_rate', 0):.3f} "
                  f"worst_map={gen_metrics.get('worst_map_rate', 0):.3f} "
                  f"timeout={gen_metrics.get('timeout_rate', 0):.3f} "
                  f"pool={len(opponent_pool)} "
                  f"t={time.time() - gen_start:.1f}s w={w:.3f}")
            sys.stdout.flush()
            history.append({
                "generation": gen + 1,
                "w": w,
                "opponent_pool_file": pool_path.as_posix(),
                "opponent_pool_size": len(opponent_pool),
                "gbest_fitness": gbest_fit,
                "generation_best_fitness": fits[gen_best_idx],
                "mean_fitness": mean_fit,
                "gbest_metrics": gbest_metrics,
                "fitnesses": fits,
            })
            if no_improve >= args.patience:
                print(f"[PSO] early stop: patience={args.patience} reached")
                break

            # Update velocities after the last generation as well is unnecessary; skip if last.
            if gen == args.generations - 1:
                break
            vmax = args.vmax_frac
            for i in range(args.particles):
                if topology == "ring":
                    left = (i - 1) % args.particles
                    right = (i + 1) % args.particles
                    nb = max((i, left, right), key=lambda j: pbest_fit[j])
                    social_best = pbest_pos[nb]
                else:
                    social_best = gbest_pos
                for d in range(dim):
                    r1 = rng.random()
                    r2 = rng.random()
                    vel = (w * velocities[i][d]
                           + args.c1 * r1 * (pbest_pos[i][d] - positions[i][d])
                           + args.c2 * r2 * (social_best[d] - positions[i][d]))
                    vel = max(-vmax, min(vmax, vel))
                    new_pos = positions[i][d] + vel
                    if new_pos < 0.0 or new_pos > 1.0:
                        new_pos = min(1.0, max(0.0, new_pos))
                        vel = -0.5 * vel
                    positions[i][d] = new_pos
                    velocities[i][d] = vel

        best_full = build_full(gbest_pos)
        (out_dir / "best_params.json").write_text(
            json.dumps(best_full, ensure_ascii=False, indent=2), encoding="utf-8")
        (out_dir / "history.json").write_text(
            json.dumps(history, ensure_ascii=False, indent=2), encoding="utf-8")
        summary = {
            "dim": dim,
            "keys": keys,
            "groups": args.groups,
            "particles": args.particles,
            "generations": args.generations,
            "matches": args.matches,
            "topology": topology,
            "opponent_pool_size": args.opponent_pool_size,
            "best_fitness": gbest_fit,
            "best_metrics": gbest_metrics,
            "best_particle": best_particle,
            "completed_generations": len(history),
        }
        if args.validate_matches > 0:
            val_pool_size = args.validation_opponent_pool_size if args.validation_opponent_pool_size > 0 \
                else args.opponent_pool_size
            val_rng = random.Random(args.seed + 900000 + args.validate_seed_offset)
            val_pool = make_opponent_pool(
                schema, defaults_full, val_pool_size, val_rng, include_anchor=False)
            val_pool_path = pools_dir / "validation.json"
            write_opponent_pool(val_pool_path, val_pool)
            print(f"[PSO] validating best on seed_offset={args.validate_seed_offset} "
                  f"matches={args.validate_matches} heldout_opponents={len(val_pool)}")
            sys.stdout.flush()
            old_matches = args.matches
            args.matches = args.validate_matches
            val = evaluator.evaluate(
                best_full, seed_offset=args.validate_seed_offset,
                opponent_pool_path=val_pool_path.as_posix())
            args.matches = old_matches
            summary["validation_seed_offset"] = args.validate_seed_offset
            summary["validation_matches"] = args.validate_matches
            summary["validation_opponent_pool_file"] = val_pool_path.as_posix()
            summary["validation_opponent_pool_size"] = len(val_pool)
            summary["validation_metrics"] = val["metrics"]
            print(f"[PSO] validation fitness={val['metrics']['fitness']:.5f} "
                  f"win={val['metrics']['win_rate']:.3f} "
                  f"map={val['metrics']['avg_map_rate']:.3f} "
                  f"worst_role={val['metrics']['worst_role_rate']:.3f} "
                  f"worst_map={val['metrics']['worst_map_rate']:.3f} "
                  f"timeout={val['metrics']['timeout_rate']:.3f}")
        (out_dir / "summary.json").write_text(
            json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"[PSO] DONE best_fitness={gbest_fit:.5f} "
              f"win={(gbest_metrics or {}).get('win_rate', 0):.3f}")
        print(f"[PSO] best_params={out_dir / 'best_params.json'}")
        return 0
    finally:
        evaluator.close()


if __name__ == "__main__":
    raise SystemExit(main())
