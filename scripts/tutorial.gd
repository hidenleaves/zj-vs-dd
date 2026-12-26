extends Node

const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

const ArenaScene = preload("res://scenes/arena.tscn")
const Overlay = preload("res://scripts/presentation/tutorial_overlay.gd")
const Controls = preload("res://scripts/combat/controls.gd")
const AIController = preload("res://scripts/combat/ai_controller.gd")

const LESSON_DATA := [
	{
		"id": "move",
		"tag": "基础移动",
		"title": "走位、跳跃与冲刺",
		"lines": ["左右移动改变站位。", "跳跃躲避地面攻击，", "冲刺可以快速接近或拉开。"],
		"goals": ["向左移动", "向右移动", "完成一次跳跃", "完成一次冲刺"],
		"delay": 0.65,
	},
	{
		"id": "attack1",
		"tag": "普攻一段",
		"title": "直拳",
		"lines": ["直拳 · 伤害 {punch}", "起手快，命中后让对手短暂硬直。", "看到命中火花时再按一次普攻。"],
		"goals": ["用直拳命中陪练机器人"],
		"delay": 0.72,
	},
	{
		"id": "attack2",
		"tag": "普攻二段",
		"title": "上勾拳与后撤",
		"lines": ["上勾拳 · 伤害 {upper}", "命中造成较长硬直，玄铃会后撤。", "两段合计 {two} 伤害，可接第三段。"],
		"goals": ["先用直拳命中", "再按普攻接上勾拳"],
		"delay": 0.72,
	},
	{
		"id": "attack3",
		"tag": "普攻三段",
		"title": "摇铃召唤 · 击飞",
		"lines": ["结印后，灵狐从目标脚下跃起，", "造成 {lift} 伤害并把对手击飞。", "三段合计 {three} 伤害，可接第四段追踢。"],
		"goals": ["依次命中直拳与上勾拳", "用灵狐把对手击飞"],
		"delay": 0.78,
	},
	{
		"id": "attack4",
		"tag": "普攻四段",
		"title": "索敌飞踢",
		"lines": ["索敌飞踢 · 伤害 {kick}", "追上被击飞的对手并将其踢倒。", "四段连招  {punch}+{upper}+{lift}+{kick} = {four} 伤害。"],
		"goals": ["连续按普攻打出前三段", "在击飞后接上索敌飞踢"],
		"delay": 0.78,
	},
	{
		"id": "ranged",
		"tag": "独立远攻",
		"title": "白焰光束",
		"lines": ["白焰光束 · 伤害 {beam}", "灵狐从头顶向前发射光束，", "最远 {range} 像素，不消耗能量。"],
		"goals": ["按远攻键命中目标"],
		"delay": 0.76,
	},
	{
		"id": "skill",
		"tag": "普通技能",
		"title": "赤红灵狼",
		"lines": ["摇铃召唤 · 消耗 50 能量", "赤红灵狼自动追咬最多 3 次，", "每次 {bite} 伤害，共 {wolf} 伤害。"],
		"goals": ["消耗 50 能量召唤赤红灵狼"],
		"delay": 1.85,
	},
	{
		"id": "ultimate",
		"tag": "满能量大招",
		"title": "灵狐 · 焚息",
		"lines": ["焚息 · 消耗 100 能量", "满能量时按住防御再按技能。", "最多喷火 {hits} 段，每段 {fire} 伤害，共 {ult}。"],
		"goals": ["按住防御，再按技能释放焚息", "让火焰命中陪练机器人"],
		"delay": 1.65,
	},
]

var arena
var LESSONS:Array=[]
var _combo_hits:=0
var _reset_countdown:=0
var _cached_keys:Dictionary={}
var overlay
var ai
var phase := "welcome"
var stage_index := 0
var progress: Array[bool] = []
var success_clock := 0.0
var practice_runs := 0
var _saved := {}


