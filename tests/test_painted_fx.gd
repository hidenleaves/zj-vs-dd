extends SceneTree

const Paint := preload("res://scripts/presentation/fx/painted.gd")
const Ink := preload("res://scripts/presentation/fx/yanqiu_seal.gd")
const Start := preload("res://scripts/presentation/battle_intro.gd")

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
	var prefs = root.get_node("GameInput")
	var before:int = prefs.map_id
	var intro := Start.new()
	root.add_child(intro)
	for stage in prefs.MAP_NAMES.size():
		prefs.map_id = stage
		intro.start()
		check(intro.stage==stage,"stage "+str(stage))
		intro.tick(205)
		check(intro.visible and intro.active,"last strike")
		intro.tick(40)
		check(not intro.visible and not intro.active,"handover")
	prefs.map_id = before
	intro.free()
	Ink.warm()
	for tex in [Ink.koi, Ink.river, Ink.tide, Ink.autumn]:
		check(tex!=null,"ink atlas")
	check(Ink.ink_frame(-3)==0 and Ink.ink_frame(0)==2 and Ink.ink_frame(6)==4,"ink timing")
	print("PAINTED_FX tiles=",count," errors=",failures)
	quit(int(failures>0))
