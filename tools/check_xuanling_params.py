#!/usr/bin/env python3
"""Audit that all parameter keys referenced by ai_controller.gd exist in the schema."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMA = ROOT / "tools" / "xuanling_params_schema.json"
AI = ROOT / "scripts" / "combat" / "ai_controller.gd"


def main() -> int:
    schema = json.loads(SCHEMA.read_text(encoding="utf-8"))["params"]
    source = AI.read_text(encoding="utf-8")
    keys = set(re.findall(r'_(?:p|pf|pi)\("([^"]+)"\)', source))
    missing = sorted(k for k in keys if k not in schema)
    if missing:
        print("MISSING literal keys:", missing)
        return 1
    # Dynamic keys used by helper lookups.
    dynamic_expectations = [
        ("map.%d.spacing_min_offset", [f"map.{i}.spacing_min_offset" for i in range(6)]),
        ("map.%d.spacing_max_offset", [f"map.{i}.spacing_max_offset" for i in range(6)]),
        ("map.%d.jump_bias", [f"map.{i}.jump_bias" for i in range(6)]),
        ("map.%d.ranged_bias", [f"map.{i}.ranged_bias" for i in range(6)]),
    ]
    for pattern, expected in dynamic_expectations:
        for key in expected:
            if key not in schema:
                print(f"MISSING dynamic key {key} (pattern {pattern})")
                return 1
    reaction_suffixes = [
        "guard_bias", "jump_bias", "retreat_bias", "attack_bias",
        "guard_prob_scale", "jump_prob_scale",
    ]
    for cat in ["melee", "rush", "pierce", "projectile", "low_wave",
                "air", "multi_hit", "ultimate", "summon"]:
        for suffix in reaction_suffixes:
            key = f"reaction.{cat}.{suffix}"
            if key not in schema:
                print("MISSING reaction key", key)
                return 1
    matchup_suffixes = [
        "ideal_min_offset", "ideal_max_offset", "approach_bias", "retreat_bias",
        "dash_bias", "attack_bias", "skill_bias", "ultimate_bias", "ranged_bias",
        "defense_bias", "jump_bias", "anti_projectile_bias", "anti_rush_bias",
        "anti_summon_bias", "punish_bias", "combo_bias",
    ]
    for role in ["default", "zj", "boxer", "naruto", "yanqiu", "xuanling"]:
        for suffix in matchup_suffixes:
            key = f"matchup.{role}.{suffix}"
            if key not in schema:
                print("MISSING matchup key", key)
                return 1
    if int(schema["profile.reaction"]["default"]) != 1:
        print("profile.reaction default must be 1")
        return 1
    if bool(schema["profile.reaction"]["optimize"]):
        print("profile.reaction must be fixed (optimize=false)")
        return 1
    referenced = set(keys)
    # Keys reached through helper calls.
    for helper, prefixes in [
        ("_matchup_value", ["matchup.default"]),
        ("_map_value", ["map"]),
        ("_reaction_bias", ["reaction"]),
        ("_reaction_scale", ["reaction"]),
    ]:
        for arg in re.findall(rf'{helper}\([^,]+,\s*"([^"]+)"\)', source):
            if helper == "_matchup_value":
                referenced.add(f"matchup.default.{arg}")
                for role in ["zj", "boxer", "naruto", "yanqiu", "xuanling"]:
                    referenced.add(f"matchup.{role}.{arg}")
            elif helper == "_map_value":
                referenced.add(f"map.{arg}")
                for i in range(6):
                    referenced.add(f"map.{i}.{arg}")
            else:
                for cat in ["melee", "rush", "pierce", "projectile", "low_wave",
                            "air", "multi_hit", "ultimate", "summon"]:
                    referenced.add(f"reaction.{cat}.{arg}")
    # Map-specific dynamic keys.
    for i in range(6):
        for suffix in ["spacing_min_offset", "spacing_max_offset", "jump_bias", "ranged_bias"]:
            referenced.add(f"map.{i}.{suffix}")
    referenced = {k for k in referenced if k in schema}
    unused = sorted(k for k in schema if k not in referenced)
    print(f"PARAM_AUDIT_OK literal_keys={len(keys)} schema_params={len(schema)} "
          f"optimizable={sum(1 for v in schema.values() if v.get('optimize'))} "
          f"referenced={len(referenced)} unused={len(unused)}")
    if unused:
        print("UNREFERENCED schema keys:", ", ".join(unused))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
