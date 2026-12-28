extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
const Trial=preload("res://scripts/presentation/qingya_hd.gd")
## Pixel-art entity weapons shared by gameplay and capture tests.
## Weapon placement follows the visible wrist and shoulder samples only.

const CombatFX = preload("res://scripts/presentation/combat_fx.gd")
const ATLAS: Texture2D = preload("res://assets/characters/equipped_weapons.png")
const DATA_PATH := "res://assets/characters/equipped_weapons.json"

static var crane:CanvasTexture
static var folding:CanvasTexture
static var _data: Dictionary = {}
static var _cell_textures: Dictionary = {}
static var _pivots: Dictionary = {}


static func _ensure_loaded() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = (parsed as Dictionary).duplicate(true)
	var cell_data: Array = _data.get("cell_size", [64, 64]) as Array
	var cell_size := Vector2(float(cell_data[0]), float(cell_data[1]))
	var columns := int(_data.get("columns", 6))
	var groups: Dictionary = _data.get("cells", {}) as Dictionary
	for character: String in groups.keys():
		var states: Dictionary = groups[character] as Dictionary
		for state: String in states.keys():
			var entry: Dictionary = states[state] as Dictionary
			var cell := int(entry.get("cell", 0))
			var key := "%d" % cell
			if not _cell_textures.has(key):
				var texture := AtlasTexture.new()
				texture.atlas = ATLAS
				texture.region = Rect2(
					float((cell % columns) * cell_size.x),
					float((cell / columns) * cell_size.y),
					cell_size.x,
					cell_size.y
				)
				texture.filter_clip = true
				_cell_textures[key] = texture
			var pivot_data: Array = entry.get("pivot", [0, 0]) as Array
			_pivots["%s:%s" % [character, state]] = Vector2(
				float(pivot_data[0]),
				float(pivot_data[1])
			)


static func _cell(character: String, state: String) -> Texture2D:
	_ensure_loaded()
	var groups: Dictionary = _data.get("cells", {}) as Dictionary
	var states: Dictionary = groups.get(character, {}) as Dictionary
	var entry: Dictionary = states.get(state, {}) as Dictionary
	return _cell_textures.get("%d" % int(entry.get("cell", 0)), null) as Texture2D


static func _pivot(character: String, state: String) -> Vector2:
	_ensure_loaded()
	return _pivots.get("%s:%s" % [character, state], Vector2.ZERO) as Vector2


static func _spec(p) -> Dictionary:
	if p.move <= 0 or not p.moves.has(p.move):
		return {}
	return p.moves[p.move] as Dictionary


static func fan_state(p) -> String:
	if p.state == p.State.GUARD or p.state == p.State.BLOCK:
		return "open"
	if p.state != p.State.ATTACK:
		return "closed"
	var spec := _spec(p)
	if spec.is_empty():
		return "closed"
	var start := int(spec.start)
	var active_end := start + int(spec.active)
	var end := int(spec.end)
	if int(p.age) < start:
		return "half" if int(p.age) >= start - 2 else "closed"
	if int(p.age) < active_end:
		return "open"
	var recovery_u := clampf(
		float(int(p.age) - active_end + 1) / maxf(1.0, float(end - active_end)),
		0.0,
		1.0
	)
	if recovery_u < 0.34:
		return "open"
	if recovery_u < 0.72:
		return "half"
	return "closed"


static func sword_state(p) -> String:
	if p.kind == 5 and p.state == p.State.ATTACK and p.move == 8:
		return "sheathed"
	if p.state == p.State.GUARD or p.state == p.State.BLOCK:
		return "drawn"
	if p.state != p.State.ATTACK:
		return "sheathed"
	var spec := _spec(p)
	if spec.is_empty():
		return "sheathed"
	var end := int(spec.end)
	if int(p.age) >= end - 2:
		return "sheathed"
	if int(p.age) >= end - 6:
		return "sheathing"
	return "drawn"


