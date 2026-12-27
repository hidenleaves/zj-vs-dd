extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Poses = preload("res://scripts/characters/pose_factory.gd")
const Contacts = preload("res://scripts/combat/hit_resolution.gd")
const BoutClock = preload("res://scripts/combat/bout_clock.gd")
const Defense = preload("res://scripts/combat/defense.gd")
const Wolf = preload("res://scripts/characters/xuanling/wolf.gd")

static func motion_for(p: Fighter):
	return Poses.create(p.kind, p.spirit)

var wolves:=[{},{}]
var poses := [null,null]
var players := [Fighter.new(160), Fighter.new(480)]
var freeze := 0
var tick := 0
var clock := BoutClock.new()
var standard_rules := true
const Series=preload("res://scripts/combat/match_series.gd")
var series:=[]

func series_after()->Array:
	return Series.after(series,result)

func series_complete()->bool:
	return result!="" and (series.is_empty() or Series.won(series_after()))

var result := ""
var pending_result := ""
var ko_slow_clock := 0
# result records the decided game. The next game is unavailable until every
# committed curtain tick has elapsed. A double retirement has no victor pose.
var victory_left:=0

func settled()->bool:
	return result!="" and victory_left==0

func winner()->int:
	return 0 if result=="P1 WINS" else 1 if result=="P2 WINS" else -1

func curtain_duration()->int:
	return BoutClock.VICTORY if winner()>=0 else BoutClock.DRAW_HOLD

# Only sealed versus matches enable this. Never read video position, rendering
# settings or local playback success from the deterministic simulation.
const FINISHER_TICKS := 162
const RIVER_TICKS := 120
const VOICE_END_TICKS := {"qingya":99,"yanqiu":104}
# Elapsed simulation callbacks since cast, including hit stop. No device clocks.
var cast_age:=0
var finisher_lead:=0
var river_enabled := false
var finisher_enabled := false
var card_finishers := false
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
var guard_steps_enabled := false
var guard_step_side := -1 # Presentation event for this playable tick only.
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
	clock.start()
	relay=Relay.new(pair, clock)
	for i in 2:
		var id:int=pair[i][0]
		players[i].select(Roster.KINDS[id],id==Roster.SPIRIT_SLOT)
		players[i].energy=0
		poses[i]=motion_for(players[i])
	return true


func card_stop() -> bool:
	if not card_finishers or finisher_left<=0 or finisher_side<0:return false
	var caster=players[finisher_side]
	return Roster.CARD_TICKS.has(Roster.character_id(caster.kind,caster.spirit))

func closing_ultimate() -> bool:
	return players[0].ko_held or players[1].ko_held

func advance(inputs:Array)->void:
	# Every versus presentation consumes the same commits, even on a headless host.
	if result!="":
		if victory_left>0:victory_left-=1
		return
	if finisher_left>0:
		finisher_left-=1
		if finisher_left==0:
			finisher_side=-1
		return
	if ultimate_event>0:cast_age=mini(120,cast_age+1)
	if relay and relay.ready>0:
		relay.ready-=1
		if relay.ready==0:
			relay.timed=false
			relay.finish_move=0
		return
	var before:=tick
	var fighting:=pending_result==""
	var follow_through:=closing_ultimate()
	_step(inputs)
	if fighting and tick!=before:
		if not follow_through:clock.consume(self)
		if relay:relay.observe(self,follow_through)
	_anticipate_film()
	if relay and result!="":relay.settle(self)
	if result!="" and standard_rules and clock.enabled:
		victory_left=curtain_duration()

