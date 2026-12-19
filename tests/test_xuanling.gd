extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")
## Integration and invariance tests. Run after import with --fixed-fps 60.
const Duel = preload("res://scripts/combat/duel.gd")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const State = Duel.Fighter.State

var checks := 0
var failures := 0
var ticks_compared := 0
var prefs
var arena
var touched := {}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, context: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			printerr("FAIL ",context)

func _pair(d) -> Array:
	var out := [d.tick,d.freeze,d.result,d.pending_result,d.ko_slow_clock,d.guard_held,d.impacts.size()]
	for p in d.players:
		out.append([p.kind,p.face,p.x,p.y,p.vy,p.health,p.energy,p.state,p.move,p.age,p.lock,
			p.dash,p.cooldown,p.recoil,p.hits,p.command,p.ttl,p.contact,p.fallen,p.juggled,
			p.strike(),p.hurt(),p.air_used])
	return out

func _compare(bare, cmds: Array) -> void:
	var before: int = arena.duel.tick
	var poses: Array = []
	for visual in arena.costumes:
		poses.append([visual.animation,visual.frame,visual.time])
	bare.advance(cmds)
	arena._advance_match(cmds)
	ticks_compared += 1
	check(_pair(bare)==_pair(arena.duel),"combat drift at %d" % ticks_compared)
	for i in 2:
		var v = arena.costumes[i]
		var p = arena.players[i]
		touched[v.clip] = true
		if before==arena.duel.tick and arena.duel.cinematic.get("phase",&"")!=&"stop":
			check(poses[i]==[v.animation,v.frame,v.time],"pose advanced during freeze")
		if p.state==State.ATTACK:
			if p.move!=6 or p.y<0:
				var expected = Motion.CHAIN[p.move] if Motion.CHAIN.has(p.move) else Motion.MOVES[p.move]
				check(v.clip==expected and v.time==p.age-1,"attack sync")
		var face: int = p.visual_facing
		check(String(v.animation).ends_with("_left")==bool(face<0),"wrong direction")
		check(v.texture().get_size()==Vector2(80,64),"texture not cropped")

func _reset() -> Duel:
	arena._restart()
	for fighter in arena.players:
		fighter.select(0,true)
	var sim := Duel.new()
	for fighter in sim.players:
		fighter.select(0,true)
	return sim

func _exercise_match() -> void:
	var bare := _reset()
	for i in 36:
		_compare(bare,[{axis=1},{axis=-1}])
	for i in 86:
		_compare(bare,[{attack=i in [0,10,24]},{guard=i<8}])
	bare = _reset()
	for i in 74:
		_compare(bare,[{axis=1,burst=i==2,jump=i==10,attack=i==15},{axis=-1,jump=i==17}])
	bare = _reset()
	for i in 44:
		_compare(bare,[{jump=i==0},{}])
	# Cross in the air to force a facing swap without changing a simulation value.
	bare = _reset()
	for d in [bare,arena.duel]:
		d.players[0].x = 280
		d.players[1].x = 330
	for i in 34:
		_compare(bare,[{jump=i==0,axis=1},{axis=-1}])
	check(arena.players[0].face==-1,"cross-over did not turn")
	for i in 20:
		_compare(bare,[{},{}])
	bare = _reset()
	for i in 88:
		_compare(bare,[{axis=1 if i<53 else 0},{axis=-1 if i<43 else 0,skill=i==44}])
	bare = _reset()
	for d in [bare,arena.duel]:
		d.players[0].x=260
		d.players[1].x=315
		d.players[0].energy=100
	var accents: Array = []
	var last_hits := 0
	for i in 190:
		_compare(bare,[{skill=i==0,ultimate=i==0},{}])
		var p = arena.players[0]
		if p.hits>last_hits:
			accents.append(p.age)
			last_hits=p.hits
	check(accents==[17,26,35,44,53,62,71,80],"ultimate accents %s"%str(accents))
	check(arena.players[1].health==68 and arena.players[1].state==State.FREE,"ultimate recovery")
	bare = _reset()
	for d in [bare,arena.duel]:
		d.players[0].x=160
		d.players[1].x=210
	for i in 82:
		_compare(bare,[{attack=i in [0,9,21]},{}])
	check(arena.players[1].health==85,"three-strike link")
	bare = _reset()
	for d in [bare,arena.duel]:
		d.players[0].x=160
		d.players[1].x=205
		d.players[1].health=4
	for i in 140:
		_compare(bare,[{attack=i==0},{}])
		if arena.duel.result != "":
			break
	check(arena.duel.result=="P1 WINS" and arena.costumes[1].animation==&"down_left" and arena.costumes[1].frame==7,
		"KO result=%s pose=%s frame=%d state=%d lock=%d tick=%d" % [arena.duel.result,arena.costumes[1].animation,arena.costumes[1].frame,arena.players[1].state,arena.players[1].lock,arena.duel.tick])
	arena._restart()
	check(arena.costumes[1].animation==&"idle_left" and arena.costumes[1].frame==0,"restart appearance")
	var before_pause: int = arena.costumes[0].time
	arena._open_menu("main")
	arena._physics_process(0.0)
	check(arena.duel.tick==0 and arena.costumes[0].time==before_pause and before_pause==0,"pause")
	arena._close_menu()
	for name in [&"idle",&"run",&"dash",&"jump_rise",&"jump_fall",&"land",&"air_kick",&"straight",&"upper",&"seal",&"guard",&"hurt",&"seal",&"down",&"rise",&"ultimate"]:
		check(touched.has(name),"missing gameplay pose "+String(name))

