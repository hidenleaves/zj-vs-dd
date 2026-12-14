extends SceneTree

const Fighter = preload("res://scripts/combat/fighter.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _initialize() -> void:
	call_deferred("run")


func jump_until_landed(fighter, platforms: Array, toward := 1) -> Dictionary:
	fighter.advance({"jump": true}, toward, platforms)
	var apex: int = int(fighter.y)
	for frame in 180:
		if fighter.grounded:
			return {"y": fighter.y, "apex": apex, "frames": frame}
		fighter.advance({}, toward, platforms)
		apex = mini(apex, fighter.y)
	return {"y": fighter.y, "apex": apex, "frames": 180}


func run() -> void:
	var adv = root.get_node("AdventureRun")
	check(adv.STAGE_PLATFORMS.size() == 5, "one platform table per stage")
	check(adv.STAGE_PLATFORMS[0].size() == 4, "street has four roof platforms")
	check(adv.STAGE_PLATFORMS[1].is_empty(), "corridor keeps its wide flat floor")
	check(adv.STAGE_PLATFORMS[2].size() == 1, "moon stage has its ridge platform")
	check(adv.STAGE_PLATFORMS[3].size() == 4, "altar has four pillar tops")
	check(adv.STAGE_PLATFORMS[4].size() == 3, "sky terminal has middle and side decks")

	var single := [{"x_from": 80, "x_to": 140, "y": -60, "kind": "test"}]
	var fighter := Fighter.new(100)
	var landing := jump_until_landed(fighter, single)
	check(landing.y == -60 and fighter.grounded and fighter.support_y == -60, "ascending through and landing on one-way platform")
	check(landing.apex <= -100, "platform does not shorten the jump arc")
	check(fighter.vy == 0, "landing resets vertical speed")

	var edge := Fighter.new(80)
	var missed := jump_until_landed(edge, single)
	check(missed.y == 0 and edge.grounded, "open endpoint does not catch the foot")
	var other_edge := Fighter.new(140)
	check(jump_until_landed(other_edge, single).y == 0, "right endpoint also stays open")

	fighter = Fighter.new(100)
	jump_until_landed(fighter, single)
	for frame in 30:
		fighter.advance({"axis": 1}, 1, single)
	check(fighter.x > 140 and fighter.grounded and fighter.y == 0, "walking off a platform falls back to main floor")

	var stacked := [
		{"x_from": 80, "x_to": 180, "y": -60, "kind": "low"},
		{"x_from": 80, "x_to": 180, "y": -90, "kind": "high"},
	]
	fighter = Fighter.new(120)
	var top := jump_until_landed(fighter, stacked)
	check(top.y == -90 and top.apex <= -100, "descending chooses the highest crossed platform")

	var street: Array = adv.STAGE_PLATFORMS[0]
	fighter = Fighter.new(500)
	var first_roof := jump_until_landed(fighter, street)
	check(first_roof.y == -73, "street ground reaches right awning")
	var upper_roof := jump_until_landed(fighter, street)
	check(upper_roof.y == -135, "right awning reaches high tower roof")

	fighter = Fighter.new(300)
	check(jump_until_landed(fighter, adv.STAGE_PLATFORMS[2]).y == -94, "ground reaches moonlit ridge")
	fighter = Fighter.new(230)
	check(jump_until_landed(fighter, adv.STAGE_PLATFORMS[3]).y == -59, "ground reaches first altar pillar")

	var sky: Array = adv.STAGE_PLATFORMS[4]
	fighter = Fighter.new(180)
	check(jump_until_landed(fighter, sky).y == -31, "ground reaches middle sky deck")
	check(jump_until_landed(fighter, sky).y == -129, "middle sky deck reaches upper deck")

	fighter = Fighter.new(100)
	var normal := jump_until_landed(fighter, [])
	check(normal.y == 0 and fighter.grounded and fighter.support_y == 0, "normal battle still lands on flat ground")
	print("PLATFORMS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
