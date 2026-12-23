extends SceneTree
const Layout=preload("res://scripts/mobile/pad_layout.gd")
const Pad=preload("res://scripts/mobile/touch_pad.gd")
var checks:=0
var failures:=0
var path:="user://layout_unit_%d.cfg"%OS.get_process_id()

func _initialize():
	run.call_deferred()

func check(test:bool,title:String):
	checks+=1
	if not test:
		failures+=1
		printerr("FAIL ",title)

func run():
	var draft:=Layout.new(path)
	var pad:=Pad.new()
	pad.settings_path=path+".prefs"
	pad.layout=draft
	root.add_child(pad)
	await process_frame
	for i in 3:
		draft.select_slot(i)
		for key:String in Pad.LABELS:
			var pos:=draft.center(key)
			check(pad._art[key].position==pos,key+" visual "+str(i))
			pad._press(0,pos,100)
			check(pad.read_intent()[key],key+" input "+str(i))
			pad._release(0,false)
		draft.move("attack",Vector2(310+i*20,180))
	draft.set_hidden("ranged",true)
	draft.set_scale_for("guard",1.4)
	draft.set_opacity("stick",.35)
	draft.set_scale_for("stick",1.4)
	draft.sensitivity=1.7
	draft.deadzone=.25
	draft.horizontal=.5
	draft.vertical=.35
	check(draft.save()==OK,"save")
	var saved:=Layout.new(path)
	check(saved.slot==2 and saved.hidden("ranged"),"active profile")
	check(saved.sensitivity==1.7 and saved.vertical==.35 and saved.horizontal==.5 and saved.deadzone==.25,"thresholds")
	pad.layout=saved
	check(not pad._art.ranged.visible,"hide visual")
	pad._press(1,saved.center("ranged"),100)
	check(not pad.read_intent().ranged,"hide input")
	pad._press(2,saved.center("guard")+Vector2(32,0),100)
	check(pad.read_intent().guard,"enlarged guard")
	check(is_equal_approx(pad._stick_art.self_modulate.a,.35),"opacity")
	saved.swap("attack","guard")
	check(not pad.read_intent().guard,"edits cancel contacts")
	check(pad.button_center("guard")==Vector2(350,180),"swap position")
	saved.swap("attack","guard")
	for i in 3:
		saved.select_slot(i)
		check(saved.center("attack")==Vector2(310+i*20,180),"independent draft "+str(i))
	saved.select_slot(0)
	saved.reset_slot()
	saved.mirror()
	check(pad.button_center("pause")==Vector2(598,101),"mirror pause")
	pad.set_mode(Pad.Mode.FLOATING,false)
	check(pad._press(0,Vector2(662,240),0),"right wing")
	pad._drag(0,Vector2(600,240),5)
	check(pad.read_intent().axis==-1,"right wing drag")
	pad._drag(0,Vector2(265,240),6)
	check(pad.read_intent().axis==0,"opposite exit")
	saved.move("attack",pad.button_center("pause"))
	check(pad.button_center("pause").distance_to(saved.center("attack"))>=50,"shortcut avoidance")
	saved.reset_slot()
	pad.set_mode(Pad.Mode.FIXED,false)
	var c:=saved.center("stick")
	pad._press(0,c+Vector2.RIGHT*10,10)
	check(pad.read_intent().axis==0,"physical deadzone")
	pad._drag(0,c+Vector2.RIGHT*12,11)
	check(pad.read_intent().axis==0,"horizontal threshold")
	pad._drag(0,c+Vector2.RIGHT*15,12)
	check(pad.read_intent().axis==1,"gain")
	pad._drag(0,c+Vector2.UP*14,13)
	check(pad.read_intent().jump,"vertical threshold")
	pad._drag(0,c+Vector2.UP*14,14)
	check(not pad.read_intent().jump,"no repeated jump")
	saved.set_hidden("stick",true)
	check(not pad._press(1,c,15) and not pad._stick_art.visible,"hidden stick")
	saved.set_scale_for("stick",9.)
	saved.move("stick",Vector2(-1,999))
	check(saved.center("stick")==Vector2(80,280),"clamped extents")
	saved.reset_slot()
	var feet:=[Vector2(483,280)]
	pad.set_fighters(feet,66.)
	check(pad._coverage.ranged<.25,"fighter detected")
	feet[0]=Vector2(300,280)
	pad.set_fighters(feet,66.)
	check(pad._coverage.ranged==1.,"in-place projection change")
	saved.move("ranged",Vector2(300,270))
	pad.set_fighters(feet,66.)
	check(pad._coverage.ranged<.25,"same feet new layout")
	feet[0]=c+Vector2(80,0)
	pad.set_fighters(feet,66.)
	var fixed_alpha:=pad._stick_art.self_modulate.a
	pad.set_mode(Pad.Mode.CROSS,false)
	pad.set_fighters(feet,66.)
	check(pad._stick_art.self_modulate.a<fixed_alpha,"mode invalidates coverage")
	pad.set_mode(Pad.Mode.FLOATING,false)
	pad._press(1,Vector2(155,263),900)
	pad.set_fighters(feet,66.)
	check(pad._stick_art.self_modulate.a<.4,"floating anchor invalidates coverage")
	pad.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PAD_LAYOUT checks=",checks," failures=",failures)
	quit(int(failures>0))