func _step(inputs: Array) -> void:
	if result != "":
		return
	var closing := closing_ultimate()
	if closing:
		inputs=[{},{}]
	if pending_result != "":
		ko_slow_clock += 1
		if ko_slow_clock%KO_SLOW_STEP!=0:
			return
		inputs=[{},{}]
	# Buffer once per physical input. Only playable ticks consume guard edges and TTL.
	for i in 2:
		if closing or pending_result!="":
			players[i].command=0
			players[i].ttl=0
			continue
		Fighter.Cancel.observe(players[i],inputs[i],standard_rules)
		players[i].buffer(inputs[i])
		if standard_rules:Defense.sample(self,i,inputs[i])
		if guard_steps_enabled and pending_result == "" and inputs[i].get("burst",false):
			players[i].buffer_guard_step(inputs[i], tick)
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
	guard_step_side = -1
	impacts.clear()
	if matrix_audit:
		matrix_pre.clear()
	var side := 1 if players[0].x <= players[1].x else -1
	if standard_rules:Defense.commit(self,inputs)
	var faces:=[players[0].face,players[1].face]
	var guarding:=[players[0].state in [Fighter.State.GUARD,Fighter.State.BLOCK],
		players[1].state in [Fighter.State.GUARD,Fighter.State.BLOCK]]
	var was_dashing := [
		players[0].state==Fighter.State.DASH or players[0].dash>0,
		players[1].state==Fighter.State.DASH or players[1].dash>0,
	]
	for i in 2:
		players[i].aim_x = players[1-i].x
		players[i].aim_y = players[1-i].y
		if players[i].kind in [5,8]:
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
		var stepping := guard_steps_enabled and during_block and fighter.consume_guard_step(inputs[i], tick)
		fighter.advance(inputs[i],side if i == 0 else -side,platforms)
		if fighter.state not in [Fighter.State.STUN,Fighter.State.DOWN,Fighter.State.RISE]:
			fighter.control_history.clear()
		if stepping and fighter.state == Fighter.State.DASH:
			guard_step_side = i
		if fighter.parry_until >= 0:
			if tick > fighter.parry_until or not fighter.grounded or fighter.state == Fighter.State.DASH:
				fighter.clear_parry()
			elif not inputs[i].guard:
				fighter.re_guard_until = -1
			elif during_block and inputs[i].guard_pressed:
				# A fresh tap can parry a rapid follow-up during perfect block recovery.
				fighter.re_guard_until = tick + fighter.perfect_guard_frames() - 1
	# Exchanges can cross the opponent without a dash.
	for p in players:
		if p.kind==7 and p.state==Fighter.State.ATTACK and p.move==7 and p.umbrella.phase==2:
			side = 1 if players[0].x <= players[1].x else -1
			break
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
	# Sample both poses only after all umbrella lifts and side changes.
	for i in 2:
		var owner: Fighter = players[i]
		if owner.kind==7 and owner.state==Fighter.State.ATTACK and owner.move in [4,5]:
			Fighter.Moves.RULES.shenbaiye.choreograph(owner,players[1-i])
	for i in 2:
		var caster: Fighter = players[i]
		if caster.kind == 6 and caster.state == Fighter.State.ATTACK:
			Fighter.Moves.RULES.yanchi.choreograph(caster,players[1-i])
		if caster.kind == 4 and caster.state == Fighter.State.ATTACK and caster.move == 4:
			Fighter.Moves.RULES.xuanyi.track_fan(caster,players[1-i],platforms)
	for i in 2:
		if standard_rules:Defense.after_motion(players[i],players[1-i],inputs[i],faces[i],guarding[i])
		if players[i].spirit or players[i].kind!=0:
			if poses[i]==null: poses[i]=motion_for(players[i])
			poses[i].advance(players[i])
		else:
			poses[i]=null
	if pending_result != "":
		for p in players:
			if p.works:
				p.works.cues.clear()
				p.works.bird.burst=maxi(0,p.works.bird.burst-1)
		_settle_ko()
		return
	for i in 2:
		if players[i].works:players[i].works.prepare(self,i)
	Wolf.spawn(self)
	Contacts.resolve(self)
	for p in players:
		if p.works:p.works.commit(self)
	if players[0].works and players[1].works:
		for p in players:p.works.resolve_pending(self)
	for i in 2:
		if not wolves[i].is_empty():
			Wolf.advance(self, i)
	if not players[0].health or not players[1].health:
		if not closing:
			cinematic = {}
			wolves = [{},{}]
			for p in players:
				p.ink.clear()
				p.fan.clear()
				p.command = 0
				p.ttl = 0
		# All contacts (including a simultaneous trade) are committed now.
		# Reserve the film on the real lethal hit, then resume the same attack.
		for i in 2:
			var victim: Fighter = players[i]
			if not victim.ko_held:continue
			var attacker: Fighter = players[1-i]
			if attacker.health>0 and attacker.state==Fighter.State.ATTACK and attacker.move==5:
				if not closing:_start_finisher()
				return
			victim._enter_ko()
			if poses[i]!=null:poses[i].advance(victim)
		pending_result = "DRAW" if players[0].health == players[1].health else ("P1 WINS" if players[0].health else "P2 WINS")
		ko_slow_clock = 0
		if not closing and _start_finisher():return
		_settle_ko()
		return
	_update_ultimate_event()

