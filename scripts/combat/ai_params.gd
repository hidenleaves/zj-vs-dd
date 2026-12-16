extends RefCounted
## Flat parameter registry shared with tools/xuanling_params_schema.json.
## The schema is the single source of truth for defaults, bounds and groups.

const SCHEMA_PATH := "res://tools/xuanling_params_schema.json"

static var _defaults: Dictionary = {}
static var _meta: Dictionary = {}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var file := FileAccess.open(SCHEMA_PATH, FileAccess.READ)
	if file == null:
		push_error("AI params schema missing: %s" % SCHEMA_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AI params schema invalid: %s" % SCHEMA_PATH)
		return
	var params: Dictionary = parsed.get("params", {})
	for key: Variant in params:
		var entry: Dictionary = params[key]
		_defaults[String(key)] = entry.get("default")
		_meta[String(key)] = entry


static func defaults() -> Dictionary:
	_load()
	return _defaults


static func default_value(key: String) -> Variant:
	_load()
	return _defaults.get(key, 0.0)


static func meta(key: String) -> Dictionary:
	_load()
	return _meta.get(key, {})


static func merge(overrides: Dictionary) -> Dictionary:
	_load()
	var out := _defaults.duplicate(true)
	for key: Variant in overrides:
		var name := String(key)
		if not out.has(name):
			continue
		var info: Dictionary = _meta.get(name, {})
		var value: Variant = overrides[key]
		match String(info.get("type", "float")):
			"bool":
				out[name] = bool(value)
			"int":
				out[name] = int(round(float(value)))
			_:
				out[name] = float(value)
		if info.has("min"):
			if typeof(out[name]) == TYPE_INT:
				out[name] = maxi(int(info["min"]), int(out[name]))
			else:
				out[name] = maxf(float(info["min"]), float(out[name]))
		if info.has("max"):
			if typeof(out[name]) == TYPE_INT:
				out[name] = mini(int(info["max"]), int(out[name]))
			else:
				out[name] = minf(float(info["max"]), float(out[name]))
	# Basic structural constraints so PSO can never feed contradictory windows.
	if out.has("profile.decision_min") and out.has("profile.decision_max"):
		if int(out["profile.decision_max"]) < int(out["profile.decision_min"]):
			out["profile.decision_max"] = int(out["profile.decision_min"])
	if out.has("role.ideal_min") and out.has("role.ideal_max"):
		if float(out["role.ideal_max"]) <= float(out["role.ideal_min"]):
			out["role.ideal_max"] = float(out["role.ideal_min"]) + 1.0
	if out.has("xuanling.ranged_gap_min") and out.has("xuanling.ranged_gap_max"):
		if float(out["xuanling.ranged_gap_max"]) <= float(out["xuanling.ranged_gap_min"]):
			out["xuanling.ranged_gap_max"] = float(out["xuanling.ranged_gap_min"]) + 1.0
	if out.has("threat.active_min") and out.has("threat.active_max"):
		if float(out["threat.active_max"]) < float(out["threat.active_min"]):
			out["threat.active_max"] = out["threat.active_min"]
	if out.has("vulnerable.recovery_min") and out.has("vulnerable.recovery_max"):
		if float(out["vulnerable.recovery_max"]) < float(out["vulnerable.recovery_min"]):
			out["vulnerable.recovery_max"] = out["vulnerable.recovery_min"]
	if out.has("master.punish_ranged_gap_min") and out.has("master.punish_ranged_gap_max"):
		if float(out["master.punish_ranged_gap_max"]) <= float(out["master.punish_ranged_gap_min"]):
			out["master.punish_ranged_gap_max"] = float(out["master.punish_ranged_gap_min"]) + 1.0
	var bucket_keys := [
		"habit.distance_bucket_0",
		"habit.distance_bucket_1",
		"habit.distance_bucket_2",
		"habit.distance_bucket_3",
	]
	for i in range(1, bucket_keys.size()):
		if out.has(bucket_keys[i - 1]) and out.has(bucket_keys[i]):
			if float(out[bucket_keys[i]]) < float(out[bucket_keys[i - 1]]):
				out[bucket_keys[i]] = out[bucket_keys[i - 1]]
	return out


static func load_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open AI params file: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AI params file is not a JSON object: %s" % path)
		return {}
	return parsed