const PIVOT_GEAR=[
	[104,37,-118],[105,40,-112,1],[107,43,-95,1],[91,46,-57],[94,51,-51],[94,53,-49],
	[92,54,-130],[98,58,-110,1],[106,56,-90,1],[91,54,-66,1],[92,54,-54],[99,62,-42],
	[98,62,-51],[92,50,-53],[86,45,-59],[87.5,43,-61],[87,43,-71],[90,44,-78],
	[91,53,-46],[95,55,-55],[88,39,-61],[88,36,-62],
	[106,54,-107,1],[108,51,-95,1],[97,60,-43],[98,65,-37],[89.2,39.1,-62],
]
const RUN_GEAR=[
	[93,53,-48],[94,54,-52],[96,55,-57],[97,55,-58],[98,56,-59],[98,57,-59],
	[98,57,-59],[98,57,-59],[97,56,-57],[96,55,-55],[95,54,-51],[94,54,-49],
	[91,43,-56],[93,46,-53],[95,52,-53],[97,55,-50]
]
const STRIDE_GEAR=[
	[88.5, 52.4, -48],
	[94.8, 54.1, -50],
	[91.2, 53.4, -52],
	[100.2, 53.4, -54],
	[92.5, 54.4, -55],
	[98.5, 54.4, -56],
	[83.5, 53.7, -57],
	[97.2, 54.1, -58],
	[93.1, 55.5, -59],
	[92.8, 53.5, -58],
	[90.5, 56.1, -57],
	[95.8, 56.5, -57],
	[88.8, 52.4, -57],
	[95.5, 53.1, -56],
	[89.8, 54.1, -55],
	[99.8, 53.7, -54],
	[93.2, 52.7, -53],
	[97.5, 53.4, -52],
	[88.5, 54.4, -51],
	[93.8, 55.4, -50],
	[92.5, 54.1, -49],
	[96.5, 50.1, -49],
	[90.2, 52.1, -48],
	[94.2, 53.1, -48],
]
const NEAR_RIM={
	390:[72.0, 50.3, 80.0, 47.3, 91.7, 45.3, 95.3, 49.7, 89.3, 59.3, 80.0, 63.0, 76.3, 69.7, 71.0, 70.3, 67.0, 66.7, 72.3, 59.0],
	391:[80.7, 55.7, 89.3, 52.0, 98.0, 47.3, 103.0, 51.3, 95.3, 61.7, 86.7, 68.0, 83.3, 73.7, 77.7, 74.7, 74.7, 71.3, 79.3, 64.3],
	392:[78.3, 58.7, 83.0, 53.7, 94.0, 48.7, 99.3, 51.3, 93.7, 64.7, 93.0, 76.0, 87.0, 77.3, 83.7, 73.3, 83.7, 67.0, 79.7, 64.3],
	393:[93.0, 66.3, 94.7, 58.7, 102.0, 48.7, 107.7, 51.3, 107.0, 74.7, 101.0, 78.7, 98.7, 71.0, 95.3, 70.0],
	394:[90.7, 66.3, 93.3, 56.0, 98.0, 48.0, 103.7, 51.3, 107.0, 74.0, 96.7, 70.7, 92.3, 68.3],
	395:[92.3, 65.0, 95.3, 59.0, 101.3, 48.0, 105.3, 52.0, 106.7, 67.3, 99.7, 67.7],
	396:[75.3, 62.0, 79.0, 56.3, 86.3, 48.7, 91.0, 52.0, 93.7, 71.0, 78.0, 72.0],
	397:[89.7, 61.3, 94.0, 55.3, 100.0, 48.7, 105.3, 50.7, 108.0, 68.0, 91.0, 69.0],
	398:[86.3, 61.7, 89.3, 56.0, 94.7, 48.7, 101.0, 52.7, 99.7, 68.3, 88.0, 70.0],
	399:[89.3, 59.7, 90.0, 54.3, 95.0, 47.3, 101.0, 49.3, 101.7, 62.7, 90.7, 64.7],
	400:[88.3, 61.0, 91.3, 53.7, 94.3, 49.3, 99.7, 53.7, 97.0, 70.0, 91.0, 72.3],
	401:[93.7, 61.3, 96.7, 54.0, 99.7, 49.7, 105.0, 54.0, 102.3, 70.3, 96.3, 72.7],
	402:[89.7, 60.3, 89.3, 55.0, 91.3, 49.0, 98.0, 51.3, 97.7, 66.7, 91.0, 68.7],
	403:[96.3, 61.0, 96.0, 55.7, 98.0, 49.7, 104.7, 52.0, 104.3, 67.3, 97.7, 69.3],
	404:[90.7, 62.0, 90.3, 56.7, 92.3, 50.7, 99.0, 53.0, 98.7, 68.3, 92.0, 70.3],
	405:[100.7, 61.7, 100.3, 56.3, 102.3, 50.3, 109.0, 52.7, 108.7, 68.0, 102.0, 70.0],
	406:[93.0, 60.7, 93.0, 55.3, 95.7, 49.3, 102.3, 51.7, 102.0, 67.0, 95.3, 69.0],
	407:[97.0, 61.3, 97.3, 56.0, 100.0, 50.0, 106.7, 52.3, 106.3, 67.7, 99.7, 69.7],
	408:[86.0, 61.3, 88.3, 56.3, 91.3, 50.3, 97.0, 53.3, 98.3, 66.0, 89.0, 69.3],
	409:[84.3, 66.7, 86.7, 60.7, 97.0, 50.0, 101.3, 53.3, 103.0, 66.7, 93.3, 70.3],
	410:[85.0, 62.0, 86.7, 56.0, 95.3, 49.3, 100.0, 52.7, 99.0, 66.3, 90.3, 65.7],
	411:[85.7, 59.0, 88.0, 53.7, 100.0, 44.0, 105.3, 49.3, 101.7, 64.7, 89.3, 70.7, 85.3, 63.7],
	412:[78.3, 60.0, 80.7, 54.7, 92.7, 46.3, 98.3, 49.3, 91.7, 63.7, 90.0, 74.0, 83.7, 75.3, 81.3, 71.3, 82.0, 64.0],
	413:[79.7, 56.3, 88.3, 52.0, 97.3, 45.7, 103.3, 51.3, 95.7, 61.7, 88.0, 65.3, 84.3, 72.0, 76.7, 73.0, 76.0, 68.7, 80.7, 65.0],
	28:[78,53,94,54,87,69,80,74,71,74,73,62],
	29:[80,54,91,55,90,68,81,63],
	36:[82,58,94,55,93,63,84,71,79,67],
	37:[80,57,94,55,93,63,84,71,79,67],
	38:[79,56,94,55,93,61,90,67,82,67],
	100:[86,45,95,43,99,54,89,61,84,57],
	101:[86,47,94,47,100,54,93,58,86,58],
	102:[88,53,93,51,99,55,96,63,88,61],
	103:[88,55,95,55,100,63,88,66],
	39:[76,53,94,55,88,67,80,69,76,66],
	260:[80,50,92,51,94,65,89,71,83,70],
	261:[80,55,93,54,93,65,89,69,82,69],
	262:[97,56,110,57,117,76,114,82,105,82],
	267:[87,61,96,62,100,80,93,83,88,75],
	274:[69,57,88,53,83,71,77,75,69,75],
	275:[85,57,95,57,100,68,88,64],
	280:[83,59,97,59,102,72,91,70],
	281:[81,64,96,65,90,84,80,86],
}
const PIVOT_GRIP={256:[98.3,26.3],271:[93.5,32.2],276:[94.3,28.2],277:[94.4,24.6],282:[94.67,28.67],438:[94.94,29.43]}

const COMBO_GEAR=[
	[137.2, 63.0, 94.0, 51.4, -49, 18],
	[125.0, 78.8, 92.2, 50.2, -44, 16],
	[134.0, 100.4, 94.5, 58.3, -39, 8],
	[129.8, 73.3, 91.4, 53.9, -42, 14],
	[133.8, 58.2, 90.9, 50.3, -47, 13],
	[133.2, 45.2, 92.6, 49.7, -51, -4],
	[138.0, 39.8, 92.3, 49.0, -53, -24],
	[130.4, 37.3, 92.5, 48.6, -55, -41],
	[127.2, 26.6, 91.6, 48.4, -57, -59],
	[103.9, 13.2, 93.8, 48.9, -58, -83],
	[95.7, 14.7, 97.0, 49.4, -59, -105],
	[83.6, 16.0, 95.1, 47.2, -60, -143],
	[95.0, 17.2, 95.4, 49.3, -62, 157],
	[110.4, 20.1, 94.8, 46.8, -56, -93],
	[133.6, 31.4, 94.4, 54.1, -52, -65],
	[137.7, 45.6, 92.6, 55.0, -49, -31],
	[139.6, 49.8, 92.1, 55.7, -47, -10],
	[142.9, 58.3, 94.0, 56.2, -46, 9],
	[141.0, 70.8, 97.7, 60.9, -44, 25],
	[140.1, 85.5, 93.7, 56.7, -43, 19],
	[131.4, 97.2, 93.8, 60.9, -39, 15],
	[131.4, 108.1, 98.6, 65.2, -34, 4],
	[131.4, 112.1, 102.9, 70.3, -26, -2],
	[130.7, 109.7, 96.3, 63.6, -28, 0],
	[131.3, 97.4, 95.7, 58.1, -35, 10],
	[126.4, 83.9, 93.3, 57.2, -42, 21],
	[119.5, 71.9, 92.9, 54.8, -46, 36],
	[116.3, 68.1, 93.1, 55.2, -48, 55],
	[112.0, 58.2, 93.3, 50.9, -51, 73],
	[107.5, 50.7, 92.2, 49.4, -54, 85],
	[98.7, 33.7, 92.4, 49.0, -57, 94],
	[98.5, 17.8, 93.1, 51.2, -59, 98],
	[103.7, 13.5, 94.3, 49.1, -62, 108],
]

