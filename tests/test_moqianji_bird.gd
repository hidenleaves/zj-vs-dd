extends SceneTree
## Live versus inputs on each seat, compared with a second match reconstructed
## from the network ticket. Only the initial fixture touches fighter state.
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
const Net = preload("res://scripts/net/protocol.gd")
const State = Duel.Fighter.State
const BLAST := "青鸢 · 俯爆"

var checks := 0
var failures := 0
var side := 0
var d: Duel
var peer: Duel
var impact_tick := 0
var synced := true
var frozen_repair_frames := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL seat=", side, " tick=", d.tick if d else -1, " ", label)

func setup(gap := 155, companion := false, initial_cool := 0) -> void:
	var pair := [[9], [1]]
	if side: pair.reverse()
	var cfg := Match.create(1, pair, 0, 1)
	d = Duel.new()
	peer = Duel.new()
	check(Match.apply(d, cfg) and Match.apply(peer, Match.from_ticket(cfg.ticket)), "match ticket")
	for duel in [d, peer]:
		var p = duel.players[side]
		check(p.kind == 8, "slot 9 selects the mechanist")
		p.x = 320
		p.energy = 100
		duel.players[1 - side].x = 320 + (1 - 2 * side) * gap
		p.works.reset(p, side)
		if not companion: p.works.health = 0
		p.works.cool = initial_cool
	frozen_repair_frames = 0

func advance_pair(mine: Dictionary, foe: Dictionary) -> void:
	var input := [mine, foe]
	if side: input.reverse()
	var packet := Net.pack_pair(Net.pack_input(input[0]), Net.pack_input(input[1]))
	d.advance(input)
	peer.advance(Net.unpack_pair(packet))
	var a = d.players[side].works.bird
	var b = peer.players[side].works.bird
	if Net.digest(d) != Net.digest(peer) or [a.state,a.t,a.pos,a.target] != [b.state,b.t,b.pos,b.target]:
		if synced: check(false, "packed input parity")
		synced = false

func play(mine := {}, foe := {}) -> void:
	# Issue each edge on one playable tick. Deliberately tap attack inside
	# repair hitstop too, when the base fighter normally buffers commands.
	var before := d.tick
	var p = d.players[side]
	var bird = p.works.bird
	for i in 30:
		if d.freeze <= 0: break
		var repairing: bool = bird.state == bird.REPAIR
		var elapsed: int = bird.t
		advance_pair({attack=true} if repairing else {}, {})
		check(d.tick == before and bird.t == elapsed, "hitstop holds the clock")
		if repairing:
			frozen_repair_frames += 1
			check(p.command == 0 and p.ttl == 0, "no hitstop buffer")
	advance_pair(mine, foe)
	check(d.tick == before + 1, "one playable frame")

func orbit_and_recall() -> bool:
	setup(165, true)
	var w = d.players[side].works
	var bird = w.bird
	play()
	var start: Vector2i = bird.pos
	for i in 18: play()
	check(bird.state == bird.READY and bird.pos != start, "ready bird circles")
	play({guard=true, ranged=true})
	check(w.action == "召回" and w.recall_cd > 0 and bird.state == bird.READY, "recall chord")
	for i in 65: play()
	play({ranged=true})
	check(w.recall_cd == 0 and w.action != "召回", "plain ranged never recalls")
	check(bird.state == bird.DIVE, "plain ranged launches")
	return true

func response(mode: String) -> bool:
	setup()
	var p = d.players[side]
	var q = d.players[1 - side]
	var bird = p.works.bird
	var locked := Vector2i.ZERO
	var hits := []
	for frame in range(1, 86):
		var foe := {}
		match mode:
			"guard": foe = {guard=true}
			"parry": foe = {guard=frame >= impact_tick - 2}
			"dash": foe = {burst=frame == impact_tick - 1, axis=(1 - 2 * side) if frame >= impact_tick - 1 else 0}
			"walk": foe = {axis=1 - 2 * side}
		play({ranged=frame == 1}, foe)
		if frame == 1: check(p.state == State.ATTACK and p.move == 8, "move 8")
		if frame == 10:
			locked = bird.target
			check(bird.state == bird.DIVE and locked.x == q.x, "lock the current position at 10")
		if frame > 10 and bird.state == bird.DIVE:
			check(bird.target == locked, "fixed target after lock")
		if mode == "dash" and frame == impact_tick:
			check(q.state == State.DASH, "dashing through the blast")
		for e in d.impacts:
			if e.source != side: continue
			if mode == "hit": impact_tick = frame
			hits.append([e.move, e.get("tag",""), e.actual_damage, e.blocked, e.perfect])
			check(frame >= 34 and frame <= 50, "blast timing")
	var damage: int = {"hit":20, "guard":2}.get(mode, 0)
	if mode in ["dash", "walk"]:
		check(hits.is_empty(), mode + " escapes")
	else:
		check(hits == [[8, BLAST, damage, mode != "hit", mode == "parry"]], mode + " one blast " + str(hits))
	check(q.health == q.max_health - damage, mode + " health delta")
	check(bird.state == bird.BROKEN, mode + " consumes the bird")
	if mode == "hit":
		for i in 190: play()
		check(bird.state == bird.BROKEN, "no automatic repair")
	return true