func lethal_finisher() -> int:
	if filmed_event==ultimate_event:return -1
	if not (finisher_enabled or river_enabled or card_finishers) or pending_result=="DRAW":return -1
	# This is the actual damaging hit, before the KO pose/score/relay can
	# appear. A projected five-hit total is not a promise of five contacts.
	for impact in impacts:
		var side:int=impact.source
		if side not in [0,1] or impact.move!=5 or impact.get("perfect",false) or impact.get("actual_damage",0)<=0:continue
		if not impact.get("lethal",false):continue
		var caster:=Roster.character_id(players[side].kind,players[side].spirit)
		if not ((caster=="qingya" and finisher_enabled) or (caster=="yanqiu" and river_enabled)
				or (card_finishers and Roster.CARD_TICKS.has(caster))):continue
		if players[1-side].health>0 or players[side].health<=0:continue
		return side
	return -1

func _start_finisher() -> bool:
	var side:=lethal_finisher()
	if side<0:return false
	_reserve_film(side)
	return true

func _reserve_film(side:int) -> void:
	var id:=Roster.character_id(players[side].kind,players[side].spirit)
	filmed_event=ultimate_event
	# Preserve the full KO even when a single hit kills before the last word.
	finisher_lead=0
	if ultimate_event_player==side:
		finisher_lead=maxi(0,int(VOICE_END_TICKS.get(id,0))-cast_age)
	finisher_side=side
	finisher_left=finisher_lead+int(Roster.CARD_TICKS.get(id,RIVER_TICKS if id=="yanqiu" else FINISHER_TICKS))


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
			# A form change holds the blade at the draw. It has no attack
			# startup to fast-forward and must not spend a playable guard tick.
			if not cinematic.has("awakening"):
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

# An awakening shares the presentation clock, never an ultimate's ID,
# kill forecast, finisher reservation or attack age. A mirror uses one clock.
func awakening_mask() -> int:
	return int(cinematic.get("awakening",0))

func _try_awakening() -> void:
	const Rules = Fighter.Moves.RULES.shenbaiye
	var mask:=0
	for i in 2:
		var p:Fighter=players[i]
		if p.kind==7 and p.umbrella.phase==Rules.Phase.AWAKENING and p.umbrella.shift==Rules.DRAW_CUE:
			mask |= 1 << i
	if mask==0:return
	if cinematic.is_empty():
		cinematic={player=0 if mask&1 else 1,phase=&"slow",age=0,total=CINEMATIC_SLOW_FRAMES,awakening=mask}
	elif cinematic.has("awakening"):
		# Two close draws never queue a second stop or steal the first camera.
		cinematic.awakening=int(cinematic.awakening)|mask

