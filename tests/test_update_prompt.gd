extends SceneTree
class Sim extends RefCounted:
	signal status_changed
	var checked:=false
	var busy:=false
	var required:=false
	var update_available:=false
	var ready_to_apply:=false
	var status_text:="正在检查客户端版本"
	var platform:="windows"
	var status_level:="muted"
	var announcement:="客户端更新与资源包\n安装前请先结束当前对局。"
	var progress:=-1
	var calls:=[]
	var kind:="pack"
	func updates_enabled():return true
	func update_kind():return kind
	func menu_ready():calls.append("ready")
	func can_connect():return checked and not busy and not required
	func check_latest(_force:=false):
		if checked and not _force:return
		calls.append("check")
		busy=true
		status_changed.emit()
	func download_update():
		calls.append("download")
		busy=true
		progress=48
		status_text="正在下载客户端资源包"
		status_changed.emit()
	func apply_update():calls.append("apply")
	func finish(mandatory:bool,optional:=false):
		required=mandatory
		checked=true
		busy=false
		update_available=optional or mandatory
		status_text="客户端版本过低，更新后可以继续联网。" if mandatory else "发现可用更新。" if optional else "当前版本已是最新版本。"
		status_changed.emit()
var sim:=Sim.new()
var checks:=0
var failures:=0
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		printerr("FAIL ",msg)
		failures+=1
func _initialize():run.call_deferred()
func shot(id:String):
	await process_frame
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/prompt-"+id+".png")
func run():
	var room=root.get_node("NetRoom")
	room.block_auto=true
	var direct=root.get_node("NetDuel")
	var main=load("res://scenes/main_menu.tscn").instantiate()
	main.version=sim
	root.add_child(main)
	await shot("main")
	check(sim.calls==["ready"],"loaded")
	var box=main._update_prompt
	sim.platform="android"
	sim.busy=true
	sim.update_available=true
	sim.progress=12
	sim.status_changed.emit()
	check(not box.opened() and "更新素材" in box.badge.text,"background media update")
	sim.status_level="ok"
	sim.busy=false
	sim.finish(false)
	check(not box.opened() and "素材已更新"==box.badge.text and "安装" not in box.primary.text,"auto-applied Android overlay")
	sim.platform="windows"
	sim.status_level="muted"
	sim.finish(false,true)
	check(box.opened(),"optional")
	await shot("optional")
	box.later.pressed.emit()
	check(not box.opened(),"dismiss")
	sim.status_changed.emit()
	check(not box.opened(),"stays dismissed")
	sim.finish(true)
	check(box.opened(),"required")
	await shot("required")
	box.dismiss()
	var online_slot:int=main._available.find_custom(func(mode):return mode.id=="online")
	check(online_slot>=0,"online entry available")
	main._on_mode_activated(online_slot)
	check(box.opened(),"main online blocked")
	box.primary.pressed.emit()
	check(sim.busy and box.primary.disabled and box.bar.value==48,"downloading")
	await shot("progress")
	sim.ready_to_apply=true
	sim.finish(true)
	await shot("ready")
	check("重新启动" in box.details.text,"restart instructions")
	box.primary.pressed.emit()
	check(sim.calls.has("apply"),"apply")
	sim.kind="reload"
	sim.status_changed.emit()
	check(box.primary.text=="刷新游戏","web reload")
	sim.kind="apk"
	sim.status_changed.emit()
	check(box.primary.text=="安装更新","android installation")
	sim.busy=true
	sim.progress=-1
	sim.status_changed.emit()
	check(not box.bar.visible and box.primary.disabled and box.title.text=="正在准备安装包","APK worker blocks duplicate installation")
	sim.busy=false
	box.dismiss()
	main._on_mode_activated(0)
	await scene_changed
	check(current_scene.scene_file_path=="res://scenes/select.tscn","offline access despite mandatory update")
	unload_current_scene()
	main.queue_free()
	await process_frame
	sim=Sim.new()
	var lobby=load("res://scenes/online.tscn").instantiate()
	lobby.version=sim
	root.add_child(lobby)
	check(sim.busy and lobby._pending.is_valid(),"auto held")
	lobby._connect_server()
	check(lobby._pending.is_valid() and room.phase==room.OFF,"manual held")
	lobby._set_tab("direct")
	check(not lobby._pending.is_valid(),"tab cancels")
	lobby._enter(true)
	check(lobby._pending.is_valid() and direct.phase==direct.OFF,"direct held")
	sim.finish(true)
	await process_frame
	await process_frame
	check(direct.phase==direct.OFF and room.phase==room.OFF and not lobby._pending.is_valid(),"blocked")
	check(lobby.home.disabled and lobby.join.disabled and lobby.connect_btn.disabled,"blocked controls")
	await shot("gate")
	lobby._update_prompt.dismiss()
	lobby._connect_server()
	check(room.phase==room.OFF and lobby._update_prompt.opened(),"blocked manual")
	lobby._update_prompt.dismiss()
	sim.finish(false)
	await process_frame
	await process_frame
	check(not lobby.home.disabled and not lobby.join.disabled,"unlocked")
	await shot("direct")
	sim.check_latest(true)
	lobby._request_connection(func():sim.calls.append("resume"))
	sim.finish(false)
	sim.status_changed.emit()
	await process_frame
	await process_frame
	check(sim.calls.count("resume")==1,"resume once")
	sim.check_latest(true)
	lobby._request_connection(func():sim.calls.append("optional"))
	sim.finish(false,true)
	await process_frame
	await process_frame
	check(sim.calls.count("optional")==0 and lobby._update_prompt.opened(),"optional choice")
	lobby._update_prompt.dismiss()
	await process_frame
	await process_frame
	check(sim.calls.count("optional")==1,"ignore optional resumes")
	sim.check_latest(true)
	lobby._request_connection(func():sim.calls.append("invalid"))
	lobby.sip.text_changed.emit("different")
	sim.finish(false)
	await process_frame
	check(not sim.calls.has("invalid"),"changed address cancels queue")
	lobby.queue_free()
	await process_frame
	sim=null
	await create_timer(0.5).timeout
	print("MOCK_UPDATE_UI checks=",checks," failures=",failures)
	quit(int(failures>0))
