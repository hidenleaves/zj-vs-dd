extends SceneTree
const Intro=preload("res://scripts/presentation/battle_intro.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const D=preload("res://scripts/combat/duel.gd")
const Clock=D.BoutClock
const Cast=Intro.Cast
const FIRST_BEAT:=Cast.FIRST+Cast.ACCENT
const SECOND_BEAT:=Cast.REPLY+Cast.ACCENT
const L=preload("res://scripts/select/match_loader.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")
const BGM=preload("res://assets/audio/music/battle_bgm_128.wav")
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)


func _initialize():
	call_deferred("run")


func restart_locked(a)->bool:
	var match_id:int=a.duel.get_instance_id()
	var frame:int=a.battle_intro.frame
	var key:=InputEventKey.new()
	key.keycode=KEY_R
	key.pressed=true
	a._input(key)
	if a.touch_pad:
		a.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		a.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		a.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	return not a.paused and a.duel.get_instance_id()==match_id and a.battle_intro.frame==frame


func attack(a,pressed:bool):
	if a.touch_pad:
		var finger:=InputEventScreenTouch.new()
		finger.index=1
		finger.position=a.touch_pad.button_center("attack")
		finger.pressed=pressed
		root.push_input(finger,true)
	elif pressed:Input.action_press("p1_attack")
	else:Input.action_release("p1_attack")


func toggle_effects(a):
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=KEY_F2
		key.physical_keycode=KEY_F2
		key.pressed=down
		a.get_viewport().push_input(key,true)


func check_frozen_shot(a):
	var u=a.battle_intro
	var frame:int=u.frame
	var shot:Transform2D=a.transform
	toggle_effects(a)
	check(a.hud.reduced and a.camera_zoom<=1.001 and not u.shake_enabled and not u.flash_enabled,"F2 widens a stalled close-up")
	toggle_effects(a)
	check(not a.hud.reduced and a.transform.is_equal_approx(shot) and u.frame==frame and u.active,"F2 restores the same committed frame")


func check_performer(u,mask:int,k:int):
	var first:=1 if mask==2 else 0
	var side:=-1
	var local:=-1
	if k>=Cast.FIRST and k<Cast.FIRST+Cast.LENGTH:
		side=first
		local=k-Cast.FIRST
	elif mask==3 and k>=Cast.REPLY and k<Cast.REPLY+Cast.LENGTH:
		side=1-first
		local=k-Cast.REPLY
	check(u.cast.active_side()==side and u.cast.local_tick(0)==(local if side==0 else -1) and u.cast.local_tick(1)==(local if side==1 else -1),"stage order and pose clock %d/%d"%[mask,k])


func queued_intro(a,transport:String):
	# Exercise each receiver without opening a socket. Keep its send window
	# full, drain four committed frames in a burst, then leave a gap.
	var peer=root.get_node(transport).get_script().new()
	peer.seat=1
	peer.phase=peer.PLAY
	peer.countdown=Protocol.COUNT_IN
	a._restart()
	var u=a.battle_intro
	var stamp:=Protocol.digest(a.duel)
	var released:=[]
	var record:=func():released.append([peer.frame,a.duel.tick])
	u.unlocked.connect(record)
	var neutral:=Protocol.pack_pair(Protocol.pack_input({}),Protocol.pack_input({}))
	for start in range(0,Protocol.COUNT_IN,4):
		peer.sent=peer.frame+Protocol.AHEAD
		peer.actions.attack_edge=true
		peer.step(a,{attack=true})
		check(peer.frame==start and u.frame==start and not peer.actions.attack_edge,"no pose or attack on a stalled "+transport)
		for i in mini(4,Protocol.COUNT_IN-start):peer.stream.append(neutral)
		while not peer.stream.is_empty():
			var before:int=peer.frame
			peer.sent=before+Protocol.AHEAD
			peer.step(a,{attack=true})
			if peer.frame==before:
				check(false,"stalled commit receiver "+transport)
				break
			check(u.frame==peer.frame and peer.countdown==Protocol.COUNT_IN-peer.frame and Protocol.digest(a.duel)==stamp,"committed intro clock "+transport)
	peer.sent=peer.frame+Protocol.AHEAD
	peer.step(a,{})
	check(u.armed and u.fight_age<0 and released.is_empty(),"waiting at the final "+transport+" packet gap")
	peer.stream.append(Protocol.pack_pair(Protocol.pack_input({attack=true}),Protocol.pack_input({})))
	peer.step(a,{})
	check(u.fight_age==0 and released==[[Protocol.COUNT_IN+1,0]] and a.duel.players[0].state==D.Fighter.State.ATTACK,"only the first playable "+transport+" commit opens FIGHT")
	u.unlocked.disconnect(record)
	peer.free()


