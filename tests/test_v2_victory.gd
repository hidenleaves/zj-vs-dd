extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const L=preload("res://scripts/select/match_loader.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
const R=D.Roster
const V=D.BoutClock.VICTORY
const WINNERS:={
	"zj":"任务完成，请求归队。","boxer":"下回，我请你喝茶","xuanling":"走啦，阿霜。",
	"yanqiu":"再接再厉。","xuanyi":"可惜了。","qingya":"风停了。","yanchi":"从我而止。",
	"shenbaiye":"为你默哀。","moqianji":"好样的，悟巧。"}
var failures:=0
var checks:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	call_deferred("run")


func ready(pair:Array)->D:
	var d:=D.new()
	check(Match.apply(d,Match.create(pair[0].size(),pair,0,1)),"config")
	return d


func finish(d:D,side:int):
	for i in 2:
		if i==side:continue
		d.players[i].health=0
		d.players[i].state=d.Fighter.State.DOWN
	d.pending_result="P%d WINS"%(side+1) if side>=0 else "DRAW"
	for k in D.KO_SLOW_STEP:d.advance([{},{}])


func test_clock():
	check(V>=180 and V<=240,"3–4 seconds")
	for slot in R.COUNT:
		for side in [-1,0,1]:
			var pair:=[[slot],[slot]]
			var a:=ready(pair)
			var b:=ready(pair)
			finish(a,side)
			finish(b,side)
			var count:=V if side>=0 else D.BoutClock.DRAW_HOLD
			var initial:=Protocol.digest(a)
			var stamp:=a.clock.snapshot()
			var at:=a.tick
			check(a.winner()==side and a.victory_left==count,"correct outcome")
			for k in count:
				check(Protocol.locked(a,0)==count-k and not a.settled(),"no early release")
				a.advance([{attack=true,axis=1},{skill=true,jump=true}])
				b.advance([{},{}])
				if k%29==0:
					check(Protocol.digest(a)==Protocol.digest(b) and initial!=Protocol.digest(a),"clock and input independent")
				check(a.tick==at and a.clock.snapshot()==stamp,"no combat debit")
			check(a.settled() and b.settled(),"exact release")
			var final_digest:=Protocol.digest(a)
			a.advance([{},{}])
			check(final_digest==Protocol.digest(a) and a.victory_left==0,"no restart")
	var team:=ready([[0,1,2],[2,3,1]])
	for k in 3:
		finish(team,1)
		if k<2:
			check(team.victory_left==0 and team.relay.ready==D.Relay.READY,"only final retirement")
			for t in D.Relay.READY:team.advance([{},{}])
	check(team.victory_left==V and team.winner()==1,"team won")
	var tied:=ready([[0,1,2],[2,3,1]])
	for i in D.Relay.TEAM:
		finish(tied,-1)
		if i<D.Relay.TEAM-1:
			check(tied.victory_left==0 and tied.relay.ready==D.BoutClock.ENTRANCE,"two reserves enter after a double retirement")
			for k in D.BoutClock.ENTRANCE:tied.advance([{},{}])
	check(tied.result=="DRAW" and tied.victory_left==D.BoutClock.DRAW_HOLD and tied.relay.ready==0,"no extra entrance after the final double retirement")
	var left:=ready([[0,1,2],[2,3,1]])
	for i in 2:
		finish(left,0)
		for k in D.Relay.READY:left.advance([{},{}])
	finish(left,-1)
	check(left.result=="P1 WINS" and left.players[0].health==0 and left.victory_left==V and left.relay.ready==0,"bench wins double retirement")


func check_take(v,id:String,take:String,words:String):
	check(v.phrase==words,id+" winning caption")
	if words.is_empty():
		check(v.speech.stream==null and not v.speech.playing,"no borrowed recording for a silent winner")
		return
	var expected:String=R.ENTRY_ROOT%id+take+".ogg"
	check(v.speech.stream!=null and v.speech.stream.resource_path==expected,id+" winning take "+take)
	check(not v.speech.playing and v.speech.bus==&"CastVoice",id+" prepared on the speech lane")


func run():
	root.get_node("MatchLog").recording_enabled=false
	root.get_node("NetRoom").block_auto=true
	var game=root.get_node("GameInput")
	game.solo=false
	game.training=false
	test_clock()
	for slot in R.COUNT:
		var cfg:=Match.create(1,[[slot],[slot]],slot%6,1)
		var loader:=L.new()
		if not await loader.prepare(self,cfg) or not game.submit_match(cfg,loader.resources,false):
			printerr("FAIL load")
			quit(1)
			return
		var a=loader.resources[loader.arena_path].instantiate()
		root.add_child(a)
		a.set_physics_process(false)
		var d:D=a.duel
		var side:=slot%2
		var actor=d.players[side]
		for k in 10:a._advance_match([{},{}])
		if actor.works:
			actor.works.health=0
			actor.works.bird.state=actor.works.Bird.BROKEN
		if actor.kind==7:
			actor.Moves.RULES.shenbaiye._set_units(actor,200)
			for k in 132:a._advance_match([{},{}])
		d.players[1-side].health=33
		d.clock.remaining=1
		a._advance_match([{},{}])
		var v=a.victory
		check(v.visible and v.subject==side and v.cast.actors[side]!=actor,"detached stand-in")
		var id:String=R.IDS[slot]
		var take:="victory"
		var words:String=WINNERS.get(id,"")
		if actor.kind==7:
			take="victory_night"
			words="你自找的。"
		if actor.works:
			take="victory_broken"
			words="回去修修。"
		check_take(v,id,take,words)
		if actor.kind==7:check(v.cast.actors[side].umbrella.phase==2,"night preserved")
		if actor.works:check(v.cast.actors[side].works.health==0 and v.cast.actors[side].works.bird.state==actor.works.Bird.BROKEN,"damaged companions")
		var start:=d.tick
		var handle:=d.get_instance_id()
		var key:=InputEventKey.new()
		key.keycode=KEY_R
		key.pressed=true
		for k in V:
			if k in [2,58,159,209]:a._input(key)
			a._advance_match([{attack=true},{guard=true}])
			check(v.age==k+1 and d.tick==start and v.visible==(k<V-1),"shot on commit")
			if k+1==v.VOICE_CUE-1:check(not v.speech.playing,"no speech before the caption")
			if k+1==v.VOICE_CUE:
				check(v.speech.playing==(not words.is_empty()),"winner speaks exactly on the cue")
				if not words.is_empty():
					a._pause_ultimate(true)
					check(v.speech.stream_paused,"paused winner")
					a._pause_ultimate(false)
					v.speech.stop()
					v.sync(a)
					check(not v.speech.playing,"same committed tick cannot repeat a line")
		check(v.speech.stream==null and not v.speech.playing,"speech cleared at the curtain")
		check(handle==a.duel.get_instance_id() and d.settled(),"rematch remained locked")
		if actor.kind==7 or actor.works:
			# The alternate path shares the winner's body, not their previous line.
			if actor.kind==7:
				for edge in [[1,15,false],[1,16,true],[3,10,true],[3,11,true],[3,12,false]]:
					actor.umbrella.phase=edge[0]
					actor.umbrella.shift=edge[1]
					v.begin(a)
					check_take(v,id,"victory_night" if edge[2] else "victory","你自找的。" if edge[2] else WINNERS[id])
					check(v.cast.actors[side].umbrella.phase==(2 if edge[2] else 0),"winner follows visible robe %s"%[edge])
				actor.umbrella.phase=0
				actor.umbrella.shift=0
			if actor.works:
				actor.works.health=1
				actor.works.bird.state=actor.works.Bird.BROKEN
			v.begin(a)
			check_take(v,id,"victory",WINNERS[id])
			v.sync(a)
			check(not v.speech.playing and v.speech.stream==null,"skipped curtain cannot speak late")
			v.begin(a)
			v.speech.play()
			a.stop_audio()
			check(v.speech.stream==null and not v.speech.playing,"aborting a match releases the winner")
		# A drawn replay must clear the last winner's caption and clip.
		var tie:=ready([[slot],[slot]])
		finish(tie,-1)
		v.begin({duel=tie,scale=a.scale,position=a.position,hud=a.hud})
		check(v.subject==-1 and v.phrase.is_empty() and v.speech.stream==null,"draw cannot inherit the winning line")
		a._restart()
		check(not v.visible and v.cast.actors.is_empty() and v.speech.stream==null and a.duel.victory_left==0 and a.duel.result=="","round reset")
		await preload("res://tests/support/arena_teardown.gd").release(a,a)
	print("VICTORY checks=",checks," failures=",failures)
	quit(int(failures>0))
