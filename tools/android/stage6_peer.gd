extends SceneTree
const Protocol = preload("res://scripts/net/protocol.gd")
var net
var args := OS.get_cmdline_user_args()
var idle := "--idle" in args
var period := -1
var finished := 0
var first_code := 0

func _initialize():
	call_deferred("run")

func fail(reason:String):
	printerr("PEER_FAIL ",reason," note=",net.note)
	quit(1)

func run():
	net=root.get_node("NetRoom")
	net.block_auto=true
	root.get_node("VersionClient").checked=true
	root.get_node("MatchLog").recording_enabled=false
	physics_frame.connect(play_inputs)
	var code := int(args[0])
	var port := int(args[1])
	var target := 3 if "--team" in args else 1
	if not net.connect_server("ws://127.0.0.1",port):
		fail("connect")
		return
	var last := ""
	var entered := false
	var retry := 0
	var done := false
	var deadline := Time.get_ticks_msec()+900000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		var state := str(net.phase," code=",net.code," seat=",net.seat," mode=",net.mode," picks=",net.choices," votes=",net.votes," map=",net.map_id," round=",net.round_id)
		if state!=last:
			print("STATE ",state," ",net.note)
			last=state
		match net.phase:
			net.LOBBY:
				if entered and not first_code:continue
				if entered:
					fail("left lobby")
					return
				entered=true
				if code>0:net.join_room(code)
				else:net.create_room()
			net.WAITING,net.ROOM:
				if not first_code:
					first_code=net.code
					print("PC_ROOM ",first_code," seat=",net.seat)
				if net.phase!=net.ROOM or net.draft.waiting() or net.votes[net.seat]:continue
				if net.seat==0 and net.mode!=target:
					net.choose_mode(target)
				elif net.choices[net.seat]<0:
					if net.mode==3:net.choose_team([4,2,0] if not idle else [6,5,1])
					else:net.choose(4 if not idle else 6,false)
				elif net.choices[1-net.seat]>=0:
					var plan=net.draft.state.config()
					if not await net.assets.prepare(self,plan):continue
					if net.phase==net.ROOM and net.draft.matches(plan.ticket):
						net.choose(net.choices[net.seat],true)
			net.PLAY:
				if not current_scene or not current_scene.get("players"):continue
				var arena=current_scene
				if int(net.frame/120.)!=period:
					period=int(net.frame/120.)
					print("PC_PLAY round=",net.round_id," frame=",net.frame," hp=",arena.players[0].health,",",arena.players[1].health," countdown=",net.countdown)
				if finished>0 and net.round_id>finished and net.code==first_code and net.countdown==0 and arena.duel.tick>=180 and not done:
					done=true
					print("PC_REMATCH_OK room=",net.code," round=",net.round_id," tick=",arena.duel.tick)
					if not "--hold" in args:
						await create_timer(1.).timeout
						net.leave_room()
						await create_timer(.3).timeout
						quit(0)
						return
			net.OVER:
				if finished!=net.round_id:
					if not current_scene or not current_scene.get("duel") or current_scene.duel.result=="":
						fail("round ended without a verdict")
						return
					finished=net.round_id
					print("PC_RESULT round=",finished," result=",current_scene.duel.result," frame=",net.frame," digest=",Protocol.digest(current_scene.duel))
				if not net.votes[net.seat] and Time.get_ticks_msec()>retry:
					retry=Time.get_ticks_msec()+1500
					net.rematch()
					print("PC_REMATCH_REQUEST room=",net.code)
			net.OFF:
				fail("offline")
				return
	fail("timeout")

func key(action:String,on:bool):
	if on and not Input.is_action_pressed(action):Input.action_press(action)
	elif not on and Input.is_action_pressed(action):Input.action_release(action)

func play_inputs():
	if idle:return
	if net.phase!=net.PLAY or net.countdown>0 or not current_scene or not current_scene.get("players"):
		for name in ["left","right","attack","ranged","jump"]:key("p1_"+name,false)
		return
	var me=current_scene.players[net.seat]
	var other=current_scene.players[1-net.seat]
	var dx=other.x-me.x
	var same=abs(me.y-other.y)<52
	var above=me.grounded and other.grounded and me.y<other.y
	if above and me.state==me.State.FREE and Engine.get_physics_frames()%8==0:
		net.actions.sample({drop=true})
	key("p1_jump",not same and me.y>other.y and me.grounded and abs(dx)<90 and Engine.get_physics_frames()%12==0)
	key("p1_left",not above and dx < -39)
	key("p1_right",not above and dx > 39)
	key("p1_attack",same and abs(dx)<74 and Engine.get_physics_frames()%6==0)
	key("p1_ranged",same and abs(dx)>=74 and Engine.get_physics_frames()%15==0)
