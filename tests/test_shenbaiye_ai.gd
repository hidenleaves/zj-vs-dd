extends SceneTree
## Default is a two-seat smoke pass. Use -- --pairs=2 for repeated map samples.
## All matches start from MatchConfig. No hand-edited HP, meter, hit or stance.
const AI = preload("res://scripts/combat/ai_controller.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
const Wire = preload("res://scripts/net/protocol.gd")
const State = Duel.Fighter.State
const Rules = AI.Umbrella.Rules
const NORMAL := 1
const TIME_LIMIT := 7200
var failures := 0
var matches := 0
var max_night_damage := 0
var seat_wins := [0,0]
var totals := {wins=0,losses=0,draws=0,timeout=0,awakenings=0,awakened_bouts=0,first_tick=0,
	guards=0,perfect=0,flowers=0,night_damage=0,sixes=0,night_skills=0,slashes=0,endings=0,attacks=0,misses=0}

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var slot := Match.Roster.IDS.find("shenbaiye")
	if slot < 0:
		printerr("Missing Shen Baiye in the roster")
		quit(1)
		return
	var pairs := 1
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--pairs="):
			pairs = clampi(int(argument.trim_prefix("--pairs=")), 1, 10)
	print("SHEN_AI_START level=",AI.profile_for(NORMAL)," pairs=",pairs)
	if not Duel.Poses.warm([slot]):
		printerr("Missing Shen Baiye pose sampler or neutral atlas")
		quit(1)
		return
	check(policy_cases(slot) == true, "stance and observation policy")
	check(local_room_parity(slot) == true, "room and local AI produce equal inputs and duel state")
	for opponent in Match.Roster.COUNT:
		if opponent == slot: continue
		for i in pairs:
			for side in 2:
				var seed_value := 751703 + 97*opponent + 23*i
				var arena := (opponent+i) % Wire.MAP_COUNT
				check(bout(slot,opponent,side,arena,seed_value)==true, "bout %d %d %d" % [opponent,side,i])
	check(matches==(Match.Roster.COUNT-1)*2*pairs,"all seats and opponents")
	check(totals.timeout == 0, "simulation reaches a verdict in every bout")
	check(totals.awakened_bouts > 0 and totals.sixes > 0, "natural awakening and night sixth attack")
	print("SHEN_AI_SEATS wins=",seat_wins," per_side=",matches/2)
	print("SHEN_AI_TOTAL bouts=",matches," max_damage_one_night=",max_night_damage," ",JSON.stringify(totals)," failures=",failures)
	quit(int(failures != 0))

func policy_cases(slot: int) -> bool:
	var d := Duel.new()
	if not Match.apply(d,Match.create(1,[[slot],[0]],0,1)):return false
	var brain := AI.new(0,NORMAL,661)
	check(brain.profile().name == "普通" and brain.profile().reaction==18,"standard normal profile")
	for frame in 18:
		check(brain.fight_input(d).is_empty(),"normal reaction warm-up")
		d.advance([{},{}])
	var observation := brain._capture(d)
	var me: Dictionary = observation.self
	var speaker: Dictionary = observation.opponent
	check(me.units==0 and me.phase==0 and brain._role_strategy(me).id=="shenbaiye","white guard start")
	# Synthetic *observations* only. These cases do not enter the bout metrics.
	observation.gap=44
	me.units=100
	me.health=22
	check(brain._choose_action(observation, d.tick)==&"skill","spend white points under pressure")
	for transition in [1,3]:
		me.phase=transition
		check(brain._choose_action(observation, d.tick)==&"wait","no action while drawing or sheathing")
	me.phase=2
	me.units=Rules.CAP
	me.can_finish=true
	me.ticks=42
	me.ultimate_reach=d.players[0].right_wall+32
	check(brain._choose_action(observation, d.tick)==&"ultimate","draw before night expires")
	me.can_finish=false
	check(brain._choose_action(observation, d.tick)==&"attack","continue attacking after the only draw")
	me.ticks=0
	check(brain._choose_action(observation, d.tick)==&"wait","no attack on expired night")
	me.move=2
	me.ticks=Rules.NIGHT_TICKS
	check(AI.Umbrella.followup(me)=={"attack":true},"open with a long string")
	me.ticks=Rules.NIGHT_TICKS / 2
	check(AI.Umbrella.followup(me)=={"skill":true},"link the skill in the second half")
	me.move=0
	me.ticks=Rules.NIGHT_TICKS
	me.can_finish=true
	speaker.health=Rules.FINISH_DAMAGE+1
	check(brain._choose_action(observation, d.tick)==&"attack","reserve the draw above lethal health")
	speaker.health=Rules.FINISH_DAMAGE
	check(brain._choose_action(observation, d.tick)==&"ultimate","secure a close finish")
	me.can_finish=false
	check(brain._choose_action(observation, d.tick)==&"attack","no second draw on a low-health rival")
	me.can_finish=true
	speaker.state=State.DOWN
	check(brain._choose_action(observation, d.tick)==&"wait","save the draw while target is down")
	speaker.state=State.STUN
	me.move=4
	me.confirmed=true
	check(brain._choose_action(observation, d.tick)==&"wait","allow previous shadow launch to settle")
	me.phase=0
	speaker.state=State.FREE
	speaker.health=100
	me.health=100
	observation.gap=190
	for i in 20:
		check(brain._choose_action(observation, d.tick) not in [&"ranged",&"ultimate"],"no white projectile or manual awakening")
	return true

func local_room_parity(slot: int) -> bool:
	var room:=Duel.new()
	var local:=Duel.new()
	var config:=Match.create(1,[[slot],[0]],0,1)
	if not Match.apply(room,config) or not Match.apply(local,config):return false
	var bots:=[AI.new(0,NORMAL,2207),AI.new(1,NORMAL,2211)]
	var peers:=[AI.new(0,NORMAL,2207),AI.new(1,NORMAL,2211)]
	for frame in 900:
		var direct:=[{},{}]
		var packet:=[0,0]
		for i in 2:
			if not local.finisher_left:
				direct[i]=bots[i].fight_input(local)
			packet[i]=Wire.room_cpu_input(peers[i],room)
			if packet[i]!=Wire.pack_input(direct[i]):return false
		local.advance(direct)
		room.advance(Wire.unpack_pair(Wire.pack_pair(packet[0],packet[1])))
		if Wire.digest(room)!=Wire.digest(local):return false
		if room.result!="" or frame==899:
			print("SHEN_AI_PARITY frames=",frame+1," digest=",Wire.digest(room))
			return true
	return false

func bout(slot: int, opponent: int, side: int, arena: int, seed_value: int) -> bool:
	var d:=Duel.new()
	var teams:=[[slot],[opponent]]
	if side:teams.reverse()
	var config:=Match.create(1,teams,arena,1)
	if not Match.apply(d,config):return false
	var player: Duel.Fighter=d.players[side]
	var rival: Duel.Fighter=d.players[1-side]
	var ai:=AI.new(side,NORMAL,seed_value)
	var enemy:=AI.new(1-side,NORMAL,seed_value+1)
	var stats:={awakenings=0,first_tick=0,guards=0,perfect=0,flowers=0,night_damage=0,
		sixes=0,night_skills=0,slashes=0,endings=0,attacks=0,misses=0}
	var active:=false
	var touched:=false
	var night:=false
	var night_damage:=0
	var finish_used:=false
	var ticks:=0
	for frame in TIME_LIMIT:
		var old_tick:=d.tick
		var previous:int=player.umbrella.phase
		var controls:=[Wire.room_cpu_input(ai,d),Wire.room_cpu_input(enemy,d)]
		if side:controls.reverse()
		if not Wire.valid(controls[0]) or not Wire.valid(controls[1]):return false
		d.advance(Wire.unpack_pair(Wire.pack_pair(controls[0],controls[1])))
		ticks=frame+1
		if d.tick==old_tick:continue
		if previous!=2 and player.umbrella.phase==2:
			stats.awakenings+=1
			night_damage=0
			finish_used=false
			if not stats.first_tick:stats.first_tick=d.tick
		if player.umbrella.phase==Rules.Phase.YELAN and player.umbrella.units!=Rules.CAP:return false
		var starting:bool=player.state==State.ATTACK and player.age==1
		if active and (starting or player.state!=State.ATTACK):
			if not touched:stats.misses+=1
			active=false
		if starting:
			active=true
			touched=false
			stats.attacks+=1
			night=player.umbrella.phase==2
			if player.move==4:
				if night:stats.night_skills+=1
				else:stats.flowers+=1
			if player.move==8:
				if not night:return false
				stats.slashes+=1
			if player.move==5:
				if not night or finish_used:return false
				finish_used=true
				stats.endings+=1
		for impact in d.impacts:
			if impact.source==side:
				touched=true
				if night:
					night_damage+=int(impact.actual_damage)
					stats.night_damage+=int(impact.actual_damage)
					max_night_damage=maxi(max_night_damage,night_damage)
					if impact.move==11 and not impact.blocked:stats.sixes+=1
			elif impact.blocked:
				if impact.perfect:stats.perfect+=1
				else:stats.guards+=1
		if d.result!="":break
	var verdict:="wins" if d.result=="P%d WINS"%(side+1) else "draws" if d.result=="DRAW" else "timeout" if d.result=="" else "losses"
	matches+=1
	totals[verdict]+=1
	if verdict=="wins":seat_wins[side]+=1
	if stats.awakenings:totals.awakened_bouts+=1
	for key in stats:totals[key]+=stats[key]
	print("SHEN_AI ",Match.Roster.IDS[opponent]," P",side+1," map=",arena," seed=",seed_value,
		" frames=",ticks," ticks=",d.tick," ",verdict," hp=",player.health,"/",rival.health," ",JSON.stringify(stats))
	return true
