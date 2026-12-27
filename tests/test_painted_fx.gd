extends SceneTree

const Paint := preload("res://scripts/presentation/fx/painted.gd")
const Ink := preload("res://scripts/presentation/fx/yanqiu_seal.gd")
const Start := preload("res://scripts/presentation/battle_intro.gd")
const Duel := preload("res://scripts/combat/duel.gd")
const Clock := Duel.BoutClock
const Stages := preload("res://scripts/combat/stage_platforms.gd")

var failures := 0

func check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/painted_fx_manifest.json"))
	var count := 0
	for meta in data.assets:
		var tex:Texture2D = load("res://"+meta.path)
		check(tex!=null,meta.path)
		if not tex:
			continue
		var grid := Vector2i(meta.grid[0], meta.grid[1])
		var tile := Vector2(meta.frame_size[0],meta.frame_size[1])
		var full := Rect2(Vector2.ZERO,tex.get_size())
		for i in grid.x*grid.y:
			var cell := Paint.cell(tex,grid,i)
			check(cell.size==tile and full.encloses(cell),meta.path+" "+str(i))
			count+=1
	check(count==86,"all painted sprites")
	var intro := Start.new()
	root.add_child(intro)
	# A scene without a versus HUD still waits for a playable tick.
	intro.start()
	intro.tick(intro.duration-1)
	check(intro.visible and intro.active and not intro.armed,"last locked tick")
	intro.tick()
	check(not intro.visible and not intro.active and intro.armed,"waiting at the input barrier")
	intro.playable()
	check(intro.visible and intro.fight_age==0,"FIGHT on first playable tick")
	for k in Start.SIGNAL_TICKS:intro.playable()
	check(not intro.visible and not intro.armed,"FIGHT clears")
	# The seal follows the arena's map, independent of any menu selection.
	var hud=load("res://scripts/presentation/duel_hud.gd").new()
	hud.duel=Duel.new()
	intro.roster(hud)
	for stage in Stages.MAP_NAMES.size():
		hud.duel.map_id=stage
		intro.start()
		check(intro.stage==stage and intro.duration==Clock.ENTRANCE,"stage "+str(stage))
		var seal:=Paint.cell(Start.STAGE_ART,Vector2i(2,3),intro.stage)
		check(Rect2(Vector2.ZERO,Start.STAGE_ART.get_size()).encloses(seal),"stage tile "+str(stage))
		intro.tick(Clock.SOLO_ENTRANCE)
		check(intro.active and not intro.armed and hud.intro_shutters and is_zero_approx(hud.modulate.a),"do not reveal the HUD between the two gestures")
		intro.tick(Clock.ENTRANCE-Clock.SOLO_ENTRANCE)
		check(intro.armed and not intro.visible and not hud.intro_shutters,"handover")
	for mask in [1,2,3]:
		intro.start(mask,true)
		var duration:int=Clock.entrance_for(mask)
		check(intro.duration==duration,"relay clock "+str(mask))
		intro.tick(duration-1)
		check(intro.active and not intro.armed and is_equal_approx(hud.modulate.a,1.),"HUD restored before the lock lifts")
		intro.tick()
		check(intro.armed and not intro.visible and not hud.intro_shutters,"relay handover")
		intro.playable()
		check(intro.visible and intro.fight_age==0,"relay FIGHT on first playable tick")
	intro.free()
	hud.free()
	Ink.warm()
	for tex in [Ink.koi, Ink.river, Ink.tide, Ink.autumn]:
		check(tex!=null,"ink atlas")
	check(Ink.ink_frame(-3)==0 and Ink.ink_frame(0)==2 and Ink.ink_frame(6)==4,"ink timing")
	print("PAINTED_FX tiles=",count," errors=",failures)
	quit(int(failures>0))