func _ready() -> void:
	var prefs = get_node("/root/GameInput")
	_saved = {
		"solo": prefs.solo,
		"roster": prefs.roster.duplicate(),
		"xuanling": prefs.xuanling.duplicate(),
		"map_id": prefs.map_id,
	}
	prefs.solo = true
	prefs.roster = [0, 0]
	prefs.xuanling = [true, false]
	prefs.map_id = 0
	arena = ArenaScene.instantiate()
	arena.record_mode_override = "tutorial"
	add_child(arena)
	_build_lessons(arena.players[0].moves)
	prefs.prompt_device_changed.connect(_sync_keys)
	prefs.bindings_changed.connect(_sync_keys)
	_cached_keys = _bindings()
	arena.set_physics_process(false)
	arena.set_process_input(false)
	arena.set_process_unhandled_input(false)
	arena.combat_ai = null
	arena.hud.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	overlay = Overlay.new()
	layer.add_child(overlay)
	overlay.start_requested.connect(start_tutorial)
	overlay.restart_requested.connect(start_practice)
	overlay.menu_requested.connect(exit_to_menu)
	ai = AIController.new(1, 0, 20261214)
	phase = "welcome"
	_refresh_overlay()


func _build_lessons(m:Dictionary):
	# Read the same data used for the actual match, including the normal-chain overrides.
	var values := {"punch":m[1].damage,"upper":m[2].damage,"lift":m[3].damage,"kick":m[7].damage,
		"beam":m[8].damage,"range":m[8].reach,"bite":m[4].damage,"wolf":m[4].damage*3,
		"hits":m[5].hits,"fire":m[5].damage,"ult":m[5].damage*m[5].hits}
	values.two=values.punch+values.upper
	values.three=values.two+values.lift
	values.four=values.three+values.kick
	LESSONS=LESSON_DATA.duplicate(true)
	for lesson in LESSONS:
		for j in lesson.lines.size():lesson.lines[j]=lesson.lines[j].format(values)

func _sync_keys():
	_cached_keys=_bindings()
	_refresh_overlay()

func _exit_tree() -> void:
	if arena != null and is_instance_valid(arena):
		arena.stop_audio()
	var prefs = get_node_or_null("/root/GameInput")
	if prefs != null and not _saved.is_empty():
		prefs.solo = bool(_saved["solo"])
		prefs.roster = _saved["roster"]
		prefs.xuanling = _saved["xuanling"]
		prefs.map_id = int(_saved["map_id"])
	_saved = {}


func _reset_arena() -> void:
	var prefs = get_node("/root/GameInput")
	prefs.solo = true
	prefs.roster = [0, 0]
	prefs.xuanling = [true, false]
	prefs.map_id = 0
	arena._restart()
	arena.combat_ai = null
	arena.hud.visible = false


func start_tutorial() -> void:
	if phase != "welcome":
		return
	prepare_lesson(0)


func prepare_lesson(index: int) -> void:
	if index < 0 or index >= LESSONS.size():
		return
	stage_index = index
	_combo_hits=0
	_reset_countdown=0
	phase = "lesson"
	progress.clear()
	var goals: Array = LESSONS[index]["goals"]
	for _goal in goals:
		progress.append(false)
	success_clock = 0.0
	_reset_arena()
	var p1 = arena.players[0]
	var p2 = arena.players[1]
	match String(LESSONS[index]["id"]):
		"move":
			p1.x = 240
			p2.x = 584
		"ranged":
			p1.x = 170
			p2.x = 320
		"skill":
			p1.x = 170
			p2.x = 300
			p1.energy = 100
		"ultimate":
			p1.x = 170
			p2.x = 280
			p1.energy = 100
		_:
			p1.x = 190
			p2.x = 245
	arena.queue_redraw()
	_refresh_overlay()


func start_practice() -> void:
	if phase not in ["practice", "practice_over"] and phase != "success":
		return
	phase = "practice"
	progress.clear()
	success_clock = 0.0
	practice_runs += 1
	_reset_arena()
	arena.players[0].x = 160
	arena.players[1].x = 480
	arena.queue_redraw()
	ai = AIController.new(1, 0, 20261214 + practice_runs * 97)
	arena.capture.begin(arena.duel,ai,"tutorial")
	arena._announce_start()
	arena._play_round_start()
	_refresh_overlay()


