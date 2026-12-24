extends SceneTree
## The desktop shortcut skips the picker, but still needs a verified local
## match and its assets before the arena can register character finishers.
const Loader = preload("res://scripts/select/match_loader.gd")
const Match = Loader.Match


func _initialize() -> void:
	_start_duel.call_deferred()


func _start_duel() -> void:
	var settings = root.get_node("GameInput")
	var teams := []
	for i in 2:
		teams.append([Match.Roster.slot_for(settings.roster[i], settings.xuanling[i])])
	var config := Match.create(Match.Relay.SINGLE, teams, settings.map_id, 1)
	var loader := Loader.new()
	if not await loader.prepare(self, config):
		push_error("本地双人对战资源载入失败 " + loader.failure)
		quit(1)
		return
	var error := loader.start(self, config, false)
	if error != OK:
		push_error("本地双人对战启动失败 " + error_string(error))
		quit(1)
