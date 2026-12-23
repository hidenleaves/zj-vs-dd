extends SceneTree

const Fighter = preload("res://scripts/combat/fighter.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Platforms = preload("res://scripts/combat/stage_platforms.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
const Tape = preload("res://scripts/recording/frame_tape.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func stand(height := -148) -> Fighter:
	var p := Fighter.new(160)
	p.y = height
	p.support_y = height
	return p

func test_decks() -> void:
	var decks := Platforms.for_map(5)
	for slot in Roster.COUNT:
		var p := stand()
		p.select(Roster.KINDS[slot],slot == Roster.SPIRIT_SLOT)
		p.advance({drop=true},1,decks)
		check(not p.grounded and p.y > -147 and p.vy > 0, "clear landing tolerance " + Roster.IDS[slot])
		for i in 50:
			p.advance({drop=true},1,decks)
		check(p.grounded and p.y == -68 and p.support_y == -68, "held input cannot drop twice")
		p.advance({},1,decks)
		p.advance({drop=true},1,decks)
		for i in 50:
			p.advance({},1,decks)
		check(p.grounded and p.y == 0 and p.support_y == 0, "second edge lands on floor")
		p.advance({drop=true},1,decks)
		check(p.grounded and p.y == 0 and p.vy == 0, "solid floor")
	var narrow := [{x_from=80,x_to=240,y=-31},{x_from=80,x_to=240,y=-30},{x_from=80,x_to=240,y=-32}]
	var close := stand(-31)
	close.advance({drop=true},1,narrow)
	check(close.grounded and close.support_y == -30 and close.y == -30, "ignore ledge one pixel above and catch deck one pixel below")
	for span in [{solid=true},{droppable=false}]:
		var solid := stand(-31)
		var stack := narrow.duplicate(true)
		stack.append(stack[0].duplicate())
		stack[-1].merge(span)
		solid.advance({drop=true},1,stack)
		check(solid.grounded and solid.y == -31, "solid overlap wins")
	var falling := stand()
	falling.grounded=false
	falling.y=-147
	falling.vy=1
	falling.advance({drop=true},1,decks)
	check(falling.grounded and falling.y == -148, "airborne drop never cancels ordinary landing tolerance")
	for state in [Fighter.State.STUN,Fighter.State.BLOCK,Fighter.State.ATTACK,Fighter.State.DOWN,Fighter.State.RISE,Fighter.State.DASH,Fighter.State.GUARD,Fighter.State.KO]:
		var busy := stand()
		busy.state=state
		if state == Fighter.State.ATTACK:
			busy.begin(1)
		if state == Fighter.State.KO:
			busy.health=0
		busy.lock=1
		busy.advance({drop=true},1,decks)
		check(busy.grounded and busy.y == -148, "busy state %d cannot drop even at recovery" % state)
		busy.advance({drop=true},1,decks)
		check(busy.grounded and busy.y == -148, "no delayed drop")
	for action in ["jump","burst","guard","attack"]:
		var p := stand()
		var intent := {drop=true}
		intent[action]=true
		p.buffer(intent)
		p.advance(intent,1,decks)
		check(p.y <= -148, "priority " + action)
		if action=="jump": check(not p.grounded and p.vy<0, "normal jump")

func test_simulation() -> void:
	var local := Duel.new()
	var remote := Duel.new()
	for d in [local,remote]:
		d.map_id=5
		d.platforms=Platforms.for_map(5)
		for p in d.players:
			p.y=-148
			p.support_y=-148
	for frame in 60:
		var p1:={drop=frame in [0,30]}
		var p2:={drop=frame==12}
		var pair:=Protocol.pack_pair(Protocol.pack_input(p1),Protocol.pack_input(p2))
		local.advance([p1,p2])
		remote.advance(Protocol.unpack_pair(pair))
		check(Protocol.digest(local)==Protocol.digest(remote),"same combat frame %d" % frame)
		if frame==0:check(remote.players[0].y>-148 and remote.players[1].y==-148,"P1 drop cannot change P2 axis")
	check(remote.players[0].y==0 and remote.players[1].y==-68,"independent drop counts")
	var capture=load("res://scripts/recording/match_capture.gd").new()
	var tape:=Tape.new()
	var frame_data:={type="frame",frame=1,players=[{health=100},{health=100}],
		inputs={p1=capture._canonical_input({drop=true}),p2={jump=true}}}
	check(tape._append(frame_data),"accept new and legacy input")
	check(Tape.keys(tape.rows[0][Tape.Field.INPUT])=="穿台","recording carries drop")
	check(Tape.keys(tape.rows[0][Tape.Field.INPUT+Tape.STRIDE])=="跳","old recording still readable")

func key(arena, code: Key, pressed: bool, echo:=false) -> InputEventKey:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=pressed
	e.echo=echo
	arena._input(e)
	return e

func test_pc() -> void:
	# This isolated process must not rely on or overwrite the player's bindings.
	var game_input = root.get_node("GameInput")
	for action in game_input.REBINDABLE_ACTIONS:
		InputMap.action_erase_events(action)
	game_input._install_default_bindings()
	var arena=load("res://scripts/arena.gd").new()
	for seat in 2:
		var code: Key=KEY_S if seat==0 else KEY_DOWN
		key(arena,code,true)
		key(arena,code,true,true)
		check(not arena._read_player(seat).get("drop",false),"single key or echo never drops")
		key(arena,code,false)
		key(arena,code,true)
		key(arena,code,false)
		check(arena._read_player(seat).get("drop",false),"double tap seat %d" % seat)
		check(not arena._read_player(seat).get("drop",false),"consume PC edge once")
		check(not arena._read_player(1-seat).get("drop",false),"independent seats")
		var event:=InputEventKey.new()
		event.physical_keycode=code
		InputMap.action_add_event("p1_attack",event)
		for i in 2:
			key(arena,code,true)
			key(arena,code,false)
		check(not arena._read_player(seat).get("drop",false),"respect custom binding")
		var backup:Key=KEY_X if seat==0 else KEY_END
		for i in 2:
			key(arena,backup,true)
			key(arena,backup,false)
		check(arena._read_player(seat).get("drop",false),"alternate down while primary is bound")
		InputMap.action_erase_event("p1_attack",event)
		for k in [backup,code]:
			key(arena,k,true)
			key(arena,k,false)
		check(not arena._read_player(seat).get("drop",false),"different keys cannot form double tap")
	arena._exit_tree()
	arena.free()

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	test_decks()
	test_simulation()
	test_pc()
	print("DROP_THROUGH checks=",checks," failures=",failures)
	quit(int(failures>0))
