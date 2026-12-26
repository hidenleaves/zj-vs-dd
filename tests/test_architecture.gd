extends SceneTree
## Locks the saved/online identities and the direction of presentation dependencies.
const Roster = preload("res://scripts/characters/roster.gd")
const LobbyFighter = preload("res://scripts/menu/lobby_fighter.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")

var checks := 0
var failures := 0


func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var Capture = load("res://scripts/recording/match_capture.gd")
	var Select = load("res://scripts/select.gd")
	var ids := ["zj", "boxer", "xuanling", "naruto", "yanqiu", "xuanyi", "qingya", "yanchi","shenbaiye"]
	var kinds := [0, 1, 0, 2, 3, 4, 5, 6, 7]
	var controller := AI.new()
	verify(Select.NAMES.size() == Roster.IDS.size(), "selection has every fighter")
	var portraits:=Roster.portraits()
	verify(portraits.size()==Roster.COUNT,"every fighter has a headshot")
	for i in ids.size():
		var fighter := Duel.Fighter.new(160)
		fighter.select(kinds[i], i == 2)
		verify(Roster.slot_for(fighter.kind, fighter.spirit) == i, "slot %d" % i)
		verify(Capture.character_id(fighter) == ids[i], "history id %d" % i)
		var expected:= "res://assets/characters/shenbaiye/face.png" if i==8 else "res://assets/ui/headshots/%s.png"%ids[i]
		verify(portraits[i]!=null and portraits[i].resource_path==expected,"headshot id %d"%i)
		verify(Select.NAMES[i] == Roster.CHARACTER_NAMES[ids[i]], "name %d" % i)
		var snapshot := controller._fighter_snapshot(fighter)
		verify(controller._role_strategy(snapshot).id == ids[i], "AI role %d" % i)
		verify(LobbyFighter.ORDER.count(i) == 1, "lobby rotation %d" % i)

		var rules = Duel.Fighter.Moves.rules_for(fighter.kind, fighter.spirit)
		verify(rules.resource_path == "res://scripts/characters/%s/rules.gd" % ids[i], "rules %s" % ids[i])
		var original: int = fighter.moves[1].damage
		fighter.moves[1].damage = -1
		var fresh := Duel.Fighter.Moves.profile(fighter.kind, fighter.spirit)
		verify(fresh[1].damage == original, "independent move table %s" % ids[i])
		var pose = Duel.motion_for(fighter)
		verify((pose == null) == (i == 0), "pose selection %s" % ids[i])
		if pose != null:
			verify(pose != Duel.motion_for(fighter), "isolated sampler %s" % ids[i])
	for folder_name in ["combat", "characters"]:
		check_dependencies("res://scripts/" + folder_name)

	var capture = Capture.new()
	var duel := Duel.new()
	var history = root.get_node("MatchLog")
	var was_enabled := bool(history.recording_enabled)
	history.recording_enabled = false
	capture.begin(duel, controller, "local")
	verify(not capture.match_capture_active, "disabled recorder stays closed")
	capture.abort()
	capture.abort()
	verify(capture.duel == null and capture.players.is_empty(), "release session references")
	history.recording_enabled = was_enabled

	var folder := "res://scripts/presentation/fx/"
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"): continue
		var source := FileAccess.get_file_as_string(folder + file)
		for dependency in ["presentation/combat_fx.gd","scripts/arena.gd","scripts/menu/","scripts/recording/"]:
			verify(not source.contains(dependency), "%s must not depend on %s" % [file, dependency])
	print("ARCHITECTURE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func check_dependencies(folder: String) -> void:
	for child in DirAccess.get_directories_at(folder):
		check_dependencies(folder.path_join(child))
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"):
			continue
		var path := folder.path_join(file)
		var source := FileAccess.get_file_as_string(path)
		verify(not source.contains("res://scripts/presentation/"), "render dependency in " + path)
