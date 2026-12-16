#!/usr/bin/env python3
"""Build the flat JSON schema used by both GDScript and the PSO trainer.

Run from the repository root:
    python tools/build_xuanling_schema.py
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "tools" / "xuanling_params_schema.json"

PARAMS: dict[str, dict] = {}


def add(key: str, default, typ: str, lo, hi, group: str,
        optimize: bool = True, note: str = "") -> None:
    PARAMS[key] = {
        "default": default,
        "type": typ,
        "min": lo,
        "max": hi,
        "group": group,
        "optimize": optimize,
        "note": note,
    }


# ---------------------------------------------------------------- profile
add("profile.reaction", 1, "int", 1, 1, "profile", False,
    "固定反应力：1帧/60Hz≈17ms")
add("profile.decision_min", 5, "int", 3, 15, "profile")
add("profile.decision_max", 7, "int", 3, 20, "profile")
for k, d in [
    ("defense", 0.90), ("combo", 0.98), ("punish", 0.90),
    ("mistake", 0.02), ("habit", 0.85), ("aggression", 0.80),
]:
    lo, hi = 0.0, 1.0
    if k == "defense":
        lo = 0.35
    if k == "mistake":
        hi = 0.35
    add(f"profile.{k}", d, "float", lo, hi, "profile")

# ---------------------------------------------------------------- perfect guard
add("perfect.chance", 0.45, "float", 0.0, 1.0, "perfect",
    "基础完美防御尝试概率")
add("perfect.weight", 0.50, "float", 0.0, 1.0, "perfect",
    "防御力参数对完美防御概率的权重")

# ---------------------------------------------------------------- behavior
# Used only when an AI is configured with generic_profile=true (randomized
# opponent scripts). Not optimized by PSO; Xuanling keeps profile.reaction=1.
add("behavior.reaction", 6, "int", 3, 24, "behavior", False,
    "随机对手脚本的反应延迟")
add("behavior.decision_min", 5, "int", 3, 15, "behavior", False)
add("behavior.decision_max", 7, "int", 3, 20, "behavior", False)
for k, d in [
    ("defense", 0.90), ("combo", 0.98), ("punish", 0.90),
    ("mistake", 0.02), ("habit", 0.85), ("aggression", 0.80),
]:
    add(f"behavior.{k}", d, "float", 0.0, 1.0, "behavior", False,
        "随机对手脚本基础行为参数")

# ---------------------------------------------------------------- role
role_defaults = {
    "ideal_min": (92.0, 20.0, 300.0),
    "ideal_max": (210.0, 40.0, 400.0),
    "approach_bias": (0.02, -0.3, 0.3),
    "retreat_bias": (0.08, -0.3, 0.3),
    "dash_bias": (0.03, -0.3, 0.3),
    "attack_bias": (-0.04, -0.3, 0.3),
    "skill_bias": (0.12, -0.3, 0.3),
    "ranged_bias": (0.08, -0.3, 0.3),
    "ultimate_bias": (0.0, -0.3, 0.3),
}
for k, (d, lo, hi) in role_defaults.items():
    add(f"role.{k}", d, "float", lo, hi, "role")

# ---------------------------------------------------------------- utility
UTILITY = [
    ("approach_base", 0.42, 0.0, 1.0),
    ("approach_far_gap_scale", 420.0, 100.0, 800.0),
    ("approach_far_gap_cap", 0.30, 0.0, 1.0),
    ("approach_in_range_penalty", 0.16, 0.0, 0.5),
    ("approach_threat_penalty", 0.20, 0.0, 0.6),
    ("retreat_max_gap", 210.0, 50.0, 400.0),
    ("retreat_hp_weight", 0.22, 0.0, 0.6),
    ("retreat_threat_weight", 0.46, 0.0, 1.0),
    ("retreat_cap", 0.78, 0.0, 1.0),
    ("dash_base", 0.38, 0.0, 1.0),
    ("dash_far_threshold", 145.0, 50.0, 300.0),
    ("dash_far_gap_scale", 500.0, 100.0, 800.0),
    ("dash_far_gap_cap", 0.32, 0.0, 1.0),
    ("attack_reach_margin", 28.0, 0.0, 80.0),
    ("attack_base", 0.48, 0.0, 1.0),
    ("attack_aggression_weight", 0.34, 0.0, 1.0),
    ("attack_proximity_denom_margin", 30.0, 0.0, 100.0),
    ("attack_proximity_weight", 0.12, 0.0, 0.5),
    ("attack_vs_guard_penalty", 0.22, 0.0, 0.5),
    ("attack_punish_bonus_base", 0.22, 0.0, 0.5),
    ("attack_punish_bonus_vuln", 0.18, 0.0, 0.5),
    ("skill_energy_min", 50, 50, 100),
    ("skill_range_other_extra", 42.0, 0.0, 100.0),
    ("skill_base", 0.40, 0.0, 1.0),
    ("skill_vulnerable_weight", 0.08, 0.0, 0.4),
    ("ultimate_energy_min", 100, 50, 100),
    ("ultimate_reach_margin", 48.0, 0.0, 100.0),
    ("ultimate_base", 0.48, 0.0, 1.0),
    ("ultimate_aggression_weight", 0.15, 0.0, 0.5),
    ("ultimate_vulnerable_base", 0.12, 0.0, 0.5),
    ("ultimate_vulnerable_weight", 0.10, 0.0, 0.4),
    ("defense_habit_base", 0.78, 0.3, 1.2),
    ("defense_chance_cap", 0.98, 0.5, 1.0),
    ("defense_guard_score_base", 0.62, 0.0, 1.0),
    ("defense_guard_score_threat", 0.32, 0.0, 0.6),
    ("ranged_jump_gap_min", 78.0, 30.0, 160.0),
    ("ranged_jump_score_base", 0.48, 0.0, 1.0),
    ("ranged_jump_score_threat", 0.18, 0.0, 0.5),
    ("anticipation_reach_margin", 42.0, 0.0, 100.0),
    ("anticipation_base", 0.08, 0.03, 0.40),
    ("anticipation_defense_weight", 0.08, 0.03, 0.40),
    ("anticipation_guard_score", 0.36, 0.0, 1.0),
    ("wait_base", 0.08, 0.0, 0.4),
    ("threat_key_tick_div", 6, 1, 12),
    ("repeat_action_bonus", 0.06, 0.0, 0.2),
    ("mistake_noise_neg", 0.52, 0.0, 0.8),
    ("mistake_noise_pos", 0.68, 0.0, 0.8),
]
for k, d, lo, hi in UTILITY:
    add(f"utility.{k}", d, "int" if isinstance(d, int) and not isinstance(d, bool) else "float",
        lo, hi, "utility")

# ---------------------------------------------------------------- intent
INTENT = [
    ("guard_hold_frames", 12, 4, 30),
    ("dash_frames", 2, 1, 8),
    ("jump_frames", 2, 1, 8),
    ("attack_frames", 2, 1, 8),
    ("skill_frames", 2, 1, 8),
    ("ultimate_frames", 2, 1, 8),
    ("ranged_frames", 2, 1, 8),
    ("default_frames", 6, 1, 15),
]
for k, d, lo, hi in INTENT:
    add(f"intent.{k}", d, "int", lo, hi, "intent")

# ---------------------------------------------------------------- threat
THREAT = [
    ("age_before_start", 3, 0, 10),
    ("age_after_active", 2, 0, 10),
    ("reach_margin", 44.0, 0.0, 100.0),
    ("pre_start_base", 0.62, 0.0, 1.0),
    ("pre_start_rate", 0.035, 0.0, 0.2),
    ("pre_start_cap", 0.90, 0.0, 1.0),
    ("active_base", 1.0, 0.5, 1.5),
    ("active_window_pad", 3, 0, 12),
    ("active_min", 0.45, 0.0, 1.0),
    ("active_max", 1.0, 0.5, 1.5),
    ("default_reach", 58, 1, 200),
    ("default_start", 1, 1, 30),
    ("default_active", 1, 1, 60),
]
for k, d, lo, hi in THREAT:
    add(f"threat.{k}", d, "int" if isinstance(d, int) and not isinstance(d, bool) else "float",
        lo, hi, "threat", not k.startswith("default_"))

# ---------------------------------------------------------------- vulnerable
VULN = [
    ("stun_block", 1.0, 0.0, 1.0),
    ("down_rise", 0.65, 0.0, 1.0),
    ("recovery_pad", 12.0, 0.0, 30.0),
    ("recovery_divisor", 12.0, 1.0, 40.0),
    ("recovery_min", 0.35, 0.0, 1.0),
    ("recovery_max", 0.90, 0.0, 1.0),
    ("default_end", 24, 1, 60),
    ("default_start", 1, 1, 20),
    ("default_active", 1, 1, 40),
]
for k, d, lo, hi in VULN:
    add(f"vulnerable.{k}", d, "int" if isinstance(d, int) and not isinstance(d, bool) else "float",
        lo, hi, "vulnerable", not k.startswith("default_"))

# ---------------------------------------------------------------- master
MASTER = [
    ("forecast_reach_margin", 38.0, 0.0, 100.0),
    ("forecast_default_reach", 58, 1, 200),
    ("in_range_active_in_max", 3, 0, 10),
    ("boxer_guard_chance", 0.88, 0.0, 1.0),
    ("confirm_reach_margin", 18.0, 0.0, 80.0),
    ("ranged_jump_gap", 76.0, 20.0, 200.0),
    ("pierce_jump_gap", 48.0, 10.0, 150.0),
    ("defense_roll", 0.92, 0.50, 1.0),
    ("threat_threshold", 0.72, 0.0, 1.0),
    ("anticipate_gap", 92.0, 20.0, 200.0),
    ("prediction_attack_min", 0.28, 0.0, 1.0),
    ("anticipate_roll", 0.78, 0.0, 1.0),
    ("punish_roll", 0.94, 0.0, 1.0),
    ("punish_attack_reach_margin", 28.0, 0.0, 80.0),
    ("punish_skill_reach_margin", 42.0, 0.0, 100.0),
    ("punish_ultimate_reach_margin", 48.0, 0.0, 120.0),
    ("punish_start_margin", 1, 0, 8),
    ("punish_ultimate_start_margin", 3, 0, 12),
    ("punish_attack_score_base", 1.0, 0.2, 2.5),
    ("punish_attack_boxer_base", 1.42, 0.2, 2.5),
    ("punish_attack_time_weight", 0.015, 0.0, 0.1),
    ("punish_attack_time_cap", 12.0, 1.0, 30.0),
    ("punish_skill_score_base", 1.35, 0.2, 2.5),
    ("punish_skill_boxer_base", 1.08, 0.2, 2.5),
    ("punish_skill_time_weight", 0.02, 0.0, 0.1),
    ("punish_skill_time_cap", 18.0, 1.0, 40.0),
    ("punish_ultimate_score_base", 1.85, 0.2, 3.0),
    ("punish_ultimate_time_weight", 0.025, 0.0, 0.1),
    ("punish_ultimate_time_cap", 28.0, 1.0, 60.0),
    ("punish_ranged_score_base", 1.10, 0.2, 2.5),
    ("punish_ranged_time_weight", 0.012, 0.0, 0.1),
    ("punish_ranged_time_cap", 20.0, 1.0, 40.0),
    ("punish_ranged_gap_min", 90.0, 0.0, 200.0),
    ("punish_ranged_gap_max", 360.0, 100.0, 500.0),
    ("move8_jump_chance", 1.0, 0.0, 1.0),
    ("pierce_jump_chance", 1.0, 0.0, 1.0),
]
for k, d, lo, hi in MASTER:
    add(f"master.{k}", d, "int" if isinstance(d, int) and not isinstance(d, bool) else "float",
        lo, hi, "master", not k.startswith("forecast_default_"))
add("punish.default_start", 1, "int", 1, 30, "master", False)
add("punish.default_active", 1, "int", 1, 60, "master", False)

# ---------------------------------------------------------------- habit
HABIT_NUM = [
    ("observed_gap_ema", 0.08, 0.01, 0.5),
    ("observed_gap_init", 320.0, 0.0, 600.0),
    ("approach_retreat_sample_interval", 8, 1, 30),
    ("approach_retreat_min_dx", 2, 1, 10),
    ("distance_bucket_0", 55.0, 10.0, 150.0),
    ("distance_bucket_1", 90.0, 20.0, 200.0),
    ("distance_bucket_2", 130.0, 30.0, 300.0),
    ("distance_bucket_3", 220.0, 40.0, 500.0),
    ("prior_attack", 1.35, 0.05, 3.0),
    ("prior_skill", 0.85, 0.05, 3.0),
    ("prior_ultimate", 0.18, 0.05, 3.0),
    ("prior_ranged", 0.75, 0.05, 3.0),
    ("prior_guard", 1.00, 0.05, 3.0),
    ("prior_jump", 0.55, 0.05, 3.0),
    ("prior_dash", 0.55, 0.05, 3.0),
    ("prior_approach", 1.00, 0.05, 3.0),
    ("prior_retreat", 0.60, 0.05, 3.0),
    ("confidence_denom", 12.0, 1.0, 40.0),
    ("attack_rate_scale", 10.0, 1.0, 30.0),
    ("pattern_attack_weight", 0.55, 0.0, 1.0),
    ("pattern_guard_weight", 0.25, 0.0, 1.0),
    ("pattern_cap", 1.0, 0.1, 2.0),
    ("habit_approach_retreat_weight", 0.12, 0.0, 0.5),
    ("habit_approach_attack_weight", 0.45, 0.0, 1.0),
    ("habit_guard_attack_weight", 0.18, 0.0, 0.5),
    ("habit_attack_retreat_weight", 0.10, 0.0, 0.5),
    ("habit_ranged_attack_weight", 0.08, 0.0, 0.5),
    ("habit_boxer_attack_bonus", 0.08, 0.0, 0.3),
    ("habit_boxer_guard_penalty", 0.04, 0.0, 0.3),
    ("habit_ranged_jump_threshold", 0.20, 0.0, 0.6),
    ("habit_ranged_jump_base", 0.34, 0.0, 1.0),
    ("habit_ranged_jump_weight", 0.35, 0.0, 0.8),
]
for k, d, lo, hi in HABIT_NUM:
    add(f"habit.{k}", d, "int" if isinstance(d, int) and not isinstance(d, bool) else "float",
        lo, hi, "habit", k != "observed_gap_init")

# ---------------------------------------------------------------- xuanling
XUAN = [
    ("skill_range", 150.0, 40.0, 300.0),
    ("skill_spirit_bonus", 0.08, 0.0, 0.4),
    ("ranged_gap_min", 92.0, 20.0, 250.0),
    ("ranged_gap_max", 218.0, 80.0, 400.0),
    ("ranged_score", 0.66, 0.0, 1.2),
    ("wolves_pressure_weight", 0.0, 0.0, 0.5),
    ("wolves_keep_range_weight", 0.0, 0.0, 0.5),
    ("move3_chain_chance_scale", 1.0, 0.0, 1.5),
]
for k, d, lo, hi in XUAN:
    add(f"xuanling.{k}", d, "float", lo, hi, "xuanling")

# ---------------------------------------------------------------- reaction
REACTION_TYPES = [
    "melee", "rush", "pierce", "projectile", "low_wave",
    "air", "multi_hit", "ultimate", "summon",
]
for cat in REACTION_TYPES:
    for k, d, lo, hi in [
        ("guard_bias", 0.0, -0.10, 0.30),
        ("jump_bias", 0.0, -0.3, 0.3),
        ("retreat_bias", 0.0, -0.3, 0.3),
        ("attack_bias", 0.0, -0.3, 0.3),
        ("guard_prob_scale", 1.0, 0.60, 1.50),
        ("jump_prob_scale", 1.0, 0.25, 1.5),
    ]:
        add(f"reaction.{cat}.{k}", d, "float", lo, hi, "reaction")

# ---------------------------------------------------------------- matchup
MATCHUP_ROLES = ["default", "zj", "boxer", "naruto", "yanqiu", "xuanling"]
MATCHUP_KEYS = [
    ("ideal_min_offset", 0.0, -80.0, 80.0),
    ("ideal_max_offset", 0.0, -120.0, 120.0),
    ("approach_bias", 0.0, -0.3, 0.3),
    ("retreat_bias", 0.0, -0.3, 0.3),
    ("dash_bias", 0.0, -0.3, 0.3),
    ("attack_bias", 0.0, -0.3, 0.3),
    ("skill_bias", 0.0, -0.3, 0.3),
    ("ultimate_bias", 0.0, -0.3, 0.3),
    ("ranged_bias", 0.0, -0.3, 0.3),
    ("defense_bias", 0.0, -0.3, 0.3),
    ("jump_bias", 0.0, -0.3, 0.3),
    ("anti_projectile_bias", 0.0, -0.3, 0.3),
    ("anti_rush_bias", 0.0, -0.3, 0.3),
    ("anti_summon_bias", 0.0, -0.3, 0.3),
    ("punish_bias", 0.0, -0.3, 0.3),
    ("combo_bias", 0.0, -0.2, 0.2),
]
for role in MATCHUP_ROLES:
    for k, d, lo, hi in MATCHUP_KEYS:
        add(f"matchup.{role}.{k}", d, "float", lo, hi, "matchup")

# ---------------------------------------------------------------- map
MAP_SHARED = [
    ("platform_seek_bias", 0.0, -0.3, 0.5),
    ("stay_ground_bias", 0.0, -0.3, 0.5),
    ("high_ground_advantage_bias", 0.0, -0.3, 0.5),
    ("high_ground_attack_bias", 0.0, -0.3, 0.5),
    ("high_ground_ranged_bias", 0.0, -0.3, 0.5),
    ("edge_retreat_bias", 0.0, -0.3, 0.5),
    ("edge_jump_bias", 0.0, -0.3, 0.5),
    ("under_platform_bias", 0.0, -0.3, 0.5),
    ("corner_escape_bias", 0.0, -0.3, 0.5),
    ("corner_counter_bias", 0.0, -0.3, 0.5),
    ("corner_guard_bias", 0.0, -0.3, 0.5),
    ("air_attack_bias", 0.0, -0.3, 0.5),
    ("anti_air_bias", 0.0, -0.3, 0.5),
    ("landing_punish_bias", 0.0, -0.3, 0.5),
    ("platform_cover_bias", 0.0, -0.3, 0.5),
    ("spacing_offset_min", 0.0, -80.0, 80.0),
    ("spacing_offset_max", 0.0, -120.0, 120.0),
    ("jump_weight", 1.0, 0.2, 2.0),
    ("ranged_weight", 1.0, 0.2, 2.0),
]
for k, d, lo, hi in MAP_SHARED:
    add(f"map.{k}", d, "float", lo, hi, "map")
for map_id in range(6):
    for k, d, lo, hi in [
        ("spacing_min_offset", 0.0, -80.0, 80.0),
        ("spacing_max_offset", 0.0, -120.0, 120.0),
        ("jump_bias", 0.0, -0.3, 0.3),
        ("ranged_bias", 0.0, -0.3, 0.3),
    ]:
        add(f"map.{map_id}.{k}", d, "float", lo, hi, "map")


def main() -> None:
    payload = {
        "version": 1,
        "scope": "xuanling_pso_minimal_validation",
        "fixed_notes": {
            "reaction_frames": 1,
            "reaction_ms_at_60hz": 17,
            "difficulty": "single profile; difficulty index ignored when xuanling params are active",
        },
        "params": PARAMS,
    }
    OUT.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"WROTE {OUT} params={len(PARAMS)} optimizable={sum(1 for p in PARAMS.values() if p['optimize'])}")


if __name__ == "__main__":
    main()
