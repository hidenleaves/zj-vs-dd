extends RefCounted
## Shared one-way surfaces used by adventure battles, ordinary map selection,
## and the dedicated room server. Coordinates are relative to the main floor.

const STAGES := [
	[
		{"x_from": 8, "x_to": 190, "y": -72, "kind": "awning"},
		{"x_from": 288, "x_to": 426, "y": -92, "kind": "stall_roof"},
		{"x_from": 430, "x_to": 622, "y": -73, "kind": "lower_roof"},
		{"x_from": 474, "x_to": 595, "y": -135, "kind": "tower_roof"},
	],
	[],
	[
		{"x_from": 72, "x_to": 570, "y": -94, "kind": "moon_ridge"},
	],
	[
		{"x_from": 216, "x_to": 250, "y": -59, "kind": "stone_pillar"},
		{"x_from": 268, "x_to": 296, "y": -51, "kind": "stone_pillar"},
		{"x_from": 352, "x_to": 383, "y": -44, "kind": "stone_pillar"},
		{"x_from": 392, "x_to": 429, "y": -84, "kind": "stone_pillar"},
	],
	[
		{"x_from": 112, "x_to": 522, "y": -31, "kind": "middle_deck"},
		{"x_from": 55, "x_to": 216, "y": -129, "kind": "upper_deck"},
		{"x_from": 400, "x_to": 576, "y": -129, "kind": "upper_deck"},
	],
]


static func for_stage(stage_index: int) -> Array:
	return STAGES[clampi(stage_index, 0, STAGES.size() - 1)].duplicate(true)


static func for_map(map_id: int) -> Array:
	if map_id <= 0 or map_id > STAGES.size():
		return []
	return for_stage(map_id - 1)
