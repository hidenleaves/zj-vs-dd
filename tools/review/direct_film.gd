extends SceneTree
## Two real loopback ENet clients. Capture only the host. On both clients drive
## the menu and local input, never edit the fight or inject a network packet.
const PORT := 32621
const KEYS := ["left","right","jump","attack","guard","skill","ranged"]
var net
var lead := false
var book
var sync_path := ""


func _initialize():call_deferred("run")


func chapter(name:String):
	if lead:print("FILM_MARK ",Engine.get_frames_drawn()," ",name)


func wait_frames(n:int):
	for i in n:await process_frame


func mark(label:String):
	var file:=FileAccess.open(sync_path+label,FileAccess.WRITE)
	if file:file.close()


func until(ready:Callable,seconds:=55) -> bool:
	var limit:=Time.get_ticks_msec()+seconds*1000
	while Time.get_ticks_msec()<limit:
		if ready.call():return true
		await process_frame
	printerr("FILM_FAIL timed out ",net.phase," ",net.note)
	quit(1)
	return false


func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=3 or args[0] not in ["host","guest"] or not args[1].is_valid_hex_number(false) or args[2]!="--loopback-test":
		quit(2)
		return
	lead=args[0]=="host"
	sync_path="user://direct_take_"+args[1]+"/"
	DirAccess.make_dir_recursive_absolute(sync_path)
	net=root.get_node("NetDuel")
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	book=root.get_node("MatchLog")
	book.history_path=sync_path+args[0]+".jsonl"
	book.frame_directory=sync_path+args[0]+"_frames"
	book.recording_enabled=true
	book.reload()
	if not book.get_records().is_empty():quit(1);return
	var config=load("res://scripts/menu/preferences.gd").new()
	config.apply_audio()
	change_scene_to_file(net.LOBBY)
	await scene_changed
	var page=current_scene
	page.addresses=["127.0.0.1"]
	page.ip.text="127.0.0.1"
	page.port.text=str(PORT)
	page._set_tab("direct")
	chapter("本机直连 · 两个游戏进程")
	if lead:
		await wait_frames(74)
		page._enter(true)
		await wait_frames(55)
		mark("start")
	else:
		if not await until(func():return FileAccess.file_exists(sync_path+"start")):return
		page._enter(false)
	if not await until(func():return net.phase==net.ROOM):return
	await process_frame
	page._refresh()
	var ui=page.selector
	chapter("选角 · 砚秋 对 玄一")
	if lead:
		await wait_frames(29)
		ui.pick(0,4)
		await wait_frames(38)
		page._change_map(-1)
		if not await until(func():return net.votes[1]):return
		await wait_frames(59)
		ui.fight()
	else:
		if not await until(func():return net.choices[0]==4):return
		ui.pick(1,5)
		if not await until(func():return net.map_id==5):return
		ui.fight()
	for number in [1,2]:
		if not await until(func():return net.phase==net.PLAY):return
		if net.choices!=[4,5] or net.map_id!=5:
			printerr("FILM_FAIL wrong selection")
			quit(1)
			return
		chapter(("首战" if number==1 else "再战")+" · 天穹终端")
		if not await duel(number):return
		var data=book.get_records()
		if data.size()!=number or data[-1].frame_count!=current_scene.duel.tick:
			printerr("FILM_FAIL missing recording")
			quit(1)
			return
		if number==1:
			if lead:
				chapter("战果与再战邀请")
				await wait_frames(78)
				net.rematch()
				await wait_frames(66)
				mark("accept")
			else:
				if not await until(func():return net.votes[0] and FileAccess.file_exists(sync_path+"accept")):return
				net.rematch()
	if lead:
		await wait_frames(106)
		net.leave()
		if not await until(func():return current_scene!=null and current_scene.scene_file_path==net.LOBBY):return
		await wait_frames(20)
		change_scene_to_file("res://scenes/history.tscn")
		await scene_changed
		chapter("联网战绩 · 查看最后一次交手")
		await wait_frames(87)
		current_scene._focus_buttons[0].pressed.emit()
		var reader=current_scene._reader
		if not await until(func():return not reader.tape.stream):return
		if reader.tape.rows.size()!=int(book.get_records()[-1].frame_count) or reader.tape.hits.is_empty():
			printerr("FILM_FAIL incomplete tape")
			quit(1)
			return
		reader.action("next_hit")
		await wait_frames(50)
		reader._seek(reader.tape.hits[-1])
		await wait_frames(95)
	else:
		if not await until(func():return net.phase==net.OFF):return
	print("FILM_DONE direct frames=",Engine.get_frames_drawn()," errors=0 logged=",book.get_records().size())
	quit()


func key(action:String,down:bool):
	if down:Input.action_press("p1_"+action)
	else:Input.action_release("p1_"+action)


func duel(number:int) -> bool:
	var arena=current_scene
	var opening:int=arena.battle_intro.duration
	var swap:=false
	var previous:=-1
	var start_time:=Time.get_ticks_msec()
	while net.phase==net.PLAY and net.frame<opening+2050 and Time.get_ticks_msec()-start_time<110000:
		await physics_frame
		if net.phase!=net.PLAY:break
		var n:int=(net.frame+net.local_frames.size() if lead else net.sent)-opening
		if n<0 or n==previous:continue
		previous=n
		var me=arena.players[net.seat]
		var gap:int=arena.players[1-net.seat].x-me.x
		var distance:=absi(gap)
		if lead and not me.ink.is_empty() and me.ink.swapped:swap=true
		if number==1:
			key("jump",n==2)
			if lead:
				key("ranged",n==28 or n==51)
				key("right",gap>44)
				key("left",gap< -44)
				var launch:bool=swap and me.energy==100
				key("guard",launch)
				key("skill",launch and n%6==0)
				key("attack",not launch and n%6==0 and distance<=56)
			else:
				key("left",n<180)
				key("attack",n in [48,68,144,162])
		elif lead:
			key("right",gap>45)
			key("left",gap< -45)
			key("attack",distance<62 and n%21==2)
			key("guard",n%170 in range(114,142))
			key("ranged",n==69)
		else:
			var cast:bool=me.energy==100
			key("guard",cast)
			key("skill",(cast and n%6==0) or n%127==1)
			key("ranged",not cast and n%127==51)
			key("left",gap< -53)
			key("right",gap>53)
			key("attack",not cast and distance<81 and n%6==0)
	for action in KEYS:key(action,false)
	if net.phase!=net.OVER:
		printerr("FILM_FAIL round ",number," frame=",net.frame," ",net.note)
		quit(1)
		return false
	print("FILM_SYNC ",number," ",net.frame," ",net._digest(arena.duel)," ",arena.duel.result," tick=",arena.duel.tick," hp=",arena.players[0].health,"/",arena.players[1].health)
	return true
