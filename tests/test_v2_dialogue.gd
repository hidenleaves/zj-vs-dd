extends SceneTree
## Exercise the same schedules as the arena, including the actual audio lane.
## Verify the shipped takes first, then simulate a missing recording.
const Intro=preload("res://scripts/presentation/battle_intro.gd")
const Cast=Intro.Cast
const Text=Cast.Dialogue
const R=Cast.D.Roster
const Match=preload("res://scripts/combat/match_config.gd")
const Wire=preload("res://scripts/net/protocol.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")
const BONDS={"qingya/xuanyi":"sword","xuanyi/qingya":"sword"}
const LEGACY=["xuanling/xuanyi","xuanyi/xuanling"]
const BASIC=["open","reply","relay"]
const SPECIAL={"qingya":["还想逃去哪？","无知者无畏。"],"xuanyi":["到此为止吧。","绝无可能！"]}

# Per opener, each line is [start, span] in committed frames.
const RELAY_LINES={"qingya":[[0,61],[62,87]],"xuanyi":[[0,61],[62,82]]}

class Board extends Control:
	var duel:Cast.D
	var reduced:=false
	var touch_play:=false
	var intro_shutters:=false

var intro:=Intro.new()
var board:=Board.new()
var locks:=[]
var cues:=[]
var ordinary:={}
var special:={}
var directions:={}
var checks:=0
var failures:=0
var cases:=0


func _initialize():
	run.call_deferred()


func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=12:printerr("FAIL ",label)


func setup(a:int,b:int,left:int):
	var d:=Cast.D.new()
	check(Match.apply(d,Match.create(1,[[a],[b]],0,1)),"duel configuration")
	if left==1:
		for i in 2:
			d.players[i].x=480-320*i
			d.players[i].face=2*i-1
	board.duel=d


func verify_line(line:Dictionary,id:String,seat:int,order:int,bond:String,opener:String,start:int,span:int,brief:bool):
	var key:String=BASIC[order] if bond=="" else bond+"_"+BASIC[order]
	var words:String=Text.ORDINARY[id][order] if bond=="" else SPECIAL[opener][order]
	if brief:
		key="meet_open" if order==0 else ("sword_reply" if id=="qingya" else "meet_reply")
		if order==0:words="逃去哪？" if id=="qingya" else "到此为止。"
	var filename:="res://assets/characters/%s/entry/%s"%[id,key]
	check(line.id==id and line.seat==seat and line.take==key,"speaker and take "+filename)
	check(not words.is_empty() and line.words==words,"authored text "+filename)
	check(line.start==start and line.end==start+span,"slot "+filename)
	var onset:int=[65,39,80][order] if id=="moqianji" else Text.ONSET[id]
	check(line.cue==([6,67][order] if brief else start+onset),"cue "+filename)
	check(Text.candidates(line)==[filename+".ogg",filename+".wav"],"separate clip with fallback "+filename)
	var slots:=ordinary if bond=="" else special
	check(slots.get(filename,words)==line.words,"the same take always has the same words "+filename)
	slots[filename]=words
	var room:int=line.end-line.cue-Text.MAX_LATE-(3 if key.begins_with("meet_") else Text.TAIL)
	check(room>0 and is_equal_approx(Text.max_seconds(line),float(room)/60.),"recording budget "+filename)
	check(not Text.accepts(line,null),"a missing take is silent")
	var recorded:=Text.recording(line)
	check(recorded!=null and recorded.resource_path==filename+".ogg","installed recording with correct duration "+filename)