const LINK_GEAR=[
	[112.1, 53.8, 94.5, 50.1, -55, 78],
	[110.5, 67.8, 92.4, 52.9, -51, 54],
	[122.4, 95.8, 93.5, 57.0, -43, 19],
	[131.5, 74.3, 90.5, 55.8, -44, 14],
	[112.7, 68.3, 98.8, 53.3, -51, 40],
	[125.5, 82.3, 92.9, 56.4, -47, 31],
	[127.9, 22.0, 93.0, 48.6, -58, -72],
	[98.5, 13.7, 94.7, 48.2, -59, -107],
	[88.0, 18.7, 94.5, 51.0, -61, -122],
	[105.6, 16.1, 96.7, 48.9, -58, -101],
	[144.9, 81.5, 100.4, 53.9, -44, 16],
	[151.8, 93.5, 100.2, 55.5, -40, 12],
	[155.8, 97.2, 101.9, 57.9, -38, 6],
	[140.3, 84.4, 100.0, 55.0, -40, 8],
	[133.9, 81.3, 99.1, 57.9, -44, 13],
	[151.8, 94.2, 99.4, 62.1, -38, 11],
]

const XPIN=[[107.03, 44.92], [105.97, 39.51], [105.65, 38.49], [106.81, 40.57], [111.54, 45.7], [109.26, 50.37], [104.26, 60.47], [97.36, 77.37], [92.79, 80.09], [88.13, 80.82], [87.73, 84.35], [86.71, 86.76], [86.95, 87.76], [86.95, 91.37], [89.81, 96.32], [96.62, 96.98]]
const QPIN=[[94.23, 36.76], [80.65, 37.6], [76.07, 42.68], [68.29, 41.37], [92.96, 39.12], [82.84, 43.56], [75.27, 52.39], [66.89, 66.57], [70.89, 73.29], [64.52, 77.35], [72.15, 78.77], [55.45, 89.68], [64.65, 82.27], [71.05, 88.55], [65.12, 95.77], [60.16, 105.84]]
static func describe(p, motion) -> Dictionary:
	if p == null or motion == null or not motion.get("is_atlas_motion"):
		return {"character": "", "layers": []}
	if p.kind not in [4, 5]:
		return {"character": "", "layers": []}
	if motion.has_method("drawing_pose"):
		motion = motion.drawing_pose(p)
	var f: Dictionary = motion.current
	var size: Vector2 = motion.texture().get_size()
	var grip := Vector2(f.hand[0], f.hand[1]) / size
	var slot_id=Trial.slot(motion) if p.kind==5 else -1
	if slot_id>0 and slot_id<16 and slot_id not in [1,3,13]:grip=Trial.hand(slot_id)/size
	if p.kind==4 and Trial.slot(motion) in range(80,92):grip=Vector2(111,37)/size
	var swing := deg_to_rad(float(f.angle))
	if p.kind==4 and Trial.slot(motion) in range(80,92):swing=deg_to_rad(-49.+(float(f.angle)+66.)*.88)
	if p.kind==4 and Trial.slot(motion) in range(428,434):
		var j=Trial.slot(motion)-428
		var pose=[[128.57,48.18],[126.69,49.73],[126.92,51.51],[115.03,46.62],[114.03,46.85],[114.48,46.85]][j]
		grip=Vector2(pose[0],pose[1])/size
		swing=deg_to_rad([-46.,-48.,-50.,-47.,-50.,-52.][j])
	elif p.kind==4 and Trial.slot(motion) in range(420,428):
		var j=Trial.slot(motion)-420
		var pose=[[108.9,36.87],[110.23,48.26],[107.09,58.79],[93.94,64.81],[99.07,66.47],[101.44,63.07],[113.85,50.5],[108.97,35.65]][j]
		grip=Vector2(pose[0],pose[1])/size
		swing=deg_to_rad([-49.,-54.,-62.,-70.,-75.,-69.,-55.,-48.][j])
	elif p.kind==4 and Trial.slot(motion) in range(288,304):
		var j=Trial.slot(motion)-288
		var pose=[[105.92,39.28],[101.57,50.71],[95.7,59.63],[90.63,64.5],[97.14,64.23],[95.04,60.04],[95.92,59.39],[100.45,52.29],[79.5,68.03],[91.56,66.07],[96.25,64.71],[97.53,60.78],[96.72,60.25],[97.97,59.76],[96.13,62.57],[86.91,58.59]][j]
		grip=Vector2(pose[0],pose[1])/size
		swing=deg_to_rad([-49.,-53.,-59.,-74.,-70.,-61.,-58.,-56.,-105.,-83.,-72.,-68.,-65.,-64.,-68.,-89.][j])
	elif p.kind==4 and Trial.slot(motion) in range(208,224):
		var j=Trial.slot(motion)-208
		grip=Vector2([84.25,90.75,99.63,114.68,111.,100.,110.67,117.67,111.1,108.8,106.28,104.05,119.48,98.6,96.1,98.6][j],[36.54,37.5,39.45,39.43,65.,53.,56.67,58.67,52.66,51.71,41.49,39.57,43.72,58.19,58.19,58.72][j])/size
		swing=deg_to_rad([-131.,-110.,-88.,-55.,-56.,-62.,-54.,-48.,-45.,-46.,-48.,-49.,-52.,-57.,-64.,-68.][j])
	elif p.kind==4 and Trial.slot(motion)>=192 and Trial.slot(motion)<204:
		var j=Trial.slot(motion)-192
		grip=Vector2([116.2,108.2,93.1,81.7,111.9,94.7,86.4,89.5,120.44,124.9,105.,90.6][j],[49.6,56.75,61.4,61.4,36.6,58.,62.2,56.,44.3,41.7,54.,62.3][j])/size
		swing=deg_to_rad([-49.,-55.,-67.,-80.,-51.,-63.,-84.,-96.,-53.,-52.,-49.,-55.][j])
	elif p.kind==4 and Trial.slot(motion) in range(184,188):
		var j=Trial.slot(motion)-184
		grip=Vector2([127.9,115.7,97.93,89.26][j],[45.2,53.95,62.34,59.3][j])/size
		swing=deg_to_rad([-50.,-47.,-45.,-61.][j])
	elif p.kind==4 and Trial.slot(motion) in range(176,184):
		var j=Trial.slot(motion)-176
		grip=Vector2([125.,123.9,125.,125.7,89.3,87.2,86.6,88.2][j],[39.2,41.7,42.1,42.4,59.3,59.3,60.4,59.8][j])/size
		swing=deg_to_rad([-55.,-55.,-55.,-54.,-63.,-68.,-78.,-87.][j])
	elif p.kind==4 and Trial.slot(motion) in range(144,156):
		var j=Trial.slot(motion)-144
		grip=Vector2([77.3,92.5,98.4,109.3,115.2,124.1,123.5,124.1,116.5,107.3,98.4,89.8][j],[60.4,65.4,67.,61.7,52.5,42.6,41.6,44.3,56.4,67.7,62.7,64.][j])/size
		swing=deg_to_rad([-96.,-78.,-57.,-43.,-42.,-56.,-60.,-53.,-40.,-47.,-62.,-79.][j])
	if p.kind == 4:
		if not p.fan.is_empty():
			return {"character": "xuanyi", "fan_state": "away", "layers": []}
		var fan := String(f.get("fan", fan_state(p)))
		# Keep the radius fixed in world space while opening or switching poses.
		var ratio := 0.46
		if Trial.slot(motion) in range(476,492):
			var t=Trial.slot(motion)-476
			var at=XPIN[t]
			var opened=1 if t in [0,4] else 0
			var tilt=deg_to_rad([-34.,-24.,-15.,-8.,-27.,-23.,-20.,-18.,-15.,-12.,-9.,-6.,-4.,-3.,-2.,0.][t])
			return {"character":"xuanyi","fan_state":"half" if opened else "closed","layers":[{"asset":"half" if opened else "closed","fold":opened,"slot":"front","hand_uv":Vector2(at[0],at[1])/size,"angle":tilt,"scale":ratio}]}
		if Trial.slot(motion) in range(440,452):
			var j=Trial.slot(motion)-440
			var hand=[[111.84,37.11],[106.47,28.66],[106.64,23.13],[107.77,16.31],[106.64,10.14],[109.1,9.16],[110.58,8.83],[106.77,7.86],[106.33,9.81],[104.23,16.97],[104.69,15.34],[108.17,10.13]][j]
			grip=Vector2(hand[0],hand[1])/size
			swing=deg_to_rad([-51.,-47.,-40.,-27.,-20.,-18.,-17.,-17.,-14.,-6.,-9.,-14.][j])
			return {"character":"xuanyi","fan_state":"open","layers":[{"asset":"open","slot":"front","hand_uv":grip,"angle":swing,"scale":ratio,"width":.83}]}
		if Trial.slot(motion)>=144:
			var track=motion._source.get_ref()
			var fold=0
			if track.hd_turn>=0:
				if track.hd_phase in [0,4]:
					fold=[0,0,0,0,1,1,2,2][track.hd_age]
				elif track.hd_phase in [8,16]:
					fold=[2,1,0,0,0,0,0,0][track.hd_age]
			return {"character":"xuanyi","fan_state":"closed" if fold==0 else "half","layers":[{"asset":"closed" if fold==0 else "half","fold":fold,"slot":"front","hand_uv":grip,"angle":swing,"scale":ratio}]}
		return {"character": "xuanyi", "fan_state": fan, "layers": [
			{"asset": fan, "slot": "front", "hand_uv": grip, "angle": swing, "scale": ratio, "width": f.get("fan_width", 1.0)}
		]}
	if slot_id in range(460,476):
		var t=slot_id-460
		var at=QPIN[t]
		var pos=Vector2(at[0],at[1])
		var tilt=deg_to_rad([-63.,-78.,-91.,-109.,-65.,-75.,-89.,-103.,-112.,-124.,-138.,-153.,-161.,-167.,-176.,-180.][t])
		return {"character":"qingya","sword_state":"sheathed","layers":[{"asset":"sheathed","slot":"behind","hand_uv":pos/size,"angle":tilt,"scale":.805}]}
	if slot_id==11:swing=deg_to_rad(151.)
	var state := String(f.get("visual_sword",sword_state(p)))
	var back := Vector2(f.back[0], f.back[1]) / size
	if slot_id in [434,435]:
		var j=slot_id-434
		var grip_at=[Vector2(103.43,17.78),Vector2(118.4,26.47)][j]
		return {"character":"qingya","sword_state":"drawn","layers":[
			{"asset":"scabbard","slot":"front","hand_uv":Vector2(84,43)/size,"angle":deg_to_rad(-59.),"scale":.805},
			{"asset":"drawn","slot":"front","hand_uv":grip_at/size,"angle":deg_to_rad([240.,-66.][j]),"scale":.566,"exposed":1.,"long_axis":[.65,.62][j]}
		]}
	if slot_id in range(312,318):
		var j=slot_id-312
		var pos=[[91.96,34.42],[92.19,18.69],[98.93,11.95],[115.33,38.91],[106.12,47.67],[103.42,62.95]][j]
		var fist=Vector2(pos[0],pos[1])
		var mount=Vector2([85.,80.,83.,83.,85.,87.][j],[46.,43.,43.,43.,44.,46.][j])
		var reach=mount-fist
		var exposed=clampf((reach.length()/1.132-8.)/34.,0.,1.) if j<2 else 1.
		var perspective=reach.length()/(39.*1.132) if j==2 else 1.
		var blade_angle=reach.angle() if j<=2 else deg_to_rad([25.,6.,-15.][j-3])
		return {"character":"qingya","sword_state":"drawn","layers":[
			{"asset":"scabbard","slot":"front","hand_uv":mount/size,"angle":reach.angle()-PI if j<=2 else deg_to_rad(-54.),"scale":.805},
			{"asset":"drawn","slot":"front","hand_uv":fist/size,"angle":blade_angle,"scale":.566,"exposed":exposed,"long_axis":perspective}
		]}
	if slot_id==438 or (slot_id>=256 and slot_id<283) or (slot_id>=28 and slot_id<40) or (slot_id>=100 and slot_id<=103):
		var k=[88.2,39,-56] if slot_id==438 else PIVOT_GEAR[slot_id-256] if slot_id>=256 else RUN_GEAR[slot_id-100+12 if slot_id>=100 else slot_id-28]
		var mount=Vector2(k[0],k[1])
		if (slot_id==271 and motion.clip==&"attack_1") or slot_id in [272,273]:
			var fist={271:Vector2(93.5,32.2),272:Vector2(93.8,13.5),273:Vector2(95.4,7.9)}[slot_id]
			var to_mouth=mount-fist
			var dist=to_mouth.length()
			var shown=1.0 if slot_id==273 else clampf((dist/1.132-8.)/34.,0.0,1.0)
			var perspective=dist/(39.*1.132) if slot_id==273 else 1.0
			return {"character":"qingya","sword_state":"drawn","layers":[
				{"asset":"scabbard","slot":"front","hand_uv":mount/size,"angle":to_mouth.angle()-PI,"scale":.805},
				{"asset":"drawn","slot":"front","hand_uv":fist/size,"angle":to_mouth.angle(),"scale":.566,"exposed":shown,"long_axis":perspective}
			]}
		var place="behind" if k.size()>3 else "front"
		return {"character":"qingya","sword_state":"sheathed","layers":[
			{"asset":"sheathed","slot":place,"hand_uv":mount/size,"angle":deg_to_rad(k[2]),"scale":.805}
		]}
	if slot_id>=320 and slot_id<=352:
		var cel=COMBO_GEAR[slot_id-320]
		var wrist=Vector2(cel[0],cel[1])
		var mount=Vector2(cel[2],cel[3])
		var tilt=deg_to_rad(cel[4])
		var arc=deg_to_rad(cel[5])
		var projection=1.0
		if slot_id==352:
			# Rotate the fully visible blade onto the fixed shoulder socket.
			var delta=mount-wrist
			arc=delta.angle()
			tilt=arc-PI
			projection=delta.length()/(39.0*1.132)
		return {"character":"qingya","sword_state":"drawn","layers":[
			{"asset":"scabbard","slot":"front","hand_uv":mount/size,"angle":tilt,"scale":.805},
			{"asset":"drawn","slot":"front","hand_uv":wrist/size,"angle":arc,"scale":.566,"exposed":1.,"long_axis":projection}
		]}
	if slot_id>=353 and slot_id<=368:
		var cel=LINK_GEAR[slot_id-353]
		return {"character":"qingya","sword_state":"drawn","layers":[
			{"asset":"scabbard","slot":"front","hand_uv":Vector2(cel[2],cel[3])/size,"angle":deg_to_rad(cel[4]),"scale":.805},
			{"asset":"drawn","slot":"front","hand_uv":Vector2(cel[0],cel[1])/size,"angle":deg_to_rad(cel[5]),"scale":.566,"exposed":1.,"long_axis":1.}
		]}
	if slot_id>=390 and slot_id<414:
		var gear=STRIDE_GEAR[slot_id-390]
		return {"character":"qingya","sword_state":"sheathed","layers":[
			{"asset":"sheathed","slot":"front","hand_uv":Vector2(gear[0],gear[1])/size,"angle":deg_to_rad(gear[2]),"scale":.805}
		]}
	if slot_id>=224 and slot_id<236:
		# Grip (x,y), shoulder mount (x,y), scabbard and blade angles, perspective.
		var key=[
			[94.8,72.7,89.,53.,-44.,74.,.86],
			[74.9,79.8,94.,64.5,-24.,150.,.86],
			[99.25,82.1,94.,60.,-28.,132.,.84],
			[97.9,65.1,93.,49.,-47.,84.,1.],
			[104.2,64.5,90.3,48.,-57.,36.,1.],
			[126.55,49.9,89.,47.,-56.,12.,1.],
			[137.1,48.05,91.,47.,-53.,-3.,1.],
			[121.4,52.3,89.,47.,-57.,22.,1.],
			[108.1,63.25,91.5,48.,-57.,35.,1.],
			[127.45,52.9,91.,47.,-55.,21.,1.],
			[126.65,45.4,92.5,46.6,-53.,7.,1.],
			[119.45,51.25,90.,45.,-56.,45.,1.],
		][slot_id-224]
		var mount=Vector2(key[2],key[3])
		var palm=Vector2(key[0],key[1])
		return {"character":"qingya","sword_state":"drawn","layers":[
			{"asset":"scabbard","slot":"front","hand_uv":mount/size,"angle":deg_to_rad(key[4]),"scale":.805},
			{"asset":"drawn","slot":"front","hand_uv":palm/size,"angle":deg_to_rad(key[5]),"scale":.566,"exposed":1.,"long_axis":key[6]}
		]}
	if slot_id>=64 and slot_id<70:
		var j=slot_id-64
		var carried=motion._source.get_ref().hd_carry
		var base=Vector2([93,95,96,97,97,95][j],[68,68,69,71,68,66][j])
		if not carried:
			base=Vector2([89,88,91,93,91,87][j],[72,72,73,74,73,71][j])
		var bits=[{"asset":"scabbard" if carried else "sheathed","slot":"front","hand_uv":base/size,"angle":deg_to_rad(-12. if carried else -7.),"scale":.805}]
		if carried:
			var wrist=Vector2([78.4,73.2,70.6,76.5,75.9,78.4][j],[86.6,84.3,83.8,85.,84.2,86.4][j])
			bits.append({"asset":"drawn","slot":"front","hand_uv":wrist/size,"angle":deg_to_rad([139.,149.,166.,172.,158.,141.][j]),"scale":.566,"exposed":1.})
		return {"character":"qingya","sword_state":"drawn" if carried else "sheathed","layers":bits}
	if slot_id>=160 and slot_id<168:
		var j=slot_id-160
		var ht=Vector2([105.2,105.2,105.4,105.4,94.8,89.8,93.25,93.25][j],[58.5,58.5,58.5,58.5,10.4,16.,31.,34.][j])
		var ang=[0.,5.,17.,20.,105.,103.,115.,118.][j]
		var visible=[1.,1.,1.,1.,1.,.46,.1,0.][j]
		var mount=ht+Vector2.from_angle(deg_to_rad(ang))*((8.+34.*visible)*1.132) if j>=4 else Vector2(89,45)
		# Anchor the scabbard on the back. Project only the sword's long axis.
		var projection=1.0
		if j==4:
			mount=Vector2(86.4,43.5)
			var to_mouth=mount-ht
			ang=rad_to_deg(to_mouth.angle())
			projection=to_mouth.length()/(39.0*1.132)
		var out=[{"asset":"scabbard" if j<7 else "sheathed","slot":"front","hand_uv":mount/size,"angle":deg_to_rad(ang-180. if j>=4 else -59.),"scale":.805}]
		if j<7:out.append({"asset":"drawn","long_axis":projection,"slot":"front","hand_uv":ht/size,"angle":deg_to_rad(ang),"scale":.566,"exposed":visible})
		return {"character":"qingya","sword_state":"drawn" if j<7 else "sheathed","layers":out}
	if slot_id>=128 and slot_id<132:
		var r=slot_id-128
		return {"character":"qingya","sword_state":"drawn","layers":[{"asset":"scabbard","slot":"front","hand_uv":Vector2(90,44)/size,"angle":deg_to_rad(-59.),"scale":.805},{"asset":"drawn","slot":"front","hand_uv":Vector2(105.3,55.)/size,"angle":deg_to_rad([0.,6.,20.,30.][r]),"scale":.566,"exposed":1.}]}
	if slot_id>=124:
		var j=slot_id-124
		var ht=Vector2([101.,93.3,95.6,92.7][j],[11.6,21.7,25.1,28.4][j])
		var ang=[109.,110.,116.,117.][j]
		var visible=[1.,.49,.22,0.][j]
		var root=ht+Vector2.from_angle(deg_to_rad(ang))*((8.+34.*visible)*1.132)
		var out=[{"asset":"scabbard" if j<3 else "sheathed","slot":"front","hand_uv":root/size,"angle":deg_to_rad(ang-180.),"scale":.805}]
		if j<3:out.append({"asset":"drawn","slot":"front","hand_uv":ht/size,"angle":deg_to_rad(ang),"scale":.566,"exposed":visible})
		return {"character":"qingya","sword_state":"drawn" if j<3 else "sheathed","layers":out}
	if slot_id>=112:
		var g=slot_id-112
		var ht=Vector2([108,108,108,109,108,108,105,108,107,100,87,95][g],[66,64,62,61,62,62,63,55,48,39,18,38][g])
		var ang=[20,6,-11,-6,-5,-7,9,31,55,80,99,96][g]
		var visible=.61 if g==10 else 1.
		var root=ht+Vector2.from_angle(deg_to_rad(ang))*((8.+34.*visible)*1.132) if g==10 else Vector2(89,45)
		return {"character":"qingya","sword_state":"drawn","layers":[{"asset":"scabbard","slot":"front","hand_uv":root/size,"angle":deg_to_rad(-81. if g==10 else -59.),"scale":.805},{"asset":"drawn","slot":"front","hand_uv":ht/size,"angle":deg_to_rad(ang),"scale":.566,"exposed":visible}]}
	if slot_id in [96,97,98,99,108]:
		var hand=[Vector2(145,49),Vector2(125,51),Vector2(113,47),Vector2(99,33),Vector2(104,41)][4 if slot_id==108 else slot_id-96]
		var ang=[2.,23.,48.,99.,75.][4 if slot_id==108 else slot_id-96]
		return {"character":"qingya","sword_state":"drawn","layers":[{"asset":"scabbard","slot":"front","hand_uv":Vector2(95 if slot_id in [96,97] else 92 if slot_id==98 else 87,43)/size,"angle":deg_to_rad(-56.),"scale":.805},{"asset":"drawn","slot":"front","hand_uv":hand/size,"angle":deg_to_rad(ang),"scale":.566,"exposed":1.}]}
	if slot_id in [4,5,62,61,3,13,109] or (slot_id>=52 and slot_id<64):
		var mount=Vector2(87,36)
		var ht=Vector2(93,25)
		var show=0.
		var arc=117.
		var tilt=-63.
		match slot_id:
			109:
				ht=Vector2(97,13)
				show=1.
				arc=108.
			61:
				ht=Vector2(90,9)
				show=.56
				arc=107.
			62:
				ht=Vector2(103,6)
				show=1.
				arc=117.
			4:
				ht=Trial.hand(4)
				show=1.
				arc=247. if motion.clip==&"attack_1" else 190.
				mount=Vector2(80,43)
			5:
				ht=Trial.hand(5)
				show=1.
				arc=268.
				mount=Vector2(84,42)
			3:
				ht=Trial.hand(3)
				show=.65
				arc=107.
			13:
				ht=Trial.hand(13)
				show=.12
				arc=105.
		if slot_id in [61,62,3,13,109]:
			mount=ht+Vector2.from_angle(deg_to_rad(arc))*((8.+34.*show)*1.132)
			tilt=arc-180.
		var weapon_layers=[{"asset":"sheathed" if show==0 else "scabbard","slot":"front","hand_uv":mount/size,"angle":deg_to_rad(tilt),"scale":.805}]
		if show>0:
			weapon_layers.append({"asset":"drawn","slot":"front","hand_uv":ht/size,"angle":deg_to_rad(arc),"scale":.566,"exposed":show,"long_axis":.66 if slot_id==4 and motion.clip==&"attack_1" else 1.})
		return {"character":"qingya","sword_state":"sheathed" if show==0 else "drawn","layers":weapon_layers}
	if slot_id>=100:back=Vector2(85,41)/size
	if slot_id in [102,103]:back=Vector2(94,47)/size
	if slot_id>=64 and slot_id<70:
		back=Vector2([96,103,106,109,108,100][slot_id-64],[74,74,76,78,77,74][slot_id-64])/size
	if slot_id in [46,47]:back=Vector2(80,42)/size
	if slot_id in [44,45]:
		return {"character":"qingya","sword_state":"sheathed","layers":[{"asset":"sheathed","slot":"behind","hand_uv":Vector2(107,39)/size,"angle":deg_to_rad(231.),"scale":.805}]}
	var layers := [{"asset": "sheathed" if state == "sheathed" else "scabbard",
		"slot": "front", "hand_uv": back, "angle": deg_to_rad(-56.0 if slot_id in [46,47] else float(f.sheath_angle)), "scale": 0.625}]
	if state != "sheathed":
		var ratio := 0.5275
		layers.append({"asset": "drawn", "slot": "front", "hand_uv": grip, "angle": swing, "scale": ratio, "exposed": f.get("exposed", 1.0)})
	return {"character": "qingya", "sword_state": state, "layers": layers}