func relay_bout(a,ref:D,mask:int,opened:Array,calls:Array)->bool:
	var d:D=a.duel
	var u=a.battle_intro
	var releases:=opened.size()
	calls.clear()
	for sim in [d,ref]:
		for i in 2:
			if mask&(1<<i):
				sim.players[i].health=0
				sim.players[i].state=D.Fighter.State.DOWN
			else:
				sim.players[i].health=30
				sim.players[i].energy=81
				if sim.players[i].works:sim.players[i].works.health=0
		sim.pending_result={1:"P2 WINS",2:"P1 WINS",3:"DRAW"}[mask]
	for k in D.KO_SLOW_STEP:
		a._advance_match([{},{}])
		ref.advance([{},{}])
	var start:=d.tick
	var duration:int=Clock.entrance_for(mask)
	check(d.relay.ready==duration and u.duration==duration and u.active and u.substitute and u.cast.entrants==mask,"relay mask %d"%mask)
	for i in 2:
		if not (mask&(1<<i)):
			check(d.players[i].health==44 and d.players[i].energy==81,"returning fighter keeps resources")
			if d.players[i].works:
				check(d.players[i].works.health==0 and u.cast.actors[i].works.health==0,"destroyed companion stays down")
	var ready_shot:Transform2D
	for k in range(1,duration+1):
		if k in [FIRST_BEAT,SECOND_BEAT] and not restart_locked(a):
			check(false,"restart interrupted a relay entrance")
			return false
		if k==duration-2:attack(a,true)
		a._advance_match([{attack=true},{skill=true}])
		ref.advance([{},{}])
		check(d.tick==start and d.clock.remaining==Clock.LIMIT and d.relay.ready==duration-k,"relay clock %d/%d"%[mask,k])
		check(Protocol.locked(d,0)==duration-k,"committed relay input barrier %d/%d"%[mask,k])
		check(Protocol.digest(d)==Protocol.digest(ref),"relay ignores input at %d/%d"%[mask,k])
		if a.touch_pad and k in [FIRST_BEAT,SECOND_BEAT,Clock.SOLO_ENTRANCE,duration-1]:
			a._sync_touch()
			var opacity:float=a.touch_pad.modulate.a
			check(is_equal_approx(opacity,1.) if k>=duration-1 else opacity<.25,"touch fade follows the current relay duration")
		if k<duration:
			check(u.active and u.frame==k and u.fight_age<0 and opened.size()==releases,"relay stays locked")
			check_performer(u,mask,k)
			if k==duration-1:ready_shot=a.transform
			if k in [FIRST_BEAT,SECOND_BEAT]:
				var fresh:=int(mask==2 or k==SECOND_BEAT)
				var feet:Vector2=a.transform*Vector2(d.players[fresh].x,280.)
				check(absf(feet.x-320.)<96. and feet.y<360 and a.camera_zoom>1.,"camera follows the reserve")
				check(a.hud.intro_shutters and is_zero_approx(a.hud.modulate.a),"reserve leaves HUD hidden during the gesture")
				check_frozen_shot(a)
			if mask==3 and k==Clock.SOLO_ENTRANCE:
				check(calls==[[0,FIRST_BEAT]] and not u.armed and a.hud.intro_shutters,"double retirement still waits for the reply")
	var expected:=[[0,FIRST_BEAT],[1,SECOND_BEAT]] if mask==3 else [[int(mask==2),FIRST_BEAT]]
	check(calls==expected and not u.active and u.armed and u.cast.actors.is_empty(),"relay cues and release %d"%mask)
	check(a.transform.is_equal_approx(ready_shot) and is_equal_approx(a.hud.modulate.a,1.),"relay returns to joint shot before FIGHT")
	a._physics_process(1./60.)
	attack(a,false)
	ref.advance([{attack=true},{}])
	check(u.fight_age==0 and d.players[0].state==D.Fighter.State.ATTACK and opened.size()==releases+1 and opened.back()==start and d.tick==start+1,"relay held attack on FIGHT")
	check(Protocol.digest(d)==Protocol.digest(ref),"relay first input matches independent simulation")
	return true


