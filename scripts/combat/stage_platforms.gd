extends RefCounted
## Separate adventure surfaces and versus layouts shared by local play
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


# X endpoints are open; Y is the offset from the continuous fighting lane.
# A running jump rises 105 and travels 87 on level ground. Keep the gaps
# to elevated transfer points shorter than the descending jump's reach.
const VERSUS := [
	[[18,152,-86],[488,622,-86]], # rooftop: open centre and two exits from pressure
	[[8,192,-72],[146,273,-147],[367,494,-147],[448,632,-73]], # market eaves
	[[63,203,-80],[247,393,-148],[437,577,-80]], # mirror crown
	[[144,496,-94]], # ridge: a single long upper lane with two open ends
	[[56,146,-74],[180,274,-101],[310,398,-135],[453,556,-86]], # broken causeway
	[[128,832,-68],[36,252,-148],[708,924,-148]], # stacked flight decks
]
const MATERIALS := ["skywalk","awning","mirror","moon_ridge","stone_pillar","upper_deck"]

static func width_for(map_id:int)->int:
	return 960 if map_id==5 else 640

static func for_map(map_id: int) -> Array:
	var surfaces: Array = []
	if map_id < 0 or map_id >= VERSUS.size():
		return surfaces
	for ledge in VERSUS[map_id]:
		var kind: String = MATERIALS[map_id]
		if map_id == 5 and ledge[2] == -68:
			kind = "middle_deck"
		surfaces.append({"x_from":ledge[0],"x_to":ledge[1],"y":ledge[2],"kind":kind})
	return surfaces
