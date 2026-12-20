extends SceneTree
## Player one uses the ordinary controls. Player two accepts drill commands only.
const Teardown=preload("res://tests/support/arena_teardown.gd")
var errors:=0
var checks:=0
var a
var out:=""
var seq:=0

func verify(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",msg)

func key(code:Key):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	a._input(e)

func _initialize():
	call_deferred("run")

func shot(name:String):
	if out=="":return
	await process_frame
	await RenderingServer.frame_post_draw
	seq+=1
	if root.get_texture().get_image().save_png(out+"/%02d_"%seq+name+".png")!=OK:
		errors+=1

func run():
	var args=OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		out=args[0]
		DirAccess.make_dir_recursive_absolute(out)
	var g=root.get_node("GameInput")
	root.get_node("NetRoom").block_auto=true
	g.training=true
	g.solo=true
	g.roster=[0,0]
	g.xuanling=[true,false]
	g.map_id=2
	a=load("res://scenes/arena.tscn").instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	verify(a.training and a.players[1].drill==0,"starts in open practice")
	for k in 70:a._advance_match([{},{}])
	await shot("idle")
	key(KEY_ESCAPE)
	await shot("pause")
	verify(a.menu.drill_button.visible and a.paused,"drill reachable from menu")
	a.menu.drill_button.pressed.emit()
	verify(a.paused and a.players[1].drill==1 and a.drill==1,"menu changes mode without resuming")
	await shot("hold_menu")
	key(KEY_TAB)
	await shot("hold_help")
	key(KEY_TAB)
	verify(not a.paused and a.duel.tick==0,"new drill begins when returning to play")
	for k in 24:a._advance_match([{},{"attack":true}])
	verify(a.players[1].state==a.State.GUARD and a.players[0].health==100,"continuous guard ignores second controller")
	for k in 21:
		a._advance_match([{"attack":k==0},{}])
		if k==8:await shot("chip")
	var bot=a.players[1]
	verify(a.hud.blocks[1]==1 and bot.shield_damage==1 and bot.last_damage==1 and bot.chain_damage==0,"blocked damage is measured separately")
	for k in 82:a._advance_match([{},{}])
	verify(bot.health==100 and bot.state==a.State.GUARD,"guard mode can regenerate")
	key(KEY_R)
	verify(a.drill==1 and a.players[1].drill==1,"R retains choice")
	key(KEY_F3)
	verify(a.drill==2 and not a.match_capture_active,"gap training has no recording")
	for k in 43:
		a._advance_match([{"attack":k in [0,29]},{}])
		if k==11:await shot("first_hit")
		if k==37:await shot("gap")
	bot=a.players[1]
	verify(bot.shield_damage>0 and a.hud.blocks[1]==1 and bot.report_for>0,"late second button is blocked")
	for k in 64:a._advance_match([{},{}])
	verify(not bot.waiting_for_gap and bot.state==a.State.FREE,"idle gap drill rearms after refill")
	key(KEY_R)
	var player=a.players[0]
	var follow:=false
	for k in 40:
		var press:bool=not follow and player.confirmed
		if press:follow=true
		a._advance_match([{"attack":k==0 or press},{}])
	verify(follow and a.players[1].best_damage==9 and not a.hud.blocks[1],"true two-hit string stays connected")
	await shot("link")
	key(KEY_F3)
	verify(a.drill==3 and a.duel.tick==0,"rhythm training")
	bot=a.players[1]
	var incoming:=false
	var seen:=false
	for k in 173:
		var tap:bool=a.duel.tick>=bot.STRIKE+int(bot.moves[1].start)-2 and a.duel.tick<bot.STRIKE+16
		a._advance_match([{"guard":tap},{}])
		if k in [36,78,91]:await shot("pulse_"+str(k))
		if bot.attempts:incoming=true
		if bot.report=="完美防御" and not seen:
			await shot("parry")
			seen=true
	verify(incoming and bot.attempts==1,"one timed first strike")
	verify(seen and a.hud.perfect[0]==1 and a.players[0].health==100,"real parry confirms exactly once")
	for k in 930:a._advance_match([{},{}])
	verify(bot.attempts>=8 and a.duel.result=="" and a.players[0].health>0,"sustained rhythm survives")
	verify(bot.report=="被击中","missed guard feedback")
	a.players[0].receive({"damage":205,"stun":5,"push":0},1,false)
	for k in 65:a._advance_match([{},{}])
	verify(a.duel.result=="" and a.duel.pending_result=="","operator cannot be KO'd by a local drill")
	key(KEY_F3)
	verify(a.drill==0 and a.players[1].shield_damage==0,"cycle and reset")
	var bound:=InputEventKey.new()
	bound.physical_keycode=KEY_F3
	InputMap.action_add_event(&"p1_guard",bound)
	a.hud._read_keys()
	key(KEY_F3)
	verify(not a.hud.drill_key_available and a.drill==0,"honors existing F3 bindings")
	InputMap.action_erase_event(&"p1_guard",bound)
	a.hud._read_keys()
	verify(a.hud.drill_key_available,"shortcut is available again")
	for slot in [0,1,2,4,5,6]:
		var roster=preload("res://scripts/characters/roster.gd")
		g.roster[1]=roster.KINDS[slot]
		g.xuanling[1]=slot==2
		a.drill=3
		a._restart()
		for n in 270:a._advance_match([{},{}])
		verify(a.players[1].attempts>=2 and not a.duel.result,"pulse slot "+str(slot))
		verify(a.hud.best[1]>=1,"actual contact slot "+str(slot))
	await Teardown.release(a,a)
	print("DRILLS checks=",checks," failures=",errors," shots=",seq)
	quit(int(errors!=0))