func _update_ultimate_event() -> void:
	if not cinematic.is_empty() and not cinematic.has("awakening"):
		var caster: Fighter = players[cinematic.player]
		if caster.state != Fighter.State.ATTACK or caster.move != 5:
			cinematic = {}
	var starters: Array[int] = []
	for i in 2:
		var p: Fighter = players[i]
		if p.state == Fighter.State.ATTACK and p.move == 5 and p.age == 1:
			starters.append(i)
	if starters.is_empty():
		_try_awakening()
		return
	# An attacking ultimate owns its full startup even during a draw.
	if cinematic.has("awakening"):cinematic={}
	ultimate_event += 1
	cast_age=0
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
	if not cinematic.has("awakening"):
		cinematic.start_age=caster.age
		cinematic.release=maxi(caster.age,int(caster.moves[caster.move].start))
	freeze=maxi(freeze,duration)

# Forecast only while both fighters are committed. Never assume neutral input
# after the defender gets a playable frame, even if a neutral replay would KO.
var filmed_event:=-1

# Read-only observer owned by the arena. Never allocate one in simulation
# copies, include it in a replay digest, or use its result to change combat.
class KillForecast:
	enum Status { IDLE, INSUFFICIENT, POSSIBLE, GUARANTEED, LETHAL_HIT }
	var status := Status.IDLE
	var event := -1
	var side := -1
	var hp := 0
	var remaining_hits := 0
	var max_damage := 0
	var guarding := false
	var _tested_lock := false

	func clear() -> void:
		status = Status.IDLE
		event = -1
		side = -1
		hp = 0
		remaining_hits = 0
		max_damage = 0
		guarding = false
		_tested_lock = false

	func update(d, proven_event := -1) -> void:
		var owner: int = d.ultimate_event_player
		if owner < 0 or d.result != "" or (d.relay and d.relay.ready > 0):
			if event >= 0: clear()
			return
		if event != d.ultimate_event or side != owner:
			clear()
			event = d.ultimate_event
			side = owner
		var attacker: Fighter = d.players[side]
		var target: Fighter = d.players[1-side]
		if d.pending_result != "" or d.closing_ultimate():
			if status == Status.LETHAL_HIT: return
			for hit in d.impacts:
				if hit.source == side and hit.move == 5 and hit.get("actual_damage",0) > 0 and target.health == 0 and attacker.health > 0:
					status = Status.LETHAL_HIT
					hp = 0
					remaining_hits = 0
					max_damage = 0
					guarding = hit.blocked
					return
			clear()
			return
		if attacker.state != Fighter.State.ATTACK or attacker.move != 5:
			clear()
			return
		hp = target.health
		guarding = target.state in [Fighter.State.GUARD,Fighter.State.BLOCK]
		var spec: Dictionary = attacker.moves[5]
		var gap := maxi(1, int(spec.get("interval",1)))
		var earliest := maxi(attacker.age + 1, int(spec.start))
		if attacker.hits > 0: earliest = maxi(earliest, attacker.last_hit + gap)
		var end_age := int(spec.start) + int(spec.active) - 1
		# The cast animation can advance attack age without spending relay time.
		if d.clock.enabled and d.cinematic.is_empty():
			end_age = mini(end_age, attacker.age + d.clock.remaining)
		var slots := 0 if earliest > end_age else 1 + floori(float(end_age-earliest)/gap)
		remaining_hits = clampi(int(spec.get("hits",1))-attacker.hits,0,slots)
		max_damage = remaining_hits * int(spec.damage)
		if max_damage < hp:
			status = Status.INSUFFICIENT
			_tested_lock = false
			return
		# A damage budget alone never certifies a KO. Only a forced line
		# through the actual hitboxes can do that, even on a single hit.
		if not d.can_project_combo(side):
			status = Status.POSSIBLE
			_tested_lock = false
			return
		for i in 2:
			if not d.wolves[i].is_empty() or not d.players[i].ink.is_empty() or not d.players[i].fan.is_empty():
				status = Status.POSSIBLE
				_tested_lock = false
				return
		if proven_event == event or status == Status.GUARANTEED:
			status = Status.GUARANTEED
			return
		status = Status.POSSIBLE
		if not _tested_lock or not d.impacts.is_empty():
			_tested_lock = true
			if d.proof_tick == d.tick and d.proof_side == side:
				if d.proof_success: status = Status.GUARANTEED
			elif d._forced_ko(side): status = Status.GUARANTEED

