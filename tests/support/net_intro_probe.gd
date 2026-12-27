extends RefCounted
## Observe real committed frames on each endpoint. Neither input nor time is
## injected into the simulation. The held directions use the normal controls.
const Protocol=preload("res://scripts/net/protocol.gd")
const Roster=preload("res://scripts/characters/roster.gd")
var bond:=""
var silent_tail:=false
var gate:=-1
var first:=-1
var from_x:=[]
var moved:=false


func watch(suite,net,arena,expected:String)->int:
	var opening:=Protocol.countdown_for(net.sealed)
	var intro=arena.battle_intro
	bond=expected
	suite.check(Protocol.VERSION==42 and Protocol.DIRECT_VERSION==44,"bond protocol versions")
	suite.check(opening==(300 if bond.is_empty() else 420),"opening length for the selected pair")
	suite.check(intro.cast.bond==("sword" if bond=="sword" else "") and intro.duration==opening,"both tickets and cast agree")
	if bond.is_empty():return opening
	for i in 2:
		var p=arena.players[i]
		from_x.append(p.x)
		suite.check(Roster.slot_for(p.kind,p.spirit)==net.sealed.teams[i][0],"bond fighter loaded in the selected seat")
	var expected_takes:=["sword_open","sword_reply"] if bond=="sword" else ["open","reply"]
	suite.check(intro.cast.lines.size()==2 and intro.speech.clips.size()==2,"two greetings and no spoken echo")
	for j in mini(2,intro.cast.lines.size()):
		var line:Dictionary=intro.cast.lines[j]
		var stream:AudioStream=intro.speech.clips[j]
		suite.check(line.take==expected_takes[j] and stream!=null and stream.resource_path.ends_with("/%s/entry/%s.ogg"%[line.id,line.take]),"the take belongs to the correct speaker")
	intro.finished.connect(func():
		gate=net.frame
		suite.check(gate==opening and net.countdown==0 and intro.armed and intro.fight_age<0 and arena.duel.tick==0,"lock held through the full bond")
		for i in 2:suite.check(arena.players[i].x==from_x[i],"movement cannot start in the extra interval")
	,CONNECT_ONE_SHOT)
	intro.unlocked.connect(func():
		first=net.frame
		suite.check(first==opening+1 and intro.fight_age==0 and arena.duel.tick==0,"FIGHT on first playable bond commit")
	,CONNECT_ONE_SHOT)
	return opening


func observe(net,arena)->void:
	if bond.is_empty() or moved:return
	if net.countdown>0:
		var cast=arena.battle_intro.cast
		if net.frame>=380 and cast.line_index()==-1 and arena.battle_intro.speech.stream==null:
			silent_tail=true
		if net.countdown<=12:
			Input.action_press("p1_right" if net.seat==0 else "p1_left")
	elif arena.duel.tick==1:
		moved=arena.players[0].x>from_x[0] and arena.players[1].x<from_x[1]


func verify(suite,protocol:int)->void:
	if bond.is_empty():return
	suite.check(silent_tail,"no third line or stale speaker in the final shot")
	suite.check(gate==420 and first==421 and moved,"both held directions acted on the first playable tick")
	print("BOND_GATE protocol=%d bond=%s locked=%d fight=%d silent_tail=%s moved=%s"%[protocol,bond,gate,first,silent_tail,moved])