# Restore the near sleeve from this exact body frame over the back mount.
# The hand-held blade is drawn by the next layer, above the sleeve.
# Only the transient flash is moved. Keep the collision event intact.
# Coordinates in fighter space, measured at the outer edge of the two wrapped wrists.
static func bracer(guard,dt:int)->Vector2:
	var t=clampi(dt,0,3)
	if guard.kind==3:
		return Vector2(guard.x+guard.face*[11.5,10.,9.5,9.][t],guard.y-[39.5,38.,41.,43.][t])
	return Vector2(guard.x+guard.face*[11.5,11.,11.5,12.][t], guard.y-[35.,33.5,32.5,32.][t])

static func edge_flash(p, motion, target, fallback:Vector2)->Vector2:
	if Trial.slot(motion) not in [2,335]:return fallback
	for item in describe(p,motion).layers:
		if item.asset!="drawn":continue
		var offset:Vector2=(item.hand_uv*motion.texture().get_size()-motion.anchor)*motion.pose_scale
		var grip:Vector2=(Vector2(p.x,p.y)+offset*Vector2(p.face,1)).round()
		var axis:=Vector2.from_angle(item.angle)*Vector2(p.face,1)
		var reach:=42.0*float(item.scale)*float(item.get("long_axis",1.))
		var near_x:=float(target.x-p.face*4)
		var point:=grip+axis*clampf((near_x-grip.x)/axis.x,5.,reach)
		if absf(point.x-target.x)<=14.0:return point
	return fallback

