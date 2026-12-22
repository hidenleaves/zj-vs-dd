extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Poses = preload("res://scripts/characters/pose_factory.gd")
const Contacts = preload("res://scripts/combat/hit_resolution.gd")
const Wolf = preload("res://scripts/characters/xuanling/wolf.gd")

static func motion_for(p: Fighter):
	return Poses.create(p.kind, p.spirit)

var wolves:=[{},{}]
var poses := [null,null]
var players := [Fighter.new(160), Fighter.new(480)]
var freeze := 0
var tick := 0
var result := ""
var pending_result := ""
var ko_slow_clock := 0

# Only sealed versus matches enable this. Never read video position, rendering
# settings or local playback success from the deterministic simulation.
const FINISHER_TICKS := 162
const RIVER_TICKS := 120
# Local presentation only while network versions share the Qingya cut.
var river_enabled := false
var finisher_enabled := false
var finisher_left := 0
var finisher_side := -1
var impacts: Array = []
# Headless diagnostics only; normal games leave this disabled.
var matrix_audit := false
var matrix_pre: Array[Dictionary] = []
var cinematic := {}
var ultimate_event := 0
var ultimate_event_player := -1
var guard_held := [false,false]
var platforms: Array = []
var map_id := 0:
	set(value):
		if value == map_id:return
		map_id = value
		var width := preload("res://scripts/combat/stage_platforms.gd").width_for(value)
		for i in 2:
			players[i].right_wall = width - 32
			if tick == 0:
				players[i].x = width / 4 * (1 + 2*i)

const CINEMATIC_SLOW_FRAMES := 24
const CINEMATIC_SLOW_STEP := 3
const CINEMATIC_STOP_FRAMES := 18
# Fixed 60 Hz cut-in extensions. Never derive simulation time from an audio device.
const CAST_HOLD := {"zj":26, "naruto":65, "yanqiu":20, "xuanyi":24}
const Roster = preload("res://scripts/characters/roster.gd")
const KO_SLOW_STEP := 3

func _init() -> void:
	players[1].face = -1

const Relay=preload("res://scripts/combat/relay.gd")
var relay:Relay

func start_team(pair:Variant) -> bool:
	if relay!=null or tick!=0 or not Relay.valid_pair(pair,Relay.TEAM):
		return false
	relay=Relay.new(pair)
	for i in 2:
		var id:int=pair[i][0]
		players[i].select(Roster.KINDS[id],id==Roster.SPIRIT_SLOT)
		players[i].energy=0
		poses[i]=motion_for(players[i])
	return true


func advance(inputs:Array)->void:
	if finisher_left>0:
		finisher_left-=1
		if finisher_left==0:
			finisher_side=-1
		return
	if not relay:
		_step(inputs)
		return
	if result!="":return
	relay.elapsed+=1
	if relay.ready>0:
		relay.ready-=1
		if relay.ready==0:
			relay.timed=false
			relay.finish_move=0
		return
	var before:=tick
	var fighting:=pending_result==""
	_step(inputs)
	if fighting and tick!=before:relay.observe(self)
	if result!="":relay.settle(self)