func verify_case(a:int,b:int,left:int,mask:int):
	var ids:=[R.IDS[a],R.IDS[b]]
	var pair:="%s/%s"%[ids[left],ids[1-left]]
	var bond:String=BONDS.get(pair,"")
	var short_pair:=mask!=3 and bond=="sword"
	var legacy:bool=mask==3 and pair in LEGACY
	var span:=150 if mask!=3 else 420 if bond!="" or legacy else 300
	var label:="%s left=%d mask=%d"%[pair,left,mask]
	var is_relay:=mask!=3 or left==1
	board.duel.tick=777 if is_relay else 0
	board.touch_play=left==1
	board.reduced=mask==2
	intro.roster(board)
	var stamp:=Wire.digest(board.duel)
	locks.clear()
	cues.clear()
	intro.start(mask,is_relay)
	var cast:=intro.cast
	check(cast.left==left and cast.bond==("tea" if legacy else bond),label+" stage order and relationship")
	check(intro.duration==span and cast.duration==span,label+" agreed length")
	var expected:=[]
	for seat in [left,1-left]:
		var appears:bool=(mask & (1<<seat))!=0 and ids[seat]!="naruto"
		check((cast.pages[seat]!=null)==(appears or short_pair),label+" incoming drawing or rival response")
		if short_pair:
			# Both have to finish before FIGHT, including the catch-up allowance.
			var slot:=int(seat!=left)
			var timing:Array=RELAY_LINES[ids[left]][slot]
			expected.append([seat,slot,timing[0],timing[1]])
			continue
		if not appears:continue
		var order:=2 if mask!=3 else int(seat!=left)
		if order==0 and ids[seat]=="xuanling":continue
		var start:int=Cast.REPLY if order==1 else Cast.FIRST
		expected.append([seat,order,start,Cast.LENGTH])
	if bond!="":
		directions[pair]=true
	check(cast.lines.size()==expected.size() and intro.speech.clips.size()==expected.size(),label+" exact lines and tracks")
	if cast.lines.size()!=expected.size():return
	var points:=[0,span-1,span]
	for n in expected.size():
		var seat:int=expected[n][0]
		var line:=cast.lines[n]
		verify_line(line,ids[seat],seat,expected[n][1],bond,ids[left],expected[n][2],expected[n][3],short_pair)
		check(intro.speech.clips[n]!=null and intro.speech.clips[n]==Text.recording(line),label+" speaker bound to their own clip")
		points.append_array([line.cue-Text.LEAD-1,line.cue-Text.LEAD,line.cue-1,line.cue,line.end-1,line.end])
		if n>0:check(cast.lines[n-1].end<=line.cue-Text.LEAD,label+" no overlapping subtitles")
	if (bond!="" or legacy) and not short_pair:
		points.append_array([299,300,301])
		for start in [300]:
			points.append_array([start-1,start,start+24,start+Cast.Page.ECHO_SPAN-1,start+Cast.Page.ECHO_SPAN])
	points.sort()
	# Missing files must remain safe after optional recordings are installed.
	intro.speech.clips.fill(null)
	for k in points:
		if k>span:continue
		intro.tick(k-intro.frame)
		var shown:=-1
		for n in cast.lines.size():
			var line:=cast.lines[n]
			if k>=line.cue-Text.LEAD and k<line.end:shown=n
		check(cast.line_index()==shown and cast.elapsed==k,label+" caption at "+str(k))
		check(not intro.speech.playing and intro.speech.speaker==-1 and intro.speech.stream==null,label+" silent track")
		if k<span:
			for seat in 2:
				var page:=cast.pages[seat]
				if page==null:continue
				var age:int=k-300
				var extra:bool=(bond!="" or legacy) and age>=0 and age<Cast.Page.ECHO_SPAN
				check(page.echo==(cast.bond if extra else ""),label+" gesture at "+str(k))
				if extra:check(page.frame>=0 and page.age==age and cast.actors[seat].has_meta(&"intro_art"),label+" visible exchange")
			intro.playable()
			check(intro.active and not intro.armed and intro.fight_age<0 and locks.is_empty() and cues.is_empty(),label+" locked")
	check(intro.armed and not intro.active and locks==[span] and cues.is_empty(),label+" waiting for input")
	intro.tick(8)
	intro.playable()
	check(intro.fight_age==0 and not intro.armed and cues==[span],label+" first FIGHT")
	intro.playable()
	if short_pair:
		check(cast.lines[1].end<span and cast.line_index()==-1 and intro.speech.clips.is_empty(),label+" no speech or caption after gate")
	check(cues.size()==1 and Wire.digest(board.duel)==stamp,label+" no duplicate or combat mutation")
	cases+=1