static func _draw_near_arm(c: CanvasItem, motion, feet: Vector2, angle: float, face: float, scale: float, tint: Color) -> void:
	var pose: Dictionary = motion.current
	if not pose.has("near_arm"):
		return
	var body := motion.texture() as AtlasTexture
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var mul=1.0
	if Trial.slot(motion)>=0:
		body=Trial.card(Trial.slot(motion))
		mul=body.region.size.x/192.
	var size := body.atlas.get_size()
	for point in pose.near_arm:
		var xy := Vector2(point[0], point[1])
		points.append(xy - motion.anchor)
		uv.append((body.region.position + xy*mul) / size)
	c.draw_set_transform(feet, angle, Vector2(face * scale, scale))
	c.draw_colored_polygon(points, tint, uv, body.atlas)


static func _draw_slot(
	c: CanvasItem,
	p,
	motion,
	feet: Vector2,
	character_angle: float,
	face: float,
	pose_scale: float,
	tint: Color,
	slot: String,
	chapter_light := false,
	duel_light := false
) -> void:
	var description := describe(p, motion)
	var character := String(description.get("character", ""))
	if character == "":
		return
	var layers: Array = description.get("layers", []) as Array
	var frame_size: Vector2 = motion.texture().get_size()
	# The combat rim intentionally fattens a distant weapon. On a close-up
	# expose the inlaid pixels of the original blade and lacquer instead.
	var detail:bool=duel_light and p.has_meta(&"entrance_origin")
	var focus:=smoothstep(1.15,2.07,float(c.get("camera_zoom"))) if detail and c.get("camera_zoom")!=null else 0.
	if character=='qingya' and Trial.slot(motion)>=0:focus=.94
	for item: Dictionary in layers:
		if String(item.get("slot", "")) != slot:
			continue
		var uv: Vector2 = item.get("hand_uv", Vector2(0.5, 0.5)) as Vector2
		var local_hand := Vector2(
			uv.x * frame_size.x - motion.anchor.x,
			uv.y * frame_size.y - motion.anchor.y
		)
		var scaled_local := Vector2(
			local_hand.x * face * pose_scale,
			local_hand.y * pose_scale
		)
		var hand_world := feet + scaled_local.rotated(character_angle)
		var native_angle := float(item.get("angle", 0.0))
		# Blade banks away from the defender's bracer on block, in either draw order.
		var along:=float(item.get("long_axis",1.0))
		if character=="qingya" and item.asset=="drawn" and Trial.slot(motion) in [2,96,97,98] and p.move==1 and p.contact and not p.confirmed:
			var elapsed:=clampi(int(p.age)-4,0,3)
			native_angle=deg_to_rad([-45.,-42.,-33.,-15.][elapsed])
			along=[.66,.65,.68,.83][elapsed]
			if duel_light and c.get("players")!=null and c.players.size()==2:
				var foe=c.players[1] if c.players[0]==p else c.players[0]
				if foe.kind==4 and foe.state==foe.State.BLOCK:
					# Full deflection stops against the lower rib of the open fan.
					native_angle=deg_to_rad([-53.,-42.,-37.,-21.][elapsed])
					along=[.77,.65,.54,.64][elapsed]
				elif foe.kind in [1,3] and foe.state==foe.State.BLOCK:
					var hit:=bracer(foe,elapsed)+Vector2(0,280)
					var vec:=hit-hand_world.round()
					vec.x*=face
					if vec.x>0.0:
						# A short recoil of the shoulder replaces shrinking the sword.
						# Let the braced gauntlets intercept the edge.
						native_angle=vec.angle()
						along=1.0
		# Close-in parry against the automaton. Raise the intact sword outside
		# the lead knuckles. This affects only the illustration, never contact.
		if character=="qingya" and item.asset=="drawn" and duel_light and motion.clip==&"guard" and Trial.slot(motion) in range(112,118) and c.get("players")!=null and c.players.size()==2:
			var rival=c.players[1] if c.players[0]==p else c.players[0]
			if rival.kind==8 and rival.works.operational() and not rival.works.passive:
				var gap=(rival.works.x-p.x)*face
				var near=1.0-smoothstep(38.,65.,float(gap))
				var tilt=deg_to_rad(-71. if p.state==p.State.BLOCK else -69.)
				native_angle=lerp_angle(native_angle,tilt,near)
		var world_angle := (
			native_angle
			if face > 0.0
			else -native_angle
		) + character_angle
		var asset := String(item.get("asset", ""))
		var texture := _cell(character, asset)
		if texture == null:
			continue
		var draw_scale := float(item.get("scale", 1.0))
		if duel_light:
			if asset in ["sheathed","scabbard"]:draw_scale=.805
			elif asset=="drawn":draw_scale=.566

		var pivot := _pivot(character, asset)
		c.draw_set_transform(
			hand_world.round(),
			world_angle,
			Vector2(face * draw_scale * along, draw_scale * float(item.get("width", 1.0)) *
				(1.-.22*focus if character=="qingya" else 1.))
		)
		var exposed := float(item.get("exposed", 1.0))
		var color := Color(tint.r, tint.g, tint.b, 1.0)
		# In a distant aerial shot the scabbard would be under two pixels wide.
		# Respect the draw length and paint the sleeve last, even during the draw.
		var size := Vector2(15 + round(34 * exposed), 64) if exposed < 1.0 and asset == "drawn" else texture.get_size()
		var local := Rect2(-pivot, size)
		var src := Rect2(Vector2.ZERO, size)
		var enamel := color
		if character=="xuanyi" and Trial.slot(motion)>=80 and asset in ["closed","half"]:
			if not folding:
				var source=Sheets.image(Sheets.ROOT+"/FanHD/fan_4x.png")
				source.generate_mipmaps()
				folding=CanvasTexture.new()
				folding.diffuse_texture=ImageTexture.create_from_image(source)
				folding.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var fold_index=int(item.get("fold",1 if asset=="half" else 0))
			c.draw_set_transform(hand_world,world_angle,Vector2(face,1.)*draw_scale)
			c.draw_texture_rect_region(folding,Rect2(-12,-21,48,42),Rect2(fold_index*192,0,192,168),color)
			var art=Trial.card(Trial.slot(motion))
			var wrist=uv*frame_size
			c.draw_set_transform(hand_world, character_angle, Vector2(face*pose_scale,pose_scale))
			c.draw_texture_rect_region(art,Rect2(-3,-2.8,6,5.6),Rect2((wrist-Vector2(3,2.8))*3.,Vector2(18,16.8)),color)
			continue
		if character=="xuanyi" and Trial.slot(motion)>=80 and asset=="open":
			if not crane:
				var source=Sheets.image(Sheets.ROOT+"/fan.png")
				source.fix_alpha_edges()
				source.resize(196,180,Image.INTERPOLATE_LANCZOS)
				crane=CanvasTexture.new()
				crane.diffuse_texture=ImageTexture.create_from_image(source)
				crane.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			c.draw_texture_rect(crane,Rect2(-28.1,-28.9,73.,58.3),false,color)
			continue
		if character=="qingya" and Trial.slot(motion)>=0:
			Trial.weapon(c,asset,exposed,color,draw_scale)
			if asset=="sheathed" and slot=="front":
				var tile_id=Trial.slot(motion)
				var art=Trial.card(tile_id)
				if NEAR_RIM.has(tile_id):
					# Paint the original cel at its original coordinates above the sheath.
					var outline=NEAR_RIM[tile_id]
					var points=PackedVector2Array()
					var uv_list=PackedVector2Array()
					for j in range(0,outline.size(),2):
						var xy=Vector2(outline[j],outline[j+1])
						points.append(xy-motion.anchor)
						uv_list.append((art.region.position+xy*3.)/art.atlas.get_size())
					c.draw_set_transform(feet,character_angle,Vector2(face*pose_scale,pose_scale))
					c.draw_colored_polygon(points,color,uv_list,art.atlas)
				if PIVOT_GRIP.has(tile_id):
					var xy=PIVOT_GRIP[tile_id]
					var palm=Vector2(xy[0],xy[1])
					var top=palm-Vector2(2.7,2.7)
					c.draw_set_transform(feet,character_angle,Vector2(face*pose_scale,pose_scale))
					c.draw_texture_rect_region(art,Rect2(top-motion.anchor,Vector2(5.4,5.4)),Rect2(top*3.,Vector2(16.2,16.2)),color)
			if asset=="drawn" or (asset=="sheathed" and (Trial.slot(motion) in [127,167] or (Trial.slot(motion)>=52 and Trial.slot(motion)<64))):
				var wrist=uv*frame_size if asset=="drawn" else Vector2(93.25,34) if Trial.slot(motion)==167 else Vector2(92.7,28.4) if Trial.slot(motion)==127 else Vector2(93,25)
				var art=Trial.card(Trial.slot(motion))
				var unit=art.region.size.x/192.
				var point=feet+((wrist-motion.anchor)*Vector2(face,1.)*pose_scale).rotated(character_angle)
				c.draw_set_transform(point,character_angle,Vector2(face,1.)*pose_scale)
				c.draw_texture_rect_region(art,Rect2(-2.5,-2.5,5,5),Rect2((wrist-Vector2(2.5,2.5))*unit,Vector2(5,5)*unit),color)
			continue
		if chapter_light:
			var steel := character == "qingya"
			var rim := Color(3.5, 6.4, 6.6, .88) if steel else Color(3.3, 4.5, 2.4, .86)
			var offset := Vector2(0, -1.18 if steel else -1.32)
			if asset in ["sheathed", "scabbard"]:
				c.draw_texture_rect_region(texture, Rect2(-pivot - offset, size), src, Color(.13, .08, .17))
			c.draw_texture_rect_region(texture, Rect2(-pivot + offset, size), src, rim)
			enamel = Color(1.34, 1.39, 1.52) if steel else Color(1.2, 1.17, 1.05)
		elif duel_light:
			var blade:=character=="qingya"
			var worn:=asset in ["sheathed","scabbard"]
			var d:=Vector2(0.,1.08 if worn else 1.42)
			var rim:=Color(3.4,4.5,4.6,.72) if blade else Color(2.46,3.5,1.84,.74)
			var shade:=Color("100d23ad")
			shade.a*=1.-focus*.85
			rim.a*=1.-focus*.94
			c.draw_texture_rect_region(texture,Rect2(-pivot+d,size),src,shade)
			c.draw_texture_rect_region(texture,Rect2(-pivot-d,size),src,rim)
			enamel=Color(1.32,1.25,1.18) if blade else Color(1.25,1.1,1.13)
		if duel_light or chapter_light or (asset == "drawn" and exposed < 1.0):
			c.draw_texture_rect_region(texture, local, src, enamel)
		else:
			c.draw_texture(texture, -pivot, color)
		if asset in ["sheathed", "scabbard"]:
			if duel_light and focus<1.:
				# Pale inlaid line, gilt scabbard end, cross-guard and bound grip.
				var alpha:=1.-focus
				c.draw_line(Vector2(-28,-1),Vector2(-2,-1),Color("7ce8ee",alpha),1.05)
				c.draw_line(Vector2(-29,-2),Vector2(-29,2),Color("ffe395",alpha),2.)
				if asset=="sheathed":
					c.draw_line(Vector2(-1,-6),Vector2(-1,6),Color("11112d",alpha),3.8)
					c.draw_line(Vector2(-1,-6),Vector2(-1,6),Color("ffd785",alpha),1.55)
					c.draw_line(Vector2(1,0),Vector2(13,0),Color("211325",alpha),3.7)
					for x in [3,6,9,12]:c.draw_line(Vector2(x,-1.3),Vector2(x+1,1.3),Color("ffd47d",alpha),1.65)
			if slot!="behind":_draw_near_arm(c, motion, feet, character_angle, face, pose_scale, tint)
		else:
			var patch := Rect2(uv * frame_size - Vector2(2, 2), Vector2(5, 5))
			c.draw_set_transform(hand_world.round(), character_angle, Vector2(face * pose_scale, pose_scale))
			if Trial.slot(motion)>=0:
				c.draw_texture_rect_region(Trial.card(Trial.slot(motion)),Rect2(-Vector2(2,2),patch.size),Rect2(patch.position*3,patch.size*3),color)
			else:c.draw_texture_rect_region(motion.texture(), Rect2(-Vector2(2, 2), patch.size), patch, color)
	c.draw_set_transform(Vector2.ZERO)