func repair(under_attack: bool) -> bool:
	# Keep the companion alive for chord and autonomous AI checks. Disable it
	# in the other bout so it cannot intercept the opponent's punch.
	setup(48 if under_attack else 155, not under_attack, 0 if under_attack else 115)
	var p = d.players[side]
	var w = p.works
	var bird = w.bird
	for frame in range(1, 86):
		var foe := {guard=true}
		if under_attack and frame > 65: foe = {axis=2 * side - 1}
		play({ranged=frame == 1}, foe)
	check(bird.state == bird.BROKEN and p.state == State.FREE, "waiting for second press")
	if not under_attack:
		check(w.cool > 0 and w.operational(), "manual wind would otherwise be available")
		check(w.recall_cd == 0, "first launch did not recall")
	var punched := false
	var struck := false
	var taps := [{attack=true}, {guard=true}, {guard=true,attack=true}, {guard=true,ranged=true},
			{skill=true}, {skill=true,ultimate=true}, {ranged=true}, {}]
	for elapsed in range(1, 181):
		var mine: Dictionary = taps[(elapsed - 2) % taps.size()] if elapsed > 1 else {ranged=true}
		if elapsed == 180: mine = {attack=true}
		play(mine, {attack=under_attack and elapsed == 20})
		if elapsed < 180:
			check(bird.state == bird.REPAIR and bird.t == elapsed, "repair frame " + str(elapsed))
		check(p.state not in [State.GUARD,State.BLOCK] and p.guard_window == 0, "unguarded while repairing")
		check(p.state != State.ATTACK or p.move not in [1,2,3,4,5,6,7,10,11], "no offensive action or wind")
		check(p.command == 0 and p.ttl == 0 and w.order == 0, "no deferred inputs")
		check(w.recall_cd == 0 and w.wind_cd == 0 and w.action != "召回", "no manual orders")
		check(p.energy == 100, "no skill spending")
		for e in d.impacts:
			if e.source == side and e.get("tag","") == "悟巧 · 撼拳": punched = true
			if e.source != side and not e.blocked and e.actual_damage > 0: struck = true
	check(bird.state == bird.READY, "ready at end of frame 180")
	if under_attack:
		check(struck and p.health < p.max_health and frozen_repair_frames > 0, "hurt without interrupting repair")
		for i in 8:
			play()
			check(p.state == State.FREE and bird.state == bird.READY, "last repair input discarded")
	else:
		check(punched and frozen_repair_frames > 0, "companion fights during repair")
		play({ranged=true})
		check(p.state == State.ATTACK and p.move == 8 and bird.state == bird.DIVE, "relaunch on frame 181")
	return true

func moving_repair() -> void:
	setup(165)
	var p = d.players[side]
	var bird = p.works.bird
	play({ranged=true})
	for i in 65: play()
	check(bird.state==bird.BROKEN, "spent bird before moving repair")
	var dir:=1-2*side
	for elapsed in range(1,181):
		var axis:=0
		if elapsed<=20 or elapsed>=157:axis=-dir
		elif elapsed<=40:axis=dir
		var before:int=p.x
		play({axis=axis, ranged=elapsed==1, guard=elapsed==9, attack=elapsed==25,
			jump=elapsed==3, burst=elapsed==17, drop=elapsed==30, skill=elapsed==165})
		check(p.x==before+axis*3 and p.grounded and p.state==State.FREE, "only horizontal movement during refit")
		check(p.command==0 and p.ttl==0 and p.works.order==0, "walk never buffers a command")
		if elapsed<=bird.LIFT:
			check(bird.pos==Vector2i(p.x+p.face*28,p.y-24), "repair follows the pilot")
		if elapsed<180:
			check(bird.t==elapsed and bird.state==bird.REPAIR, "no restart on reverse or stop")
		if elapsed in [4,25,60,165]:
			var pose=d.poses[side]
			check(pose.texture().atlas==(pose.Extra if axis else pose.Hand), "stride and idle refit cels")
	check(bird.state==bird.READY and bird.t==0, "walking through lift completes on 180")
	play({ranged=true})
	check(bird.state==bird.DIVE, "relaunch after moving repair")

func edge_cases() -> void:
	setup(155)
	var p = d.players[side]
	var q = d.players[1-side]
	var bird = p.works.bird
	play({ranged=true})
	var digest := Net.digest(d)
	bird.target.x += 1
	check(Net.digest(d)!=digest,"flight target contributes to network digest")
	bird.target.x -= 1
	for i in 58:play({ranged=true} if i==27 else {})
	check(bird.state==bird.BROKEN,"a second press in flight does not queue repair")
	play({skill=true,ultimate=true})
	for i in 362:play()
	check(bird.state==bird.BROKEN and not p.works.seq.hits.is_empty(),"ultimate does not restore the spent bird")
	setup()
	p=d.players[side]
	q=d.players[1-side]
	bird=p.works.bird
	for duel in [d,peer]:duel.players[1-side].health=20
	for frame in 65:
		play({ranged=frame==0})
		if d.pending_result!="":break
	check(d.pending_result!="" and q.health==0 and bird.burst==20,"lethal explosion")
	var old_tick:=d.tick
	for frame in 110:
		advance_pair({}, {})
		if d.tick!=old_tick:
			check(p.works.cues.is_empty(),"no repeated burst cues during KO")
			old_tick=d.tick
		if not bird.burst:break
	check(bird.burst==0,"KO burst expires")

func run() -> void:
	for seat in 2:
		side = seat
		impact_tick = 0
		edge_cases()
		check(orbit_and_recall(), "orbit case completed")
		for mode in ["hit", "guard", "parry", "dash", "walk"]:
			check(response(mode), mode + " case completed")
		check(repair(false), "partner repair case completed")
		check(repair(true), "hitstop repair case completed")
		moving_repair()
		print("MO_BIRD seat=", side, " impact=", impact_tick, " synced=", synced)
	check(synced, "peer remained synchronized")
	print("MO_BIRD checks=", checks, " failures=", failures)
	quit(int(failures > 0))
