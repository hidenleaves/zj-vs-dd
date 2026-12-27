extends SceneTree
## Drive the local Arena through an actual reserve substitution. Only KO is
## staged. Neither the presentation nor the relay clock is started by the test.
const Match=preload("res://scripts/combat/match_config.gd")
const Loader=preload("res://scripts/select/match_loader.gd")
const D=preload("res://scripts/combat/duel.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")
const R=Match.Roster
const ENTRY:="res://assets/characters/%s/entry/%s.ogg"
var failures:=0
var scenario:=""


func _initialize():
	call_deferred("run")


func check(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",scenario," ",label)


func retire(a,mask:int):
	var d:D=a.duel
	for seat in 2:
		if mask & (1<<seat):
			d.players[seat].health=0
			d.players[seat].state=D.Fighter.State.DOWN
	d.pending_result={1:"P2 WINS",2:"P1 WINS",3:"DRAW"}[mask]
	for k in D.KO_SLOW_STEP:
		a._advance_match([{},{}])


func entrance(a,mask:int,reserve:bool,pair:Array):
	var d:D=a.duel
	var u=a.battle_intro
	var voice=u.speech
	var start:=d.tick
	var sword:=not pair.is_empty()
	var solo:=mask!=3
	var duration:=150 if solo else (420 if sword else 300)
	check(u.active and u.substitute==reserve and u.cast.entrants==mask,"entrants")
	check(u.duration==duration and (not reserve or d.relay.ready==duration),"duration")
	check(voice.speaker==-1 and voice.stream==null,"previous clip cleared")
	var expected:=[]
	if sword:
		var left:=0 if d.players[0].x<=d.players[1].x else 1
		var words:=["还想逃去哪？","无知者无畏。"] if pair[0]=="qingya" else ["到此为止吧。","绝无可能！"]
		if solo:words[0]="逃去哪？" if pair[0]=="qingya" else "到此为止。"
		for n in 2:
			var seat:=left if n==0 else 1-left
			var p=d.players[seat]
			check(R.character_id(p.kind,p.spirit)==pair[n],"active fighter %d"%seat)
			var take:="sword_open" if n==0 else "sword_reply"
			if solo:take="meet_open" if n==0 else ("meet_reply" if pair[0]=="qingya" else "sword_reply")
			expected.append([seat,ENTRY%[pair[n],take]])
			var line:Dictionary=u.cast.lines[n]
			var clip:AudioStream=voice.clips[n]
			check(clip!=null and line.cue+4+ceili(60.*clip.get_length())<=line.end,"syllable fits catch-up margin")
		check(u.cast.lines.size()==2 and u.cast.lines[0].words==words[0] and u.cast.lines[1].words==words[1],"captions")
	elif solo:
		expected.append([int(mask==2),ENTRY%["yanqiu","relay"]])
		check(u.cast.bond.is_empty() and u.cast.lines.size()==1,"ordinary reserve after sword pair")
	var heard:=[]
	var previous:AudioStream
	for frame in range(1,duration+1):
		if reserve:
			a._advance_match([{attack=true},{attack=true}])
			check(d.relay.ready==duration-frame and Protocol.locked(d,0)==duration-frame,"lock %d"%frame)
		else:
			a._physics_process(1./60.)
		check(d.tick==start,"fight locked %d"%frame)
		# Collect actual player assignments, not the list of scheduled takes.
		if voice.stream!=previous:
			previous=voice.stream
			if previous:
				heard.append([voice.speaker,previous.resource_path])
				check(voice.playing and frame<duration,"clip starts before release")
	if not expected.is_empty():
		check(heard==expected,"recordings %s expected %s"%[heard,expected])
	check(not u.active and u.armed,"armed on final frame")
	check(voice.stream==null and not voice.playing and u.cast.line_index()==-1,"silent gate")
	a._advance_match([{attack=true},{attack=true}])
	check(d.tick==start+1 and u.fight_age==0 and d.players[0].state==D.Fighter.State.ATTACK
			and d.players[1].state==D.Fighter.State.ATTACK,"first playable frame %d"%(duration+1))
	check(voice.speaker==-1 and voice.stream==null and u.cast.line_index()==-1,"no stale speech or caption")


func bout(game,pair:Array,mask:int):
	scenario="%s left, substitution %d"%[pair[0],mask]
	var teams:=[]
	for seat in 2:
		var target:int=R.IDS.find(pair[seat])
		var first:int=R.IDS.find(pair[1-seat] if mask==3 else "boxer")
		var last:int=R.IDS.find("yanqiu")
		teams.append([first,target,last] if mask & (1<<seat) else [target,first,last])
	var config:=Match.create(3,teams,1,1)
	var loader:=Loader.new()
	if not await loader.prepare(self,config) or not game.submit_match(config,loader.resources,false):
		check(false,"load and submit")
		return
	var a=loader.resources[loader.arena_path].instantiate()
	a.force_intro_for_test=true
	root.add_child(a)
	a.set_physics_process(false)
	entrance(a,3,false,[pair[1],pair[0]] if mask==3 else [])
	retire(a,mask)
	entrance(a,mask,true,pair)
	var next_mask:=1 if mask==3 else mask
	retire(a,next_mask)
	entrance(a,next_mask,true,[])
	await Teardown.release(a,a)


func run():
	var game=root.get_node("GameInput")
	root.get_node("MatchLog").recording_enabled=false
	root.get_node("NetRoom").block_auto=true
	game.solo=false
	game.training=false
	for pair in [["qingya","xuanyi"],["xuanyi","qingya"]]:
		for mask in [1,2,3]:
			await bout(game,pair,mask)
	print("SWORD_ENCOUNTER bouts=6 failures=",failures)
	quit(int(failures>0))