static func draw_behind(
	c: CanvasItem,
	p,
	motion,
	feet: Vector2,
	character_angle: float,
	face: float,
	pose_scale: float,
	tint: Color
) -> void:
	_draw_slot(c, p, motion, feet, character_angle, face, pose_scale, tint, "behind")


static func draw_front(
	c: CanvasItem,
	p,
	motion,
	feet: Vector2,
	character_angle: float,
	face: float,
	pose_scale: float,
	tint: Color,
	chapter_light := false,
	duel_light := false
) -> void:
	_draw_slot(c, p, motion, feet, character_angle, face, pose_scale, tint, "front", chapter_light,duel_light)



static func draw_flying_fan(c: CanvasItem, p, motion, effects: bool) -> void:
	var flight: Dictionary = p.fan
	var center := Vector2(flight.x, 280 + flight.y)
	var face := float(flight.face)
	var spin := 0.54 * float(flight.ticks) * face
	var fan_scale := 0.46
	if flight.back >= 0:
		# Recompute the catch in the live grip pose even if the owner dashes or turns.
		var hand: Array = motion.current.hand
		var facing := float(motion.facing)
		var grip: Vector2 = Vector2(p.x, 280 + p.y) + motion.visual_offset
		grip += (Vector2(hand[0], hand[1]) - motion.anchor) * Vector2(facing, 1) * motion.pose_scale
		var t := float(flight.back) / float(p.FAN_RETURN_TICKS)
		var catch_angle := deg_to_rad(float(motion.current.angle)) * facing
		var target := grip + Vector2.from_angle(catch_angle) * (9.0 * facing)
		var progress := t + t * t * (1.0 - t)
		var arc := 4.0 * progress * (1.0 - progress)
		center = center.lerp(target, progress) + Vector2(-face * 9.0, -62.0) * arc
		var align := smoothstep(0.78, 1.0, t)
		var final_spin: float = 0.54 * (float(flight.ticks - flight.back) + p.FAN_RETURN_TICKS) * face
		spin += wrapf(catch_angle + (PI if facing < 0 else 0.0) - final_spin, -PI, PI) * align
	if effects:
		motion.trace_fan(int(flight.ticks), center)
		CombatFX.flying_fan_petals(c, motion.fan_path, spin, flight)
	c.draw_set_transform(center, spin, Vector2.ONE * fan_scale)
	c.draw_texture(_cell("xuanyi", "open"), -Vector2(30, 32))
	c.draw_set_transform(Vector2.ZERO)

	if effects:
		CombatFX.fan_foreground(c, center, spin, flight)


static func warm(id:String) -> bool:
	if not FileAccess.file_exists(DATA_PATH):
		return false
	_ensure_loaded()
	return _data.get("cells",{}).has(id) and not _cell_textures.is_empty()