func _step(inputs: Array) -> void:
	if result != "":
		return
	if pending_result != "":
		ko_slow_clock += 1
		if ko_slow_clock%KO_SLOW_STEP!=0:
			return
		inputs=[{},{}]
	# Buffer once per physical input. Only playable ticks consume guard edges and TTL.
	for i in 2:
		players[i].buffer(inputs[i])
	if not _clock_ready():
		return
	var prepared:Array=[]
	for i in 2:
		var guard_now:=bool(inputs[i].get("guard",false)) and not bool(inputs[i].get("skill",false))
		var prepared_input:Dictionary=inputs[i].duplicate()
		prepared_input.guard=guard_now
		prepared_input.guard_pressed=guard_now and not guard_held[i]
		guard_held[i]=guard_now
		prepared.append(prepared_input)
	inputs=prepared
	tick += 1
	impacts.clear()
	if matrix_audit:
		matrix_pre.clear()
	var side := 1 if players[0].x <= players[1].x else -1
	var was_dashing := [
		players[0].state==Fighter.State.DASH or players[0].dash>0,
		players[1].state==Fighter.State.DASH or players[1].dash>0,
	]
	for i in 2:
		players[i].aim_x = players[1-i].x
		players[i].aim_y = players[1-i].y
		if players[i].kind == 5:
			# Project the target onto the nearest floor below their feet.
			var target: Fighter = players[1-i]
			players[i].aim_y = target.support_y if target.grounded else 0
			for ledge: Dictionary in platforms:
				if target.x > ledge.x_from and target.x < ledge.x_to and ledge.y >= target.y:
					players[i].aim_y = mini(players[i].aim_y, int(ledge.y))
	for i in 2:
		var fighter: Fighter = players[i]
		fighter.raised_casts = not platforms.is_empty() and (map_id > 0 or platforms[0].get("kind","") == "skywalk")
		var during_block := fighter.state == Fighter.State.BLOCK
		fighter.advance(inputs[i],side if i == 0 else -side,platforms)
		if fighter.parry_until >= 0:
			if tick > fighter.parry_until or not fighter.grounded or fighter.state == Fighter.State.DASH:
				fighter.clear_parry()
			elif not inputs[i].guard:
				fighter.re_guard_until = -1
			elif during_block and inputs[i].guard_pressed:
				# A fresh tap can parry a rapid follow-up during perfect block recovery.
				fighter.re_guard_until = tick + Fighter.PERFECT_GUARD_FRAMES - 1
	# Exchanges can cross the opponent without a dash.
	for p in players:
		if p.kind == 3 and p.state == Fighter.State.ATTACK and p.move == 8 and p.age == 1 and not p.ink.is_empty() and p.ink.swapped:
			side = 1 if players[0].x <= players[1].x else -1
			break
	var left: Fighter = players[0 if side == 1 else 1]
	var right: Fighter = players[1 if side == 1 else 0]
	if right.x-left.x > Fighter.PARRY_RANGE:
		left.clear_parry()
		right.clear_parry()
	var dash_phase: bool = was_dashing[0] or was_dashing[1]
	if not dash_phase and absi(left.y-right.y) < 52 and right.x-left.x < 40:
		left.x = clampi(floori((left.x+right.x)*0.5)-20,32,left.right_wall-40)
		right.x = left.x+40
	for i in 2:
		var caster: Fighter = players[i]
		if caster.kind == 4 and caster.state == Fighter.State.ATTACK and caster.move == 4:
			Fighter.Moves.RULES.xuanyi.track_fan(caster,players[1-i],platforms)
		if players[i].spirit or players[i].kind!=0:
			if poses[i]==null: poses[i]=motion_for(players[i])
			poses[i].advance(players[i])
		else:
			poses[i]=null
	if pending_result != "":
		_settle_ko()
		return
	Wolf.spawn(self)
	Contacts.resolve(self)
	for i in 2:
		if not wolves[i].is_empty():
			Wolf.advance(self, i)
	if not players[0].health or not players[1].health:
		cinematic = {}
		wolves = [{},{}]
		for p in players:
			p.ink.clear()
			p.fan.clear()
			p.command = 0
			p.ttl = 0
		pending_result = "DRAW" if players[0].health == players[1].health else ("P1 WINS" if players[0].health else "P2 WINS")
		ko_slow_clock = 0
		if _start_finisher():return
		_settle_ko()
		return
	_update_ultimate_event()
	if early_films:_anticipate_film()

func _start_finisher() -> bool:
	if filmed_event==ultimate_event:return false
	if not (finisher_enabled or river_enabled) or pending_result=="DRAW":return false
	# This is the actual damaging hit, before the KO pose/score/relay can
	# appear. A projected five-hit total is not a promise of five contacts.
	for impact in impacts:
		var side:int=impact.source
		if impact.move!=5 or impact.blocked or impact.get("actual_damage",0)<=0:continue
		var caster:=Roster.character_id(players[side].kind,players[side].spirit)
		if not ((caster=="qingya" and finisher_enabled) or (caster=="yanqiu" and river_enabled)):continue
		if players[1-side].health>0 or players[side].health<=0:continue
		finisher_side=side
		finisher_left=RIVER_TICKS if caster=="yanqiu" else FINISHER_TICKS
		return true
	return false


func _clock_ready() -> bool:
	if not cinematic.is_empty():
		if cinematic.phase==&"slow":
			cinematic.age+=1
			if cinematic.age>=cinematic.total:
				_begin_time_stop()
				return false
			if cinematic.age%CINEMATIC_SLOW_STEP!=0:
				return false
		else:
			cinematic.age+=1
			var caster:Fighter=players[int(cinematic.player)]
			var progress:=clampf(float(cinematic.age)/cinematic.total,0.0,1.0)
			caster.age=clampi(
				int(cinematic.start_age)+roundi((int(cinematic.release)-int(cinematic.start_age))*progress),
				int(cinematic.start_age),
				int(cinematic.release)
			)
			freeze=maxi(0,freeze-1)
			if cinematic.age>=cinematic.total:
				cinematic={}
				freeze=0
			return false
	if freeze > 0:
		freeze -= 1
		return false
	return true