func exit_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton or not event.pressed:return
	if event.button_index==JOY_BUTTON_BACK:exit_to_menu()
	elif event.button_index==JOY_BUTTON_START:
		if phase=="welcome":start_tutorial()
		elif phase=="lesson":prepare_lesson(stage_index)
		elif phase in ["practice","practice_over"]:start_practice()
	else:return
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		exit_to_menu()
	elif phase == "welcome" and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		start_tutorial()
	elif key.keycode == KEY_R and phase in ["lesson", "practice", "practice_over"]:
		get_viewport().set_input_as_handled()
		if phase == "lesson":
			prepare_lesson(stage_index)
		else:
			start_practice()
	elif phase == "practice_over" and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		start_practice()


func _physics_process(delta: float) -> void:
	if phase == "welcome" or phase == "practice_over":
		return
	var local_input := Controls.read(0)
	advance_frame(local_input, {}, delta)


## Public single-frame entry used by the scene loop and headless tutorial tests.
func advance_frame(input: Dictionary, opponent: Dictionary = {}, delta: float = 1.0 / 60.0) -> void:
	if phase == "lesson":
		if _reset_countdown>0:
			_reset_countdown-=1
			if _reset_countdown==0:prepare_lesson(stage_index)
		else:
			var before:int=arena.duel.tick
			arena._advance_match([input, {}])
			# Hitstop preserves the last contact for drawing, never score it twice.
			if before!=arena.duel.tick:_evaluate_lesson(input)
			var p=arena.players[0]
			# A KO, a spent ultimate or a whiff must not leave the student stranded.
			var dry:bool=stage_index>=6 and p.state==p.State.FREE and p.energy<(100 if stage_index==7 else 50)
			if phase=="lesson" and not _awaiting_fall() and (dry or arena.players[1].health==0):_reset_countdown=54
	elif phase == "success":
		arena._advance_match([{}, {}])
		success_clock = maxf(0.0, success_clock - delta)
		if success_clock <= 0.0 and not _awaiting_fall():
			_finish_success()
	elif phase == "practice":
		var bot_input: Dictionary = opponent if not opponent.is_empty() else ai.think(arena.duel)
		arena._advance_match([input, bot_input])
		if arena.duel.result != "":
			phase = "practice_over"
	_refresh_overlay()


func _evaluate_lesson(input: Dictionary) -> void:
	var p1 = arena.players[0]
	var id := String(LESSONS[stage_index]["id"])
	if stage_index in [1,2,3,4]:
		for event in arena.duel.impacts:
			if int(event.source)!=0 or event.blocked:continue
			var step := [1,2,3,7].find(int(event.move))+1
			if step==1 or step!=_combo_hits+1:
				_combo_hits=0
				progress.fill(false)
			if step==_combo_hits+1:_combo_hits=step
	match id:
		"move":
			var axis := int(input.get("axis", 0))
			if p1.moving and axis < 0:
				_mark_goal(0)
			if p1.moving and axis > 0:
				_mark_goal(1)
			if not p1.grounded:
				_mark_goal(2)
			if p1.state == p1.State.DASH or p1.dash > 0:
				_mark_goal(3)
		"attack1","attack2","attack3","attack4":
			if _combo_hits>=maxi(1,stage_index-1):_mark_goal(0)
			if _combo_hits>=stage_index:_mark_goal(progress.size()-1)
		"ranged":
			for event in arena.duel.impacts:
				if int(event.source) == 0 and not bool(event.blocked) and int(event.move) == 8:
					_mark_goal(0)
		"skill":
			if not arena.duel.wolves[0].is_empty() and p1.energy <= 50:
				_mark_goal(0)
		"ultimate":
			if p1.state == p1.State.ATTACK and p1.move == 5:
				_mark_goal(0)
			for event in arena.duel.impacts:
				if int(event.source) == 0 and not bool(event.blocked) and int(event.move) == 5:
					_mark_goal(1)
	if not progress.has(false):
		_complete_lesson()


