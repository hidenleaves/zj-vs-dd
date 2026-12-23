extends "res://tests/preview_mobile_stages.gd"
## GPU training regression. Use --resolution 1230x540 -- --mobile-preview
## Optional --matrix-dir=... stores one actual arena frame per pairing.
const Layout=preload("res://scripts/mobile/pad_layout.gd")

func run() -> void:
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	root.get_node("MatchLog").recording_enabled=false
	if DisplayServer.get_name()=="headless" or not root.get_node("MobileDisplay").preview:
		printerr("Requires a rendered window and -- --mobile-preview")
		quit(1)
		return
	var folder:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--matrix-dir="):folder=arg.trim_prefix("--matrix-dir=")
	var game=root.get_node("GameInput")
	game.solo=true
	game.training=true
	for i in 8:await process_frame
	var began:=Time.get_ticks_msec()
	# Hold each map's textures only until its final pairing. Assets are loaded
	# via the same match configuration and resource paths as the game.
	for id in Stages.MAP_NAMES.size():
		var cache:={}
		for slot in Roster.COUNT:
			label="%s / %s"%[Roster.IDS[slot],Stages.MAP_NAMES[id]]
			var prior:=failures
			var config:=Match.create(1,[[slot],[(slot+1)%Roster.COUNT]],id,1+id*Roster.COUNT+slot)
			var assets:={}
			for path in Loader.paths(config,false):
				if not cache.has(path):cache[path]=load(path)
				assets[path]=cache[path]
				check(assets[path]!=null,"missing "+path)
			if not game.submit_match(config,assets,false):
				check(false,"ticket")
				continue
			arena=load("res://scenes/arena.tscn").instantiate()
			root.add_child(arena)
			for i in 6:await physics_frame
			pad=arena.touch_pad
			check(arena.training and arena.duel.map_id==id,"stage")
			check(arena.duel.platforms==Stages.for_map(id),"geometry")
			var p=arena.players[0]
			check(Roster.slot_for(p.kind,p.spirit)==slot,"fighter")
			if is_instance_valid(pad) and pad.is_visible_in_tree():
				pad.layout=Layout.new(OS.get_cache_dir().path_join("matrix-%d.cfg"%Time.get_ticks_usec()))
				pad.set_mode(1,false)
				pad.set_skin((slot+id)%4,false)
				if not folder.is_empty():
					output=folder.path_join(str(slot))
					check(DirAccess.make_dir_recursive_absolute(output)==OK,"output")
					await capture(id)
				await probe()
				completed+=1
			else:check(false,"touch pad hidden")
			print("MATRIX_CASE ",label," failures=",failures-prior)
			await Teardown.release(arena,arena)
	check(completed==Roster.COUNT*Stages.MAP_NAMES.size(),"all pairings")
	print("MOBILE_MATRIX cases=",completed," checks=",checks," failures=",failures," elapsed_ms=",Time.get_ticks_msec()-began)
	quit(int(failures!=0))

func probe() -> void:
	var p=arena.players[0]
	var dummy=arena.players[1]
	var old_x:int=p.x
	var right:Vector2=pad.button_center("stick")+Vector2(38,0)
	physical(0,right,true)
	for i in 4:await physics_frame
	check(p.x>old_x,"move")
	physical(0,right,false)
	var stop_x:int=p.x
	for i in 2:await physics_frame
	check(p.x==stop_x,"release")
	var guard:Vector2=pad.button_center("guard")
	physical(1,guard,true)
	for i in 3:await physics_frame
	check(p.state==p.State.GUARD,"guard")
	physical(1,guard,false)
	for i in 2:await physics_frame
	check(p.state==p.State.FREE,"release guard")
	var hp:int=dummy.health
	var hit:Vector2=pad.button_center("attack")
	physical(2,hit,true)
	physical(2,hit,false)
	for i in 2:await physics_frame
	expect_attack(1,"tap")
	for i in 35:
		if dummy.health<hp:break
		await physics_frame
	check(dummy.health<hp,"contact state=%d pos=%d/%d lost_focus=%s paused=%s"%[p.state,p.x,dummy.x,arena._lost_focus,arena.paused])
	print("MATRIX_INPUT ",label," x=",old_x,"->",stop_x," hp=",hp,"->",dummy.health)