func check_audio():
	# Borrow an existing short, non-vocal effect only in the muted test player.
	# No file is added to a character pack and no take is written to disk.
	var fx:=load("res://assets/audio/combat/knife.wav") as AudioStreamWAV
	check(fx!=null,"local timing sample")
	if not fx:return
	var voice:=intro.speech
	voice.volume_db=-80.
	var looping:=fx.duplicate() as AudioStreamWAV
	looping.loop_mode=AudioStreamWAV.LOOP_FORWARD
	for reverse in 2:
		setup(R.IDS.find("xuanyi"),R.IDS.find("qingya"),reverse)
		for n in 2:
			for jump in [1,Text.MAX_LATE,Text.MAX_LATE+1]:
				intro.start()
				var line:=intro.cast.lines[n]
				check(Text.accepts(line,fx),"short non-looping clip fits")
				check(not Text.accepts(line,looping),"a looping take cannot outlive the entrance")
				voice.clips.fill(fx)
				intro.tick(line.cue-1)
				check(voice.speaker==-1 and not voice.playing,"the subtitle can lead the voice")
				intro.tick(jump)
				var allowed:bool=jump<=Text.MAX_LATE
				check(voice.playing==allowed and voice.speaker==(line.seat if allowed else -1),"late cue "+str([n,jump]))
				voice.stop()
				voice.advance(intro.cast,line.cue-1 if allowed else intro.frame)
				check(not voice.playing,"repeated crossing cannot replay the same line")
				voice.advance(intro.cast,intro.frame)
				check(not voice.playing,"duplicate commit cannot replay the cue")
				intro.tick(line.end-intro.frame)
				check(voice.speaker==-1 and voice.stream==null,"old clip cleared at line exit")
		# A burst can skip the answer and jump into the silent two-shot.
		intro.start()
		voice.clips.fill(fx)
		var lines:=intro.cast.lines
		intro.tick(lines[0].cue-1)
		intro.tick()
		check(voice.speaker==lines[0].seat and voice.playing,"first speaker starts")
		intro.tick(Cast.D.BoutClock.ENTRANCE+1-intro.frame)
		check(not voice.playing and voice.speaker==-1 and voice.stream==null,"stale opening cannot follow its speaker into the echo")
		intro.tick(intro.duration)
		check(intro.armed and voice.clips.is_empty() and not voice.playing and voice.stream==null,"audio clean at the input barrier")
	# A restarted shot with no dialogue must drop a live previous take.
	setup(R.IDS.find("xuanyi"),R.IDS.find("qingya"),0)
	intro.start()
	var first:=intro.cast.lines[0]
	intro.tick(first.cue-1)
	intro.tick()
	check(voice.playing and voice.stream==voice.clips[0],"play the actual first take")
	setup(R.IDS.find("xuanling"),R.IDS.find("naruto"),0)
	intro.start()
	check(intro.cast.lines.is_empty() and voice.clips.is_empty() and voice.stream==null and not voice.playing,"silent openers cannot inherit a voice or a caption")


func run():
	root.get_node("VersionClient").checked=true
	root.get_node("NetRoom").block_auto=true
	root.get_node("MatchLog").recording_enabled=false
	root.add_child(intro)
	intro.finished.connect(func():locks.append(intro.frame))
	intro.unlocked.connect(func():cues.append(intro.frame))
	check(Text.ORDINARY.size()==9 and not Text.ORDINARY.has("naruto"),"nine authored speakers")
	check(Text.BONDS.size()==1 and Text.BONDS.sword.size()==2,"only sword pair has special dialogue")
	for a in R.COUNT:
		for b in R.COUNT:
			for left in 2:
				setup(a,b,left)
				for mask in [3,1,2]:verify_case(a,b,left,mask)
	check(cases==R.COUNT*R.COUNT*6,"every seat pairing and replacement")
	check(ordinary.size()==26 and special.size()==7 and directions.size()==2,"all 33 unique takes")
	check_audio()
	# The entire suite can enqueue starts and stops in one engine frame.
	# Allow the dummy audio mixer to release its references before shutdown.
	intro.speech.clear()
	await Teardown._drain(self,120)
	intro.free()
	board.free()
	await Teardown._drain(self,400)
	print("V2_DIALOGUE cases=",cases," ordinary=",ordinary.size()," special=",special.size()," directions=",directions.size()," checks=",checks," failures=",failures)
	quit(int(failures!=0))