func _mark_goal(index: int) -> void:
	if index >= 0 and index < progress.size():
		progress[index] = true


func _awaiting_fall() -> bool:
	return arena.duel.closing_ultimate() or arena.duel.pending_result!=""


func _complete_lesson() -> void:
	if phase != "lesson":
		return
	MenuSounds.play(self, "reward")
	phase = "success"
	success_clock = float(LESSONS[stage_index]["delay"])
	_refresh_overlay()


func _finish_success() -> void:
	if stage_index + 1 < LESSONS.size():
		prepare_lesson(stage_index + 1)
	else:
		start_practice()


func _bindings() -> Dictionary:
	var prefs = get_node("/root/GameInput")
	return {
		"left": prefs.prompt_text("p1_left"),
		"right": prefs.prompt_text("p1_right"),
		"jump": prefs.prompt_text("p1_jump"),
		"dash": prefs.prompt_text("p1_dash"),
		"attack": prefs.prompt_text("p1_attack"),
		"guard": prefs.prompt_text("p1_guard"),
		"skill": prefs.prompt_text("p1_skill"),
		"ranged": prefs.prompt_text("p1_ranged"),
	}


func _key_hint(id: String, keys: Dictionary) -> String:
	match id:
		"move":
			return "%s/%s 移动  %s 跳  %s 冲刺" % [keys.left, keys.right, keys.jump, keys.dash]
		"attack1":
			return "%s  ·  普攻 / 直拳" % keys.attack
		"attack2":
			return "%s  →  %s  ·  再按一次" % [keys.attack, keys.attack]
		"attack3":
			return "%s  →  %s  →  %s" % [keys.attack, keys.attack, keys.attack]
		"attack4":
			return "%s → %s → %s → %s  四连" % [keys.attack, keys.attack, keys.attack, keys.attack]
		"ranged":
			return "%s  ·  独立远攻" % keys.ranged
		"skill":
			return "%s  ·  50 能量召唤灵狼" % keys.skill
		"ultimate":
			return "按住 %s  +  %s  ·  100 能量" % [keys.guard, keys.skill]
	return ""


func _refresh_overlay() -> void:
	if overlay == null:
		return
	var keys := _cached_keys
	var view := {"phase": phase, "bindings": keys,
		"rival_hp": arena.players[1].health, "rival_energy": arena.players[1].energy,
		"chain": arena.hud.counts[0], "best": arena.hud.best[0],
		"clock": arena.duel.tick}
	if phase in ["lesson", "success"]:
		var lesson: Dictionary = LESSONS[stage_index].duplicate(true)
		lesson["key_hint"] = _key_hint(String(lesson["id"]), keys)
		var p=arena.players[0]
		var ready:bool=stage_index in [2,3,4] and _combo_hits>0 and _combo_hits<stage_index and p.confirmed and p.state==p.State.ATTACK and p.command!=1
		if _reset_countdown>0:lesson.key_hint="正在复位，准备再试"
		elif ready:lesson.key_hint="现在按  %s   ·   第 %d 段"%[keys.attack,_combo_hits+1]
		var goals: Array = []
		for index in progress.size():
			goals.append({"text": String(LESSONS[stage_index]["goals"][index]), "done": progress[index]})
		view.merge({
			"stage_index": stage_index,
			"total": LESSONS.size(),
			"lesson": lesson,
			"goals": goals,
			"success": phase == "success",
			"recovery": _reset_countdown>0,
			"ready": ready,
			"combo_hits": _combo_hits,
			"health": arena.players[0].health,
			"energy": arena.players[0].energy,
		}, true)
	elif phase in ["practice", "practice_over"]:
		var legend := "%s/%s 移动  %s 跳  %s 冲刺  %s 普攻  %s 防御  %s 技能  %s 远攻" % [
			keys.left, keys.right, keys.jump, keys.dash, keys.attack, keys.guard, keys.skill, keys.ranged,
		]
		view.merge({
			"health": arena.players[0].health,
			"energy": arena.players[0].energy,
			"practice_result": String(arena.duel.result),
			"legend": legend,
		}, true)
	overlay.sync(view)
