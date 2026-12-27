extends SceneTree
## Local playback test. Drive the real main menu and arena with keyboard events.
## No calls to Duel, Fighter, MatchLoader or cheats to progress a match.
var held:=[]
var elapsed:=0
var special:=false
var retreat:=false
var branch:=false
var j_serial:=-1
var opponent_serial:=-1
var z_frames:=0
var ceremony:=0
var seen:=0
var verdict:=""
var last_hp:=[100,100]

func _initialize():
	call_deferred("run")

func press(k:int,on:bool):
	var event=InputEventKey.new()
	event.keycode=k
	event.physical_keycode=k
	event.pressed=on
	Input.parse_input_event(event)

func play(next:Array):
	for k in held:
		if not k in next:press(k,false)
	for k in next:
		if not k in held:press(k,true)
	Input.flush_buffered_events()
	held=next

func frames(n:int,keys:=[]):
	play(keys)
	for j in n:
		await process_frame
		elapsed+=1

func tap(k:int,pause:int):
	await frames(2,[k])
	await frames(pause)

func scene(label:String)->bool:
	for k in 300:
		if current_scene and current_scene.scene_file_path=="res://scenes/"+label+".tscn":
			print("ROOM ",elapsed," ",label)
			return true
		await frames(1)
	printerr("FAIL waiting for ",label," at ",elapsed)
	quit(1)
	return false

func run():
	if not ProjectSettings.get_setting("application/config/local_playtest",false):
		printerr("FAIL requires separate playtest storage")
		quit(1)
		return
	change_scene_to_file("res://scenes/main_menu.tscn")
	if not await scene("main_menu"):return
	await frames(64)
	await tap(KEY_DOWN,35)
	await tap(KEY_ENTER,20)
	if not await scene("select"):return
	await frames(48)
	await tap(KEY_TAB,34)
	await tap(KEY_F4,39)
	await tap(KEY_ENTER,3)
	if not await scene("arena"):return
	var a=current_scene
	var d=a.duel
	if a.combat_ai!=null or d.series!=[3,0,0,0,-1] or a.players[0].kind!=0 or a.players[1].kind!=1:
		printerr("FAIL wrong seat or rules ",d.series," ",a.combat_ai)
		quit(1)
		return
	for f in 4700:
		var p=a.players[0]
		var q=a.players[1]
		if d.finisher_left>0:z_frames+=1
		if d.victory_left>0:ceremony+=1
		if d.settled():break
		var keys:=[]
		var gap:int=absi(q.x-p.x)
		if [p.health,q.health]!=last_hp or (d.tick%60==0 and d.tick!=seen):
			seen=d.tick
			last_hp=[p.health,q.health]
			print("PLAY ",elapsed," tick=",d.tick," gap=",gap," hp=",last_hp," en=",[p.energy,q.energy]," move=",[p.state,p.move,p.age,q.state,q.move,q.age])
		if not a.intro_active and d.tick>=0 and not d.result and not d.finisher_left:
			if d.tick<75:
				if gap>44:keys.append_array([KEY_D,KEY_LEFT])
				elif q.state==q.State.FREE and not special:
					special=true
					keys.append(KEY_COMMA)
				elif q.state==q.State.ATTACK and q.action_serial!=opponent_serial and q.age>=3 and q.moves[q.move].link:
					opponent_serial=q.action_serial
					keys.append(KEY_COMMA)
				if gap<=56:keys.append(KEY_K)
			else:
				if p.state==p.State.FREE and gap>44:
					keys.append(KEY_D if p.x<q.x else KEY_A)
				if q.state==q.State.FREE and gap>115:keys.append(KEY_LEFT if q.x>p.x else KEY_RIGHT)
				if p.state==p.State.FREE and gap<=49 and q.hurt().has_area():
					if p.energy>=100 and q.health<=32:
						keys.append_array([KEY_K,KEY_L])
					else:keys.append(KEY_J)
				elif not branch and p.state==p.State.ATTACK and p.move==1 and p.confirmed and q.health<=77 and p.energy>=50:
					if not d.freeze:
						branch=true
						keys.append(KEY_L)
				elif p.state==p.State.ATTACK and p.moves[p.move].link>0 and p.action_serial!=j_serial and p.age>=2:
					j_serial=p.action_serial
					if p.energy>=100 and q.health<=32 and p.confirmed:
						keys.append_array([KEY_K,KEY_L])
					else:keys.append(KEY_J)
				if not retreat and q.health<=81 and q.state==q.State.STUN:
					retreat=true
					keys.append(KEY_SLASH)
				if retreat and p.state==p.State.STUN and q.state==q.State.FREE:
					keys.append(KEY_COMMA)
		await frames(1,keys)
	await frames(65)
	verdict=d.result
	print("END frame=",elapsed," result=",verdict," finisher=",z_frames," victory=",ceremony," score=",d.series_after()," digest=",preload("res://scripts/net/protocol.gd").digest(d))
	if not d.settled() or d.series_after()!=[3,1,0,1,0] or z_frames<=0 or ceremony<205:
		printerr("FAIL incomplete playthrough")
		quit(1)
		return
	await tap(KEY_R,12)
	if not await scene("select"):return
	await frames(45)
	await tap(KEY_RIGHT,9)
	await tap(KEY_RIGHT,42)
	print("REOPEN ",current_scene.state.series," slots=",current_scene.state.pair())
	var ok:bool=current_scene.state.series==[3,1,0,1,0] and current_scene.state.singles[0]==0 and current_scene.state.singles[1]==4
	await tap(KEY_ENTER,3)
	if not await scene("arena"):return
	await frames(146)
	await frames(28,[KEY_D,KEY_LEFT])
	await frames(12)
	print("REAL_INPUT frames=",elapsed," next_clock=",current_scene.duel.tick," failures=",int(not ok))
	await preload("res://tests/support/arena_teardown.gd").release(current_scene,current_scene)
	quit(int(not ok))