func _all_poses() -> void:
	for direction in [-1,1]:
		var p := Duel.Fighter.new(280)
		var m := Motion.new()
		# Verify the original non-chain sprite sampler independently of ZJ's move set.
		p.moves = preload("res://scripts/characters/base_rules.gd").TABLE.duplicate(true)
		p.face = direction
		for move in range(1,7):
			var spec: Dictionary = p.moves[move]
			p.y = -80 if move==6 else 0
			p.grounded = move != 6
			p.energy = 100
			p.begin(move)
			check(spec.end==Motion._lookup(Motion.MOVES[move]).size(),"clip length")
			for age in range(1,spec.end+1):
				p.age=age
				m.advance(p)
				check(m.clip==Motion.MOVES[move] and m.time==age-1,"time code")
				check(m.frame==Motion._lookup(m.clip)[age-1],"cell")
	for x in [32,33,40,41,320,599,608]:
		var visual_x := Motion.display_x(x)
		check(visual_x-39-2>=0 and visual_x+39+2<=640,"stage bounds")

func _press(code: Key) -> void:
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.keycode=code
		e.pressed=pressed
		root.push_input(e,true)
		await process_frame

func _run() -> void:
	prefs=root.get_node("GameInput")
	prefs.solo=false
	prefs.roster=[0,1]
	prefs.xuanling=[false,false]
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var select_ui=current_scene
	check(root.gui_get_focus_owner()==select_ui.fight_button,"fight focus")
	var viewport := Rect2(0,0,640,360)
	for control in select_ui.find_children("*","Control",true,false):
		if control.is_visible_in_tree():
			check(viewport.encloses(control.get_global_rect()),"bounds "+String(control.name))
	check(not select_ui.cards[0].get_global_rect().intersects(select_ui.cards[1].get_global_rect()),"cards overlap")
	check(not select_ui.skins[0].get_global_rect().intersects(select_ui.cards[0].get_global_rect()),"skin overlaps")
	await _press(KEY_UP)
	check(root.gui_get_focus_owner()==select_ui.skins[1],"keyboard UP")
	await _press(KEY_ENTER)
	check(prefs.roster==[0,0] and prefs.xuanling==[false,true],"select opponent")
	check(select_ui.previews[1].animation==&"idle_left","opponent profile")
	await _press(KEY_LEFT)
	check(root.gui_get_focus_owner()==select_ui.skins[0],"keyboard LEFT")
	await _press(KEY_ENTER)
	check(prefs.xuanling==[true,true],"select both")
	select_ui.cycle(0)
	check(prefs.roster[0]==1 and not prefs.xuanling[0] and not select_ui.previews[0].visible,"cycle clears costume")
	select_ui.toggle_skin(0)
	select_ui.toggle_skin(0)
	check(prefs.roster[0]==0 and not prefs.xuanling[0],"original restores")
	select_ui.toggle_skin(0)
	select_ui.fight()
	await scene_changed
	arena=current_scene
	arena.set_physics_process(false)
	check(arena.hud.xuanling==[true,true],"HUD")
	_all_poses()
	_exercise_match()
	print("XUANLING_MATCH checks=",checks," paired_steps=",ticks_compared," failures=",failures)
	await Teardown.release(arena, arena)
	quit(1 if failures else 0)
