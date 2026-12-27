extends RefCounted

const AIController = preload("res://scripts/combat/ai_controller.gd")
static var _legacy_ai = null
static var _legacy_level := -1

static func read(i: int,opening:=false) -> Dictionary:
	var prefix := "p%d_" % (i+1)
	var skill := Input.is_action_pressed(prefix+"skill") if opening else Input.is_action_just_pressed(prefix+"skill")
	var guard := Input.is_action_pressed(prefix+"guard")
	if opening:
		return {axis=roundi(Input.get_axis(prefix+"left",prefix+"right")),
			jump=Input.is_action_pressed(prefix+"jump"),burst=Input.is_action_pressed(prefix+"dash"),
			attack=Input.is_action_pressed(prefix+"attack"),guard=guard and not skill,
			ranged=Input.is_action_pressed(prefix+"ranged"),skill=skill,ultimate=skill and guard}
	return {axis=roundi(Input.get_axis(prefix+"left",prefix+"right")),
		jump=Input.is_action_just_pressed(prefix+"jump"), burst=Input.is_action_just_pressed(prefix+"dash"),
		attack=Input.is_action_just_pressed(prefix+"attack"), guard=guard and not skill,
		ranged=Input.is_action_just_pressed(prefix+"ranged"), skill=skill, ultimate=skill and guard}

static func cpu(duel, level := 1) -> Dictionary:
	var wanted := clampi(level, 0, AIController.PROFILE.size() - 1)
	if _legacy_ai == null or _legacy_level != wanted:
		_legacy_ai = AIController.new(1, wanted, 41000 + wanted)
		_legacy_level = wanted
	return _legacy_ai.think(duel)