func run():
	var game=root.get_node("GameInput")
	root.get_node("MatchLog").recording_enabled=false
	root.get_node("NetRoom").block_auto=true
	game.solo=false
	game.training=false
	check(Clock.HZ==60 and Clock.SOLO_ENTRANCE*2==5*Clock.HZ and Clock.ENTRANCE==2*Clock.SOLO_ENTRANCE,"two and a half seconds per entering fighter")
	check(Clock.entrance_for(1)==Clock.SOLO_ENTRANCE and Clock.entrance_for(2)==Clock.SOLO_ENTRANCE and Clock.entrance_for(3)==Clock.ENTRANCE,"entrance length follows the arriving seats")
	check(Cast.FIRST==6 and Cast.REPLY==Cast.FIRST+Clock.SOLO_ENTRANCE and Cast.LENGTH==132 and Cast.ACCENT==Clock.HZ,"each gesture gets a full 132 ticks")
	check(Intro.TOTAL_FRAMES==Clock.ENTRANCE and Protocol.COUNT_IN==Clock.ENTRANCE and D.Relay.READY==Clock.SOLO_ENTRANCE,"one clock across seats")
	check(not Protocol.may_send(5,5) and Protocol.may_send(5,4) and Protocol.may_send(0,0),"no lookahead crosses the lock")
	check(Intro.FIGHT.get_width()>500 and Intro.FIGHT.get_width()==Intro.FIGHT.get_height()*3,"wide signal")
	check(BGM is AudioStreamWAV and BGM.stereo and absf(BGM.get_length()-60.)<.001,"loop music source")
	check(AudioServer.get_bus_index("Music")>=0,"music bus")
	var loader:=L.new()
	var ids:=Match.Roster.IDS
	var config:=Match.create(3,[
		[ids.find("yanchi"),ids.find("moqianji"),ids.find("yanqiu")],
		[ids.find("qingya"),ids.find("moqianji"),ids.find("shenbaiye")]],1,1)
	if not await loader.prepare(self,config) or not game.submit_match(config,loader.resources,false):
		printerr("FAIL setup");quit(1);return
	var a=loader.resources[loader.arena_path].instantiate()
	a.force_intro_for_test=true
	root.add_child(a)
	a.set_physics_process(false)
	var u=a.battle_intro
	var d=a.duel
	var opened:=[]
	var calls:=[]
	u.unlocked.connect(func():opened.append(d.tick))
	u.accented.connect(func(i:int):calls.append([i,u.frame]))
	check(a.intro_active and d.tick==0 and u.visible and u.duration==Clock.ENTRANCE,"starts locked")
	a.hud.reduced=true
	a._start_round()
	check(not u.shake_enabled and not u.flash_enabled,"reduced effects")
	a.hud.reduced=false
	a._start_round()
	check(a.hud.intro_shutters and not a.battle_music.playing and not u.has_signal("countdown_changed"),"no numeric countdown")
	check(u.find_children("*","TextureRect",true,false).is_empty(),"no portrait or painted wing overlays")
	var digest:=Protocol.digest(d)
	var bed:AudioStream=a.ambience.stream
	check(a.ambience.playing and bed!=null and a.ambience.bus==&"SFX","on-stage ambience before the fighters move")
	var ref:=D.new()
	check(Match.apply(ref,config),"independent simulation")
	for k in range(1,Intro.TOTAL_FRAMES+1):
		if k in [FIRST_BEAT,SECOND_BEAT]:check(restart_locked(a),"restart blocked while entrants are on stage")
		if k==Clock.ENTRANCE-9:attack(a,true)
		if k==Clock.ENTRANCE-2:
			attack(a,false)
			Input.action_press("p2_right")
		a._physics_process(1./60.)
		check(u.frame==k and d.tick==0 and Protocol.digest(d)==digest,"presentation separate %d"%k)
		check_performer(u,3,k)
		if k in [FIRST_BEAT,SECOND_BEAT]:
			check_frozen_shot(a)
			var side:=int(k==SECOND_BEAT)
			var p=d.players[side]
			var name:=D.Roster.character_id(p.kind,p.spirit)
			check(a.action_voices[side].stream!=null and a.action_voices[side].stream.resource_path==D.Roster.gesture_sound(name),"accent belongs to "+name)
			check(a.hud.intro_shutters and is_zero_approx(a.hud.modulate.a),"unobstructed stage during the gesture")
			check(u.cast.active_side()==side and u.cast.local_tick(side)==Cast.ACCENT,"left gesture before right reply")
			check(u.cast.local_tick(1-side)==-1 and d.players[side].state==D.Fighter.State.FREE,"only the featured fighter acts")
			check(a.action_voices[side].playing and a.action_voices[side].stream!=null,"accent on the performing side")
		if k<Intro.TOTAL_FRAMES:check(a.intro_active and not a.battle_music.playing and not a.system_sound.playing,"no start announcement during entrance")
	check(calls==[[0,FIRST_BEAT],[1,SECOND_BEAT]] and opened.is_empty() and u.armed and not a.intro_active,"released and waiting for first input")
	check(a.ambience.stream==bed and a.ambience.playing,"stage does not change on FIGHT")
	check(not a.hud.intro_shutters and is_equal_approx(a.hud.modulate.a,1.),"life bars return before FIGHT")
	check(u.fight_age<0 and not u.visible and u.cast.actors.is_empty() and u.cast.motions.is_empty(),"return to live fighters before FIGHT")
	check(a.battle_music.playing and a.ambience.playing and a.battle_music.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"restore looped music and ambience")
	toggle_effects(a)
	check(a.hud.reduced and u.armed and u.fight_age<0 and opened.is_empty(),"F2 while waiting for the first input keeps the lock")
	var from:int=d.players[1].x
	a._physics_process(1./60.)
	Input.action_release("p2_right")
	ref.advance([{},{axis=1}])
	check(d.tick==1 and d.clock.remaining==Clock.LIMIT-1 and u.fight_age==0 and u.visible and opened==[0],"FIGHT on first playable frame")
	check(not u.shake_enabled and not u.flash_enabled,"FIGHT respects F2 at the barrier")
	toggle_effects(a)
	check(not a.hud.reduced and u.shake_enabled==game.shake and u.flash_enabled==game.flash and u.fight_age==0,"F2 restores the configured effects without replaying FIGHT")
	check(d.players[1].x>from and d.players[0].state==D.Fighter.State.FREE,"held walk yes; stale attack no")
	for k in Intro.SIGNAL_TICKS:
		a._advance_match([{},{}])
		ref.advance([{},{}])
	check(not u.visible and a.system_sound.stream==a.ROUND_START and opened==[0],"short signal, one announcement")
	check(Protocol.digest(d)==Protocol.digest(ref),"first playable inputs match independent simulation")
	for mask in [2,1,3]:
		check(relay_bout(a,ref,mask,opened,calls),"completed relay %d"%mask)
	# A late peer can cross both accents in one commit. P2 is now on the left.
	calls.clear()
	for i in 2:
		d.players[i].x=480-i*320
		d.players[i].face=2*i-1
	a._start_round()
	a.sync_online_intro(12)
	a.sync_online_intro(12)
	a.sync_online_intro(11)
	check(u.frame==12 and u.cast.active_side()==1 and calls.is_empty(),"stale network clock ignored")
	a.sync_online_intro(Clock.ENTRANCE-1)
	a.sync_online_intro(Clock.ENTRANCE-1)
	check(u.active and not u.armed and u.fight_age<0 and calls.map(func(e):return e[0])==[1,0],"coalesced commits play each cue once in spatial order")
	a.sync_online_intro(Intro.TOTAL_FRAMES)
	a.sync_online_intro(Intro.TOTAL_FRAMES)
	check(u.armed and not a.intro_active and u.fight_age<0 and calls.size()==2 and opened.size()==4,"late commit must not trigger FIGHT")
	calls.clear()
	a._start_round()
	a.sync_online_intro(FIRST_BEAT)
	toggle_effects(a)
	a.sync_online_intro(Clock.SOLO_ENTRANCE)
	check(u.active and not u.armed and u.cast.active_side()==-1 and calls==[[1,FIRST_BEAT]],"halfway between the two gestures stays locked")
	a.sync_online_intro(SECOND_BEAT)
	check(a.camera_zoom<=1.001 and calls==[[1,FIRST_BEAT],[0,SECOND_BEAT]],"reduced motion spans the entire reply")
	toggle_effects(a)
	check(a.camera_zoom>1. and u.frame==SECOND_BEAT,"resume the reply on its committed frame")
	a.sync_online_intro(Clock.ENTRANCE)
	check(u.armed and u.fight_age<0 and opened.size()==4 and calls.size()==2,"changing motion cannot fire FIGHT early")
	for transport in ["NetRoom","NetDuel"]:queued_intro(a,transport)
	await Teardown.release(a,a)
	print("BATTLE_INTRO checks=",checks," failures=",failures)
	quit(int(failures>0))
