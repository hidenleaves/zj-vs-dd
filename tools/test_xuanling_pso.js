"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const training = require("./xuanling_pso.js");

function countBy(items, pick) {
  const counts = {};
  for (const item of items) {
    const key = pick(item);
    counts[key] = (counts[key] || 0) + 1;
  }
  return counts;
}

function testLeagueSchedule() {
  const result = training.makeLeagueSchedule(3, 180, 20261216);
  assert.equal(result.schedule.length, 180);
  assert.deepEqual(countBy(result.schedule, (entry) => entry.group), {
    native: 60,
    champion: 60,
    sparring: 60,
  });
  assert.equal(new Set(result.schedule.map((entry) => entry.seed_index)).size, 180);
  for (const entry of result.schedule) {
    assert.equal(entry.left_character, 2);
    assert.ok(entry.map_id >= 0 && entry.map_id < 6);
    assert.ok(entry.left_seat === 0 || entry.left_seat === 1);
  }
  for (const group of ["native", "sparring"]) {
    const entries = result.schedule.filter((entry) => entry.group === group);
    const domains = new Set(entries.map((entry) => `${entry.right_character}:${entry.map_id}:${entry.left_seat}`));
    assert.equal(domains.size, 5 * 6 * 2);
    assert.equal(countBy(entries, (entry) => entry.right_params_index)[group === "native" ? 0 : 2], 60);
  }
  const championEntries = result.schedule.filter((entry) => entry.group === "champion");
  assert.ok(championEntries.every((entry) => entry.right_character === 2 && entry.specialist === true));
  assert.equal(new Set(championEntries.map((entry) => `${entry.map_id}:${entry.left_seat}`)).size, 12);
  assert.equal(countBy(championEntries, (entry) => entry.map_id)[0], 10);

  const rounded = training.makeLeagueSchedule(4, 181, 99);
  assert.equal(rounded.schedule.length, 240);
  assert.deepEqual(countBy(rounded.schedule, (entry) => entry.group), {
    native: 60,
    champion: 60,
    sparring: 120,
  });
  assert.deepEqual(
    training.makeLeagueSchedule(6, 360, 7),
    training.makeLeagueSchedule(6, 360, 7),
  );
}

function testLeaguePool() {
  const schema = JSON.parse(fs.readFileSync(path.join(__dirname, "xuanling_params_schema.json"), "utf8")).params;
  const defaults = {};
  for (const [key, info] of Object.entries(schema)) {
    if (info.type === "int") defaults[key] = Number.parseInt(info.default, 10);
    else if (info.type === "bool") defaults[key] = Boolean(info.default);
    else defaults[key] = Number(info.default);
  }
  const champion = { ...defaults, "role.approach_bias": 0.123 };
  const pool = training.makeLeagueOpponentPool(schema, defaults, 5, new training.RNG(42), champion);
  assert.equal(pool.length, 5);
  assert.deepEqual(pool[0], {});
  assert.deepEqual(pool[1], champion);
  for (const entry of pool.slice(2)) {
    assert.ok(Object.keys(entry).length > 100);
    assert.notDeepEqual(entry, defaults);
  }
  assert.notDeepEqual(pool[2], pool[3]);
  let threw = false;
  try {
    training.makeLeagueOpponentPool(schema, defaults, 2, new training.RNG(1), champion);
  } catch (error) {
    threw = true;
  }
  assert.equal(threw, true);
}

function testMetricsAndComparison() {
  const payload = {
    matches: 6,
    left_wins: 4,
    right_wins: 2,
    map_stats: {
      0: { matches: 3, left_wins: 2 },
      1: { matches: 3, left_wins: 2 },
    },
    role_pairs: {
      "2-0": { matches: 2, left_wins: 2 },
      "2-1": { matches: 2, left_wins: 1 },
      "2-2": { matches: 2, left_wins: 1 },
    },
    opponent_groups: {
      native: { matches: 2, left_wins: 2, draws: 0, timeouts: 0 },
      champion: { matches: 2, left_wins: 1, draws: 0, timeouts: 1 },
      sparring: { matches: 2, left_wins: 1, draws: 0, timeouts: 0 },
    },
  };
  const baseline = training.metrics(payload, 1, false);
  const league = training.metrics(payload, 1, true);
  assert.equal(baseline.fitness_mode, "baseline_v1");
  assert.equal(league.fitness_mode, "league_v1");
  assert.equal(league.group_stats.champion.win_rate, 0.5);
  assert.ok(league.fitness !== baseline.fitness);

  const comparison = training.compareMetrics(
    { matches: 4, win_rate: 0.75, fitness: 1 },
    { matches: 4, win_rate: 0.5, fitness: 0.8 },
    [1, 1, 1, 0],
    [1, 0, 0, 0],
  );
  assert.equal(comparison.paired.candidate_only_wins, 2);
  assert.equal(comparison.paired.baseline_only_wins, 0);
  assert.equal(comparison.paired.tied_results, 2);
  assert.equal(comparison.paired.win_rate_difference, 0.5);
}

testLeagueSchedule();
testLeaguePool();
testMetricsAndComparison();
console.log("xuanling_pso training tests passed");
