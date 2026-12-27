extends SceneTree
## No physical controller or user preferences required. Dedicated temporary
## files are used even when the test is run from the regular project.
const Controls=preload("res://scripts/combat/controls.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")
var failures:=0
var checks:=0
var g
var scratch:=""

func _initialize():call_deferred("run")

func expect(ok:bool,message:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func key(code:Key,physical:=false):
	var k:=InputEventKey.new()
	k.pressed=true
	if physical:k.physical_keycode=code
	else:k.keycode=code
	return k

func pad(i:int,b:JoyButton):
	var k:=InputEventJoypadButton.new()
	k.device=i
	k.button_index=b
	k.pressed=true
	return k

func stick(i:int,dir:float):
	var k:=InputEventJoypadMotion.new()
	k.device=i
	k.axis=JOY_AXIS_LEFT_X
	k.axis_value=dir
	return k

func mouse_button():
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=true
	return e

func run():
	var Prefs=load("res://scripts/menu/preferences.gd")
	var Pane=load("res://scripts/menu/settings_panel.gd")
	create_timer(15).timeout.connect(func():printerr("FAIL test timeout");quit(1))
	g=root.get_node("GameInput")
	root.get_node("VersionClient").checked=true
	root.get_node("NetRoom").block_auto=true
	scratch="user://test_input_%d_"%OS.get_process_id()
	g.bindings_path=scratch+"bindings.cfg"
	g.reset_defaults()
	for action in g.REBINDABLE_ACTIONS:
		expect(g.device_text(action,0)!="" and g.device_text(action,1)!="","key and pad "+str(action))
	for physical in [false,true]:
		for code in [KEY_ESCAPE,KEY_R,KEY_TAB,KEY_F1,KEY_F2,KEY_NONE]:
			expect(not g.rebind(&"p1_jump",key(code,physical)).ok,"reserved key %s"%code)
	var repeat=key(KEY_G)
	repeat.echo=true
	expect(not g.rebind(&"p1_jump",repeat).ok,"echo ignored")
	expect(not g.rebind(&"ui_cancel",key(KEY_I)).ok,"non-combat action")
	for b in [JOY_BUTTON_BACK,JOY_BUTTON_START]:
		expect(not g.rebind(&"p2_skill",pad(1,b)).ok,"reserved pad")
	expect(not g.rebind(&"p1_guard",stick(0,.35)).ok,"ignore analogue noise")
	expect(g.rebind(&"p2_guard",key(KEY_O)).ok,"logical-key capture")
	expect(g.device_text(&"p2_guard",0)=="O","stored physical key")
	expect(g.rebind(&"p1_attack",key(KEY_O,true)).get("conflict")==&"p2_guard","keyboard shared across seats")
	expect(g.rebind(&"p1_attack",mouse_button()).ok,"mouse retained as third input")
	expect(g.rebind(&"p2_guard",mouse_button()).get("conflict")==&"p1_attack","mouse shared across seats")
	for i in 2:
		var lead:="p%d_"%(i+1)
		expect(g.rebind(lead+"attack",pad(i,JOY_BUTTON_X)).ok,"identical buttons on independent controllers")
		expect(g.rebind(lead+"skill",pad(i,JOY_BUTTON_X)).get("conflict")==lead+"attack","conflict only on the same controller")
		expect(g.rebind(lead+"left",stick(i,-.85)).ok,"opposite analogue directions independent")
		expect(g.rebind(lead+"jump",stick(i,.81)).get("conflict")==lead+"right","same controller axis protected")
		expect(g.rebind(lead+"left",pad(i,JOY_BUTTON_DPAD_LEFT)).ok,"replace stick with d-pad")
		expect(not InputMap.event_is_action(stick(i,-.99),lead+"left",true),"obsolete stick removed")
		expect(g.rebind(lead+"left",stick(i,-1.)).ok,"rebind horizontal axis")
		expect(not InputMap.event_is_action(pad(i,JOY_BUTTON_DPAD_LEFT),lead+"left",true),"obsolete pad button removed")
	expect(InputMap.action_get_events("p1_attack").size()==3,"three independent families")
	expect(g.rebind(&"p2_dash",pad(1,JOY_BUTTON_DPAD_UP)).ok,"P2 independent pad change")
	expect(not InputMap.event_is_action(pad(0,JOY_BUTTON_DPAD_UP),"p2_dash",true),"other controller cannot trigger P2")
	g._input(pad(1,JOY_BUTTON_DPAD_UP))
	expect(g.prompt_devices==[0,1] and g.prompt_text("p2_dash")=="↑","isolated controller prompt")
	g._input(mouse_button())
	expect(g.prompt_devices==[2,1] and g.prompt_text("p1_attack")=="鼠右","mixed mouse and pad")
	g._input(key(KEY_J))
	expect(g.prompt_devices==[0,1] and g.prompt_text("p1_attack")=="J","key-only prompt fallback")
	g._pad_changed(1,false)
	expect(g.prompt_devices==[0,0] and g.prompt_text("p2_dash")=="/","disconnected pad returns to keys")
	var before:={}
	for action in g.REBINDABLE_ACTIONS:
		before[action]=g.binding_summary(action)
		InputMap.action_erase_events(action)
	g._install_default_bindings()
	g._load_bindings()
	for action in g.REBINDABLE_ACTIONS:
		expect(before[action]==g.binding_summary(action),"round trip "+str(action))
	var pressed=pad(1,JOY_BUTTON_DPAD_UP)
	Input.parse_input_event(pressed)
	Input.flush_buffered_events()
	expect(Input.is_action_pressed("p2_dash") and not Input.is_action_pressed("p1_dash"),"parsed pad press for P2 only")
	await physics_frame
	expect(Controls.read(1).burst and not Controls.read(0).burst,"live P2 dash decoded")
	pressed=pressed.duplicate()
	pressed.pressed=false
	Input.parse_input_event(pressed)
	Input.flush_buffered_events()
	expect(not Input.is_action_pressed("p2_dash"),"release after changing button")
	var pref=Prefs.new()
	pref.settings_path=scratch+"prefs.cfg"
	pref.initialize()
	var overlay=Pane.new()
	overlay.preferences=pref
	root.add_child(overlay)
	overlay.open("controls")
	await process_frame
	var btn:Button=overlay._binding_buttons[&"p1_skill"]
	for cancel in [key(KEY_ESCAPE),pad(0,JOY_BUTTON_BACK)]:
		btn.pressed.emit()
		overlay._input(key(KEY_O))
		expect(overlay._waiting_action==&"p1_skill" and "P2" in overlay._settings_notice.text,"maintain capture on conflict")
		overlay._input(cancel)
		expect(overlay._waiting_action==&"" and btn.text==before[&"p1_skill"],"cancel retains current input")
	btn.pressed.emit()
	overlay._input(key(KEY_F3))
	expect(g.binding_text(&"p1_skill")=="F3","F3 remains bindable")
	overlay.open("audio")
	await process_frame
	var music:HSlider=overlay.find_child("music_volume",true,false)
	var sfx:HSlider=overlay.find_child("sfx_volume",true,false)
	var master:HSlider=overlay.find_child("master_volume",true,false)
	expect(music!=null and sfx!=null and master!=null,"audio inputs present")
	music.value=0
	var m:=AudioServer.get_bus_index("Music")
	var s:=AudioServer.get_bus_index("SFX")
	expect(AudioServer.is_bus_mute(m) and not AudioServer.is_bus_mute(s),"music can mute independently")
	music.value=29
	sfx.value=0
	master.value=55
	expect(not AudioServer.is_bus_mute(m) and AudioServer.is_bus_mute(s),"effects can mute independently")
	expect(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(m)),.29),"music scalar")
	overlay.open("video")
	await process_frame
	for name_key in ["shake_enabled","flash_enabled"]:
		var toggle=overlay.find_child(name_key,true,false)
		toggle.button_pressed=false
	expect(not g.shake and not g.flash,"live comfort preferences")
	overlay.open("ai")
	overlay._on_ai_level_changed(4)
	pref.values.fullscreen=true
	expect(pref.save()==OK,"settings file written")
	var replay=Prefs.new()
	replay.settings_path=pref.settings_path
	replay.initialize()
	expect(replay.values==pref.values and g.ai_level==4,"save and restore all options")
	expect(replay.can_restore([],"Windows",false),"desktop startup")
	for arg in ["-w","--windowed","--resolution","--script","--fullscreen","--write-movie"]:
		expect(not replay.can_restore([arg],"Windows",false),"explicit flags override preference "+arg)
	expect(not replay.can_restore([],"headless",false) and not replay.can_restore([],"Web",true),"headless or Web never force display")
	var invalid:=ConfigFile.new()
	invalid.set_value("menu","master_volume",2.)
	invalid.set_value("menu","music_volume",-4.)
	invalid.set_value("menu","ai_level",100)
	invalid.set_value("menu","flash_enabled","false")
	invalid.save(pref.settings_path)
	var fixed=Prefs.new()
	fixed.settings_path=pref.settings_path
	fixed.initialize()
	expect(fixed.values.master_volume==1. and fixed.values.music_volume==0. and fixed.values.ai_level==5 and fixed.values.flash_enabled,"invalid settings bounded")
	overlay.close()
	overlay.queue_free()
	await process_frame
	g.training=true
	g.solo=true
	g.map_id=0
	g.roster=[4,5]
	var arena=load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	if arena.intro_active:arena.battle_intro.tick(arena.battle_intro.duration)
	expect(not arena.hud.drill_key_available,"F3 training key disabled if assigned")
	arena._input(key(KEY_F3))
	expect(arena.drill==0,"no accidental drill reset")
	arena._input(pad(0,JOY_BUTTON_START))
	expect(arena.paused and arena.menu.drill_button.visible,"training drill via pause")
	arena.menu.drill_button.pressed.emit()
	expect(arena.paused and arena.drill==1,"pad-accessible drill action")
	arena._input(pad(0,JOY_BUTTON_B))
	expect(not arena.paused,"back resumes")
	g.reset_defaults()
	expect(arena.hud.drill_key_available and not FileAccess.file_exists(g.bindings_path),"defaults restore training shortcut")
	arena._input(key(KEY_F3))
	expect(arena.drill==2,"training shortcut active after reset")
	await Teardown.release(arena,arena)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pref.settings_path))
	print("DEVICES checks=",checks," failures=",failures)
	quit(int(failures>0))
