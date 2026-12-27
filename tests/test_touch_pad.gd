extends SceneTree

const Pad = preload("res://scripts/mobile/touch_pad.gd")
const C = Pad.STICK_CENTER
var pad:Pad
var pauses := 0
var checks := 0
var failures := 0
var settings_path := "user://test_touch_pad_%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func attach() -> void:
	pad=Pad.new()
	pad.settings_path=settings_path
	root.add_child(pad)
	pad.pause_requested.connect(func():pauses+=1)

func touch(index:int,pos:Vector2,pressed:=true,canceled:=false) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=pos
	event.pressed=pressed
	event.canceled=canceled
	pad._input(event)

func drag(index:int,pos:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=index
	event.position=pos
	pad._input(event)

func tap(action:String,index:=5) -> void:
	var pos:Vector2=pad.button_center(action)
	touch(index,pos)
	touch(index,pos,false)

func check_opening(mode:int) -> void:
	pad.set_mode(mode,false)
	pad.clear_input()
	touch(0,C)
	drag(0,C+Vector2.UP*40.)
	check(pad.read_intent(true).jump and not pad.read_intent().jump,"up held into FIGHT jumps once mode=%d"%mode)
	touch(0,C,false)
	touch(0,C)
	drag(0,C+Vector2.UP*40.)
	touch(0,C,false)
	check(not pad.read_intent(true).jump,"released up before FIGHT stays grounded mode=%d"%mode)
	for dir in [Vector2.RIGHT,Vector2.DOWN]:
		pad.clear_input()
		for step in 3:
			var now:=1000+step*65
			pad._press(0,C,now)
			pad._drag(0,C+dir*40.,now)
			pad._release(0,false)
			var out:=pad.read_intent(step==0)
			check(out.burst==(dir==Vector2.RIGHT and step==2) and out.drop==(dir==Vector2.DOWN and step==2),"double tap stays on one side of FIGHT mode=%d step=%d"%[mode,step])
	pad.clear_input()

func run() -> void:
	attach()
	var neutral:=pad.read_intent()
	check(neutral=={axis=0,jump=false,burst=false,attack=false,guard=false,skill=false,ranged=false,ultimate=false,drop=false},"idle")
	check(pad.mode==Pad.Mode.FLOATING and not pad.vibration and not pad.double_tap_dash,"defaults")
	for mode in [Pad.Mode.FIXED,Pad.Mode.CROSS,Pad.Mode.FLOATING]:
		pad.set_mode(mode,false)
		var start:=Vector2(240,166) if mode==Pad.Mode.FLOATING else Vector2(1,285)
		touch(0,start)
		drag(0,Vector2(-85,start.y))
		check(pad.read_intent().axis==-1,"hold across black bar")
		drag(0,Vector2(290,start.y))
		check(pad.read_intent().axis==1,"reverse after crossing bar")
		touch(0,Vector2(-85,start.y),false)
		check(pad.read_intent()==neutral,"release in bar")
	for action:String in Pad.LABELS:
		tap(action)
		var out:=pad.read_intent()
		check(out[action],action+" tap between ticks")
		check(not out.ultimate or (out.skill and not out.guard),"valid ultimate")
		check(pad.read_intent()==neutral,action+" consumed once")
	touch(0,C)
	drag(0,C+Vector2(35,-35))
	touch(1,Pad.BUTTONS.guard)
	touch(2,Pad.BUTTONS.ranged)
	var first:=pad.read_intent()
	check(first.axis==1 and first.jump and first.ranged and first.guard,"three fingers")
	check(pad.read_intent().guard and not pad.read_intent().jump,"held guard and single jump")
	touch(2,Pad.BUTTONS.ranged,false)
	tap("skill")
	var ult:=pad.read_intent()
	check(ult.ultimate and ult.skill and not ult.guard,"guard + skill")
	drag(1,Pad.BUTTONS.attack)
	check(not pad.read_intent().guard and pad.read_intent().axis==1,"drag out guard only")
	drag(0,Vector2(380,150))
	check(pad.read_intent()==neutral,"outside stick")
	for action:String in Pad.LABELS:
		touch(1,Pad.BUTTONS[action])
		touch(1,Pad.BUTTONS[action],false,true)
		check(pad.read_intent()==neutral,"cancel "+action)
	tap("mode")
	check(pad.mode==Pad.Mode.FIXED,"fixed switch")
	touch(0,C+Vector2(0,-40))
	check(pad.read_intent().jump,"push up")
	drag(0,C+Vector2(0,-20))
	drag(0,C+Vector2(0,-41))
	check(not pad.read_intent().jump,"held above rearm")
	drag(0,C+Vector2(0,-15))
	drag(0,C+Vector2(0,-41))
	check(pad.read_intent().jump,"rearm")
	touch(0,C,false)
	tap("mode")
	touch(0,C+Vector2.LEFT*36.)
	touch(1,C+Vector2.UP*36.)
	var cross:=pad.read_intent()
	check(cross.axis==-1 and cross.jump,"cross independent diagonal")
	touch(1,C,false)
	check(pad.read_intent().axis==-1,"release cross up")
	pad.clear_input()
	for gap in [299,300,301]:
		pad.clear_input()
		pad._press(0,C+Vector2.DOWN*36.,1000)
		check(not pad.read_intent().drop,"single down")
		pad._drag(0,C+Vector2.DOWN*38.,1050)
		check(not pad.read_intent().drop,"held down")
		pad._release(0,false)
		pad._press(0,C+Vector2.DOWN*36.,1000+gap)
		check(pad.read_intent().drop==(gap<=300),"down interval "+str(gap))
		check(not pad.read_intent().drop,"drop once")
	pad.clear_input()
	tap("dash_toggle")
	for mode in [Pad.Mode.FLOATING,Pad.Mode.FIXED,Pad.Mode.CROSS]:
		check_opening(mode)
	tap("vibration")
	for theme_id in 4:
		pad.set_skin(theme_id,false)
		check(pad.skin==theme_id, "skin "+str(theme_id))
	pad.set_skin(1)
	pad.set_skin(9,false)
	check(pad.skin==1,"invalid skin ignored")
	pad.set_fighters([Vector2(483,280),Vector2(160,280)],66.)
	check(pad._coverage.get("ranged",1.)<.25,"fighter remains visible")
	tap("ranged")
	check(pad.read_intent().ranged,"occlusion keeps exact touch region")
	pad.set_fighters([Vector2(300,280),Vector2(380,280)],66.)
	check(pad._coverage.get("ranged",1.)>=.99,"button restores opacity")
	for gap in [249,250,251]:
		pad.clear_input()
		pad._press(0,C+Vector2.RIGHT*36.,2000)
		check(not pad.read_intent().burst,"first direction")
		pad._release(0,false)
		pad._press(0,C+Vector2.RIGHT*36.,2000+gap)
		check(pad.read_intent().burst==(gap<=250),"dash interval "+str(gap))
	pad.queue_free()
	await process_frame
	attach()
	check(pad.vibration and pad.double_tap_dash and pad.mode==Pad.Mode.CROSS and pad.skin==1,"saved preferences")
	touch(1,Pad.BUTTONS.guard)
	pad.hide()
	tap("attack")
	pad.show()
	check(pad.read_intent()==neutral,"hidden overlay releases and ignores")
	touch(0,C+Vector2.RIGHT*36.)
	touch(1,Pad.BUTTONS.guard)
	pad._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(pad.read_intent()==neutral,"focus loss")
	touch(1,Pad.BUTTONS.guard)
	tap("pause")
	check(pauses==1 and pad.read_intent()==neutral,"pause")
	pad.set_availability(false,false,false)
	tap("ranged")
	check(pad.read_intent().ranged,"availability does not alter simulation")
	if DisplayServer.get_name()!="headless":
		pad.set_mode(Pad.Mode.FLOATING,false)
		pad.set_availability(true,true,true)
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.pressed=true
		mouse.position=Pad.BUTTONS.attack
		pad._input(mouse)
		check(pad.read_intent().attack==("--mobile-preview" in OS.get_cmdline_user_args()),"preview mouse only")
		pad.clear_input()
		await RenderingServer.frame_post_draw
		var path:=ProjectSettings.globalize_path("res://artifacts/test-touch-pad.png")
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		root.get_texture().get_image().save_png(path)
	pad.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	print("TOUCH_PAD checks=",checks," failures=",failures)
	quit(int(failures>0))