func _settle_ko() -> void:
	for p in players:
		if p.health == 0 and p.state != Fighter.State.DOWN:
			return
	result = pending_result
	pending_result = ""
	ko_slow_clock = 0

func _update_ultimate_event() -> void:
	if not cinematic.is_empty():
		var caster: Fighter = players[cinematic.player]
		if caster.state != Fighter.State.ATTACK or caster.move != 5:
			cinematic = {}
	var starters: Array[int] = []
	for i in 2:
		var p: Fighter = players[i]
		if p.state == Fighter.State.ATTACK and p.move == 5 and p.age == 1:
			starters.append(i)
	if starters.is_empty():
		return
	ultimate_event += 1
	# Never advance just one fighter in a simultaneous cast.
	ultimate_event_player = starters[0] if starters.size() == 1 else -1
	if ultimate_event_player < 0 or not cinematic.is_empty():
		return
	var i := ultimate_event_player
	var p: Fighter = players[i]
	var spec:Dictionary=p.moves[p.move]
	if not bool(spec.get("cinematic",false)):
		return
	cinematic={
		player=i,
		phase=&"slow",
		age=0,
		total=CINEMATIC_SLOW_FRAMES,
		start_age=p.age,
		release=maxi(p.age+1,int(spec.start)),
	}

func _begin_time_stop() -> void:
	var caster:Fighter=players[int(cinematic.player)]
	var duration := CINEMATIC_STOP_FRAMES + int(CAST_HOLD.get(Roster.character_id(caster.kind,caster.spirit), 0))
	cinematic.phase=&"stop"
	cinematic.age=0
	cinematic.total=duration
	cinematic.start_age=caster.age
	cinematic.release=maxi(caster.age,int(caster.moves[caster.move].start))
	freeze=maxi(freeze,duration)

# Forecast only while both fighters are committed. Never assume neutral input
# after the defender gets a playable frame, even if a neutral replay would KO.
var early_films:=false
var filmed_event:=-1

static func _copy_motion(source:Object,target:Object)->void:
	for field in source.get_property_list():
		if not (field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):continue
		var value=source.get(field.name)
		if value is Array or value is Dictionary:
			value=value.duplicate(true)
		elif value is AtlasTexture:
			value=value.duplicate()
		elif value is Object:
			continue
		target.set(field.name,value)

func _forced_ko(side:int)->bool:
	var defender:Fighter=players[1-side]
	var caster:Fighter=players[side]
	if defender.state!=Fighter.State.STUN or defender.lock<=1 or defender.fallen:return false
	if caster.state!=Fighter.State.ATTACK or caster.move!=5:return false
	var spec:Dictionary=caster.moves[5]
	if defender.health>spec.damage*(spec.get("hits",1)-caster.hits):return false
	for i in 2:
		if not wolves[i].is_empty() or not players[i].ink.is_empty() or not players[i].fan.is_empty():return false
	var probe=get_script().new()
	probe.map_id=map_id
	probe.platforms=platforms.duplicate(true)
	probe.tick=tick
	probe.cinematic=cinematic.duplicate(true)
	probe.freeze=freeze
	probe.guard_held=guard_held.duplicate()
	for i in 2:
		_copy_motion(players[i],probe.players[i])
		if poses[i]!=null:
			probe.poses[i]=motion_for(players[i])
			_copy_motion(poses[i],probe.poses[i])
	var a:Fighter=probe.players[side]
	var b:Fighter=probe.players[1-side]
	for frame in 240:
		if b.state!=Fighter.State.STUN or b.lock<=1 or a.state!=Fighter.State.ATTACK or a.move!=5:return false
		if relay and probe.tick-tick+1>=relay.remaining:return false
		probe.advance([{},{}])
		if b.health<=0:
			return a.health>0 and probe.impacts.size()==1 and probe.impacts[0].source==side and probe.impacts[0].move==5 and not probe.impacts[0].blocked
	return false

func _anticipate_film()->void:
	if filmed_event==ultimate_event or ultimate_event_player<0:return
	var side:=ultimate_event_player
	var caster:Fighter=players[side]
	if caster.move!=5 or caster.state!=Fighter.State.ATTACK:return
	if caster.age!=1 and not (impacts.size()==1 and impacts[0].source==side and impacts[0].move==5 and not impacts[0].blocked):return
	var id:=Roster.character_id(caster.kind,caster.spirit)
	if not ((id=="qingya" and finisher_enabled) or (id=="yanqiu" and river_enabled)):return
	if not _forced_ko(side):return
	filmed_event=ultimate_event
	finisher_side=side
	finisher_left=RIVER_TICKS if id=="yanqiu" else FINISHER_TICKS