# Share a same-tick result with the observer, including a failed projection.
# The existing film decision always computes its own proof.
var proof_tick := -1
var proof_side := -1
var proof_success := false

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

func can_project_combo(side:int)->bool:
	var defender:Fighter=players[1-side]
	var caster:Fighter=players[side]
	if Defense.eligible(self,1-side):return false
	if defender.health<=0:return false
	if defender.state!=Fighter.State.STUN or defender.lock<=1:return false
	# ZJ marks a knockdown on the first piston hit. The target is still
	# standing in hitstun until lock expires. Only the probe can prove hit two.
	return not defender.fallen or (caster.confirmed and caster.hits>0 and defender.grounded and not defender.juggled)

func _forced_ko(side:int)->bool:
	var defender:Fighter=players[1-side]
	var caster:Fighter=players[side]
	if defender.works or caster.works:return false # autonomous hits cannot be forecast with a shallow copy
	if not can_project_combo(side):return false
	if caster.state!=Fighter.State.ATTACK or caster.move!=5:return false
	var spec:Dictionary=caster.moves[5]
	if defender.health>spec.damage*(spec.get("hits",1)-caster.hits):return false
	for i in 2:
		if not wolves[i].is_empty() or not players[i].ink.is_empty() or not players[i].fan.is_empty():return false
	var probe=get_script().new()
	probe.map_id=map_id
	probe.standard_rules=standard_rules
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
		if clock.enabled and probe.tick-tick+1>clock.remaining:return false
		probe.advance([{},{}])
		if b.health<=0:
			return a.health>0 and probe.impacts.size()==1 and probe.impacts[0].source==side and probe.impacts[0].move==5 and not probe.impacts[0].blocked
	return false

# Presentation can also ask for a prediction on a network client. This
# query must never reserve frames or alter the committed match digest.
func confirmed_finisher() -> int:
	if ultimate_event_player<0 or pending_result!="" or result!="":return -1
	var side:=ultimate_event_player
	var caster:Fighter=players[side]
	if caster.move!=5 or caster.state!=Fighter.State.ATTACK:return -1
	if caster.age!=1 and not (impacts.size()==1 and impacts[0].source==side and impacts[0].move==5 and not impacts[0].blocked):return -1
	var id:=Roster.character_id(caster.kind,caster.spirit)
	if not ((id=="qingya" and finisher_enabled) or (id=="yanqiu" and river_enabled)):return -1
	proof_tick = tick
	proof_side = side
	proof_success = _forced_ko(side)
	return side if proof_success else -1

func _anticipate_film()->void:
	# The client may preload a predicted clip earlier. Reserve a shared window
	# only after real contact and a fresh hitbox proof at the spoken cue.
	if not (finisher_enabled or river_enabled) or filmed_event==ultimate_event:return
	var side:=ultimate_event_player
	if side<0 or result!="" or pending_result!="" or finisher_left>0:return
	var caster:Fighter=players[side]
	if not caster.confirmed or caster.move!=5 or caster.state!=Fighter.State.ATTACK:return
	var id:=Roster.character_id(caster.kind,caster.spirit)
	if cast_age!=VOICE_END_TICKS.get(id,-1):return
	if not ((id=="qingya" and finisher_enabled) or (id=="yanqiu" and river_enabled)):return
	if _forced_ko(side):_reserve_film(side)
