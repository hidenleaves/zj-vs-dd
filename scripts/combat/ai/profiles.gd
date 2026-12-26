extends RefCounted
## Difficulty presets and fighter-specific distance/action weights.
const PROFILE := [
	{
		"name": "简单",
		"reaction": 24,
		"decision_min": 10,
		"decision_max": 14,
		"defense": 0.20,
		"combo": 0.25,
		"punish": 0.10,
		"mistake": 0.35,
		"habit": 0.0,
		"aggression": 0.48,
	},
	{
		"name": "普通",
		"reaction": 18,
		"decision_min": 8,
		"decision_max": 11,
		"defense": 0.40,
		"combo": 0.50,
		"punish": 0.30,
		"mistake": 0.20,
		"habit": 0.15,
		"aggression": 0.55,
	},
	{
		"name": "困难",
		"reaction": 13,
		"decision_min": 6,
		"decision_max": 9,
		"defense": 0.60,
		"combo": 0.75,
		"punish": 0.55,
		"mistake": 0.12,
		"habit": 0.35,
		"aggression": 0.63,
	},
	{
		"name": "专家",
		"reaction": 9,
		"decision_min": 5,
		"decision_max": 7,
		"defense": 0.75,
		"combo": 0.90,
		"punish": 0.75,
		"mistake": 0.06,
		"habit": 0.60,
		"aggression": 0.72,
	},
	{
		"name": "大师",
		"reaction": 6,
		"decision_min": 5,
		"decision_max": 7,
		"defense": 0.90,
		"combo": 0.98,
		"punish": 0.90,
		"mistake": 0.02,
		"habit": 0.85,
		"aggression": 0.80,
	},
	{
		"name": "地狱",
		"reaction": 4,
		"decision_min": 3,
		"decision_max": 4,
		"defense": 0.96,
		"combo": 1.0,
		"punish": 0.98,
		"mistake": 0.0,
		"habit": 1.0,
		"aggression": 0.90,
	},
]

static func role_strategy(me: Dictionary, params: Dictionary) -> Dictionary:
	if bool(me["spirit"]):
		return {
			"id": "xuanling",
			"ideal_min": float(params["role.ideal_min"]),
			"ideal_max": float(params["role.ideal_max"]),
			"approach_bias": float(params["role.approach_bias"]),
			"retreat_bias": float(params["role.retreat_bias"]),
			"dash_bias": float(params["role.dash_bias"]),
			"attack_bias": float(params["role.attack_bias"]),
			"skill_bias": float(params["role.skill_bias"]),
			"ranged_bias": float(params["role.ranged_bias"]),
		}
	match int(me["kind"]):
		8:
			return {"id":"moqianji","ideal_min":41.0,"ideal_max":115.0,
				"approach_bias":0.04,"retreat_bias":0.05,"dash_bias":0.03,
				"attack_bias":0.09,"skill_bias":0.04,"ranged_bias":0.09}
		7:
			var night: bool = me.get("phase",0) == 2
			return {"id":"shenbaiye","ideal_min":36.0 if night else 54.0,"ideal_max":66.0 if night else 100.0,
				"approach_bias":0.10 if night else 0.0,"retreat_bias":0.0 if night else 0.12,
				"dash_bias":0.06,"attack_bias":0.08,"skill_bias":0.04,"ranged_bias":0.0}
		6:
			return {"id":"yanchi","ideal_min":52.0,"ideal_max":108.0,
				"approach_bias":0.04,"retreat_bias":0.06,"dash_bias":0.05,
				"attack_bias":0.09,"skill_bias":0.06,"ranged_bias":0.09}
		1:
			return {
				"id": "boxer",
				"ideal_min": 28.0,
				"ideal_max": 82.0,
				"approach_bias": 0.09,
				"retreat_bias": -0.03,
				"dash_bias": 0.07,
				"attack_bias": 0.16,
				"skill_bias": 0.03,
				"ranged_bias": 0.0,
			}
		2:
			return {
				"id": "naruto",
				"ideal_min": 105.0,
				"ideal_max": 350.0,
				"approach_bias": -0.02,
				"retreat_bias": 0.04,
				"dash_bias": 0.02,
				"attack_bias": 0.02,
				"skill_bias": 0.04,
				"ranged_bias": 0.14,
			}
		3:
			return {
				"id": "yanqiu",
				"ideal_min": 55.0,
				"ideal_max": 150.0,
				"approach_bias": 0.03,
				"retreat_bias": 0.05,
				"dash_bias": 0.04,
				"attack_bias": 0.03,
				"skill_bias": 0.07,
				"ranged_bias": 0.11,
			}
		4:
			return {
				"id": "xuanyi",
				"ideal_min": 76.0,
				"ideal_max": 182.0,
				"approach_bias": 0.03,
				"retreat_bias": 0.05,
				"dash_bias": 0.05,
				"attack_bias": 0.04,
				"skill_bias": 0.10,
				"ranged_bias": 0.11,
			}
		5:
			return {
				"id": "qingya",
				"ideal_min": 42.0,
				"ideal_max": 126.0,
				"approach_bias": 0.05,
				"retreat_bias": 0.03,
				"dash_bias": 0.06,
				"attack_bias": 0.08,
				"skill_bias": 0.08,
				"ranged_bias": 0.10,
			}
		_:
			return {
				"id": "zj",
				"ideal_min": 45.0,
				"ideal_max": 118.0,
				"approach_bias": 0.0,
				"retreat_bias": 0.0,
				"dash_bias": 0.0,
				"attack_bias": 0.0,
				"skill_bias": 0.0,
				"ranged_bias": 0.0,
			}
