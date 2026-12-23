extends SceneTree
## Renderer optional. Pass -- --mobile-preview --layout-dir=... for screenshots.
var editor
var errors:=0
var count:=0
var path:=OS.get_cache_dir().path_join("layout-test-%s.cfg"%Time.get_ticks_usec())
var output:=""
var exits:=0

func _initialize():
	run.call_deferred()

func check(ok:bool,why:String):
	count+=1
	if not ok:
		errors+=1
		printerr("FAIL ",why)

func contact(point:Vector2,down:bool,cancel:=false):
	var event:=InputEventScreenTouch.new()
	event.position=editor.get_global_transform_with_canvas()*point
	event.pressed=down
	event.canceled=cancel
	event.index=7
	root.push_input(event,true)

func tap(point:Vector2):
	contact(point,true)
	contact(point,false)

func command(key:String):
	tap(editor.action_rect(key).get_center())

func move(key:String,destination:Vector2,cancel:=false):
	contact(editor.layout.center(key),true)
	var event:=InputEventScreenDrag.new()
	event.index=7
	event.position=editor.get_global_transform_with_canvas()*destination
	root.push_input(event,true)
	contact(destination,false,cancel)

func capture(id:String):
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join("layout-"+id+".png"))==OK,"capture "+id)

func start():
	editor=load("res://scripts/mobile/layout_editor.gd").new()
	editor.layout=load("res://scripts/mobile/pad_layout.gd").new(path)
	editor.closed.connect(func():exits+=1)
	root.add_child(editor)

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--layout-dir="):output=arg.trim_prefix("--layout-dir=")
	if not output.is_empty():
		var bg:=TextureRect.new()
		bg.texture=load("res://assets/ui/main_menu_landscape.png")
		bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		bg.size=Vector2(640,360)
		root.add_child(bg)
	start()
	await process_frame
	var model=editor.layout
	await capture("base")
	for i in 3:
		command("slot"+str(i))
		check(model.slot==i,"slot %d"%i)
		for key in editor.KEYS:
			var start_pos:Vector2=model.center(key)
			move(key,start_pos+Vector2(0,-9))
			check(model.center(key).is_equal_approx(start_pos-Vector2(0,9)),key+" drag")
	command("slot0")
	move("attack",Vector2(390,186),true)
	check(model.center("attack").is_equal_approx(Vector2(570,293)),"canceled drag")
	move("attack",Vector2(390,186))
	command("swap")
	tap(model.center("guard"))
	check(model.center("guard").is_equal_approx(Vector2(390,186)),"swap")
	command("mirror")
	check(model.center("guard").is_equal_approx(Vector2(250,186)),"mirror")
	tap(model.center("guard"))
	command("hidden")
	check(model.hidden("guard"),"hidden")
	command("hidden")
	command("opacity")
	command("scale")
	check(is_equal_approx(model.opacity("guard"),.6),"opacity")
	check(is_equal_approx(model.scale_for("guard"),1.08),"scale")
	move("guard",Vector2(302,58))
	check(editor.action_rect("save").position.y>270,"toolbar dock")
	await capture("move")
	command("dock")
	command("slot2")
	command("reset")
	check(model.opacity("guard")==1.,"reset")
	command("slot0")
	command("save")
	await process_frame
	check(exits==1,"closed on save")
	start()
	await process_frame
	check(editor.layout.center("guard").is_equal_approx(Vector2(302,58)),"persist")
	command("reset")
	editor.cancel_edit()
	await process_frame
	start()
	check(editor.layout.center("guard").is_equal_approx(Vector2(302,58)),"cancel")
	command("cancel")
	await process_frame
	check(exits==3,"closed on both cancel paths")
	if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	print("LAYOUT_EDITOR checks=",count," failures=",errors)
	quit(int(errors>0))
