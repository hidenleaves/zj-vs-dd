extends SceneTree
## Exercise the real selection scene via the viewport, including device IDs.
const Roster=preload("res://scripts/characters/roster.gd")
const Relay=preload("res://scripts/combat/relay.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const Sounds=preload("res://scripts/presentation/menu_sounds.gd")
var ui
var settings
var count:=0
var failures:=0

func _initialize():
	call_deferred("run")

func check(ok:bool,title:String):
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",title)

func key(code:Key):
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.pressed=down
		k.physical_keycode=code
		k.keycode=code
		root.push_input(k,true)

func pad(device:int,id:JoyButton):
	for down in [true,false]:
		var b:=InputEventJoypadButton.new()
		b.device=device
		b.button_index=id
		b.pressed=down
		root.push_input(b,true)

func stick(device:int,axis:JoyAxis,value:float):
	var a:=InputEventJoypadMotion.new()
	a.device=device
	a.axis=axis
	a.axis_value=value
	root.push_input(a,true)

func click(button:Control):
	await click_at(button.get_global_rect().get_center())

func pick_tile(id:int,travel:=false):
	var board=ui.stage_board
	await click_at(board.tile(board.ORDER.find(id)).get_center(),travel)

func click_at(pos:Vector2,travel:=false):
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	root.push_input(motion,true)
	for down in [true,false]:
		var m:=InputEventMouseButton.new()
		m.button_index=MOUSE_BUTTON_LEFT
		m.position=pos
		m.pressed=down
		root.push_input(m,true)
		await process_frame
		if down and travel:await create_timer(.19).timeout
	await process_frame

func consistent(side:int,settled:bool):
	var id:int=ui.selected(side)
	check(ui.hero_cards[side].character_id==id and ui._wheel_active[side]==id,"hero wheel id")
	check(ui.hero_cards[side].name_label.text==ui.NAMES[id],"hero name")
	for k in Roster.ORDER:
		check(ui.portraits[side][k].active==(k==id),"one active portrait")
	var row:Array=ui.squads[side]
	if ui.team_mode:
		check(Relay.valid_draft(row),"row unique")
		for j in 3:
			check(ui.draft_buttons[side][j].character_id==(row[j] if j<row.size() else -1),"row identity")
	if settled:
		var center=ui.portraits[side][id].position.x
		check(is_equal_approx(center,ui.WHEEL_CENTER_INDEX*ui.WHEEL_STEP),"visual center")
		for step in [-1,1]:
			var neighbor=ui.portraits[side][Roster.next(id,step)]
			check(is_equal_approx(neighbor.position.x-center,ui.WHEEL_STEP*step),"spatial neighbor")

func new_select():
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	ui=current_scene
	await process_frame
	await process_frame

func run():
	create_timer(38.).timeout.connect(func():printerr("FAIL watchdog");quit(1))
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	root.get_node("MatchLog").recording_enabled=false
	settings=root.get_node("GameInput")
	settings.training=false
	settings.solo=false
	settings.map_id=0
	settings.roster=[4,5]
	settings.xuanling=[false,false]
	var initial:Array=settings.save_local_match()
	await new_select()
	var first:Array=ui.squads.duplicate(true)
	check(ui.state.singles==[0,1],"never infer singles from previous battle leads")
	check(ui.fight_button.disabled,"start disabled")
	var styles:int=ui.draft_buttons[0][0].style_updates
	for n in 240:ui._draw_draft()
	check(styles==ui.draft_buttons[0][0].style_updates,"no style churn")
	key(KEY_ENTER)
	check(not ui._starting_fight,"enter cannot bypass locks")
	for side in 2:
		ui.map_button.grab_focus()
		for n in Roster.COUNT:
			var prior:int=ui.selected(side)
			key(KEY_D if side==0 else KEY_RIGHT)
			await create_timer(.2).timeout
			check(ui.selected(side)==Roster.next(prior,1),"adjacent key")
			consistent(side,true)
	print("ROSTER_OK count=",Roster.COUNT," both rows and wrap")
	var last:Array=ui.state.preview.duplicate()
	for n in 92:
		var side:=n%2
		var dir:=1 if n%5 else -1
		key((KEY_D if dir>0 else KEY_A) if side==0 else (KEY_RIGHT if dir>0 else KEY_LEFT))
		last[side]=Roster.next(last[side],dir)
		check(ui.selected(side)==last[side],"rapid uninterrupted order")
		consistent(side,false)
	await create_timer(.23).timeout
	for i in 2:consistent(i,true)
	print("RAPID_INPUT_OK 92 interleaved commands")
	check(first==[[],[]] and ui.squads==first and ui.state.config().is_empty(),"all navigation only previewed")
	check(ui.draft_buttons[0][2].disabled,"cannot skip ahead to third")
	var picked:int=ui.selected(0)
	await pick_tile(picked)
	check(ui.squads==[[picked],[]] and ui.edit_slot==[1,0],"one click one member")
	key(KEY_J)
	key(KEY_ENTER)
	check(not ui._starting_fight and ui.squads[0]==[picked] and not ui.locks[0],"duplicate and incomplete start rejected")
	key(KEY_D)
	key(KEY_J)
	check(ui.squads[0].size()==2 and ui.edit_slot[0]==2,"keyboard draft second")
	key(KEY_TAB)
	key(KEY_TAB)
	check(ui.squads[0].size()==2 and ui.edit_slot[0]==2,"partial survived mode switch")
	key(KEY_K)
	check(ui.squads[0]==[picked] and ui.edit_slot[0]==1,"remove last selected")
	for j in 2:
		key(KEY_D)
		key(KEY_J)
		pad(1,JOY_BUTTON_DPAD_RIGHT)
		pad(1,JOY_BUTTON_A)
	check(Relay.valid(ui.squads[0]) and ui.squads[1].size()==2,"pad and keyboard independent")
	pad(1,JOY_BUTTON_B)
	check(ui.squads[1].size()==1 and ui==current_scene,"gamepad B removes member")
	for j in 2:
		pad(1,JOY_BUTTON_DPAD_RIGHT)
		pad(1,JOY_BUTTON_A)
	check(Relay.valid(ui.squads[1]) and ui.locks==[true,true] and ui.stage_board.showdown,"full teams automatically confirmed")
	var team0:Array=ui.squads[0].duplicate()
	var team1:Array=ui.squads[1].duplicate()
	key(KEY_D)
	key(KEY_DOWN)
	check(ui.squads==[[team0[1],team0[2],team0[0]],[team1[0],team1[2],team1[1]]],"independent reorder on face-off")
	key(KEY_A)
	key(KEY_UP)
	check(ui.squads==[team0,team1],"restore both orders")
	key(KEY_K)
	key(KEY_PERIOD)
	check(ui.squads==[team0.slice(0,2),team1.slice(0,2)] and ui.locks==[false,false],"undo reopens both last slots")
	print("MANUAL_DRAFT_OK empty -> one -> two -> undo -> full, both sides")
	await click(ui.draft_buttons[0][0])
	await click(ui.draft_buttons[0][1])
	check(ui.edit_slot[0]==1,"mouse chooses reserve")
	var lead:int=ui.squads[0][0]
	var previous:int=ui.squads[0][1]
	await pick_tile(lead)
	check(ui.squads[0]==[previous,lead],"mouse swaps lead")
	var moving:int=Roster.next(lead,2)
	while moving in ui.squads[0]:moving=Roster.next(moving,1)
	key(KEY_D)
	await process_frame
	await pick_tile(moving,true)
	check(ui.squads[0][1]==moving and ui.selected(0)==moving,"held mouse keeps the original tile")
	await create_timer(.2).timeout
	consistent(0,true)
	await click(ui.draft_buttons[1][1])
	var other:Array=ui.squads[1].duplicate()
	await click(ui.draft_buttons[1][3])
	check(ui.squads[1]!=other and Relay.valid(ui.squads[1]) and ui.locks[1],"mouse shuffle without duplicates")
	var locked:Array=ui.squads[1].duplicate()
	for k in [KEY_RIGHT,KEY_UP,KEY_APOSTROPHE,KEY_SEMICOLON,KEY_TAB,KEY_ENTER]:key(k)
	await click(ui.draft_buttons[1][3])
	check(ui.team_mode and ui.squads[1]==locked and ui.fight_button.disabled,"locked team immutable before face-off")
	check(ui.selected(1)==locked[0],"lock restores true lead")
	key(KEY_PERIOD)
	check(not ui.locks[1] and ui.squads[1]==locked.slice(0,2),"unlock removes last pick")
	print("MOUSE_OK slots, swapping, moving target, shuffle and lock")
	key(KEY_W)
	key(KEY_UP)
	check(ui.edit_slot==[0,1],"two position cursors")
	for i in 2:
		var a:Array=ui.squads[i].duplicate()
		var j:int=ui.edit_slot[i]
		key(KEY_U if i==0 else KEY_APOSTROPHE)
		check(ui.squads[i][j]==a[(j+1)%a.size()],"keyboard order swap")
		key(KEY_L if i==0 else KEY_SEMICOLON)
		check(Relay.valid(ui.squads[i]) and ui.locks[i],"keyboard shuffle and automatic lock")
	check(ui.locks==[true,true] and not ui.fight_button.disabled,"keyboard both ready")
	ui.fight_button.grab_focus()
	key(KEY_PERIOD)
	key(KEY_RIGHT)
	check(ui.locks==[true,false] and ui.fight_button.disabled,"P2 independent cancel from fight focus")
	key(KEY_ESCAPE)
	check(ui.locks==[false,false] and current_scene==ui,"esc unlock before back")
	var rows:Array=ui.squads.duplicate(true)
	for n in 12:
		key(KEY_TAB)
		var old:int=ui.selected(1)
		ui.fight_button.grab_focus()
		key(KEY_RIGHT)
		check(not ui.team_mode and ui.selected(1)==Roster.next(old,1),"P2 independent even with fight focus")
		key(KEY_TAB)
		check(ui.team_mode and ui.squads==rows,"format isolation")
	check(initial==settings.save_local_match() and settings.selection_book.is_empty(),"all previews isolated")
	print("KEYBOARD_OK dual focus and 12 format cycles")
	pad(1,JOY_BUTTON_RIGHT_SHOULDER)
	check(ui.state.map_id==1,"pad changes stage")
	var anchors:Array=ui.state.preview.duplicate()
	for i in 2:
		pad(i,JOY_BUTTON_DPAD_RIGHT)
		anchors[i]=Roster.next(anchors[i],1)
		check(ui.state.preview==anchors,"gamepad independent D-pad")
		for value in [.2,.63,.82,.52,.97,.3,.75]:stick(i,JOY_AXIS_LEFT_X,value)
		anchors[i]=Roster.next(anchors[i],2)
		check(ui.state.preview==anchors,"stick hysteresis")
		stick(i,JOY_AXIS_LEFT_X,0.)
		stick(i,JOY_AXIS_LEFT_Y,-1.)
		stick(i,JOY_AXIS_LEFT_Y,0.)
		var a:Array=ui.squads[i].duplicate()
		pad(i,JOY_BUTTON_Y)
		check(ui.edit_slot[i]==1 and ui.squads[i][1]==a[0],"gamepad focus and swap")
		pad(i,JOY_BUTTON_X)
		check(Relay.valid(ui.squads[i]),"gamepad unique shuffle")
		anchors=ui.state.preview.duplicate()
	check(ui.locks==[true,true] and ui.stage_board.showdown,"two gamepad teams ready")
	pad(0,JOY_BUTTON_B)
	check(ui.locks==[false,true],"pad cancels only own lock")
	pad(1,JOY_BUTTON_LEFT_SHOULDER)
	check(ui.locks==[false,true] and ui.state.map_id==0,"map change keeps a completed local team")
	pad(1,JOY_BUTTON_B)
	pad(1,JOY_BUTTON_BACK)
	check(not ui.team_mode,"gamepad switches to singles")
	pad(0,JOY_BUTTON_BACK)
	check(ui.team_mode,"gamepad switches back to relay")
	print("JOYPAD_OK simulated devices=0,1 controls=Dpad,sticks,A,B,X,Y,shoulders,Back")
	for k in Roster.ORDER:
		var row:=[k,Roster.next(k,1),Roster.next(k,2)]
		for id in [Roster.network_id(k),Relay.encode(row)]:
			Sounds.pick_online(ui,id,1)
			check(settings.get_node("Selection1").stream.resource_path.ends_with("/"+Roster.IDS[k]+".wav"),"voice single and relay network id")
	for i in 2:
		for step in Roster.COUNT:
			if not ui.selected(i) in ui.squads[i]:break
			pad(i,JOY_BUTTON_DPAD_RIGHT)
		pad(i,JOY_BUTTON_A)
	check(not ui.fight_button.disabled and ui.locks==[true,true],"pad confirms both last picks")
	if ui.fight_button.disabled:
		quit(1)
		return
	ui.loader.arena_path="res://no-match-for-test.tscn"
	pad(0,JOY_BUTTON_START)
	check(ui._starting_fight,"gamepad begins once")
	ui.fight()
	await create_timer(.35).timeout
	check(not ui._starting_fight and not ui.fight_button.disabled and current_scene==ui and settings.save_local_match()==initial and not settings.has_queued_match(),"load failure rolls back")
	ui.loader.arena_path=ui.Loader.ARENA
	var confirmed:Array=ui.squads.duplicate(true)
	pad(0,JOY_BUTTON_START)
	key(KEY_ENTER)
	await scene_changed
	var arena=current_scene
	arena.set_physics_process(false)
	check(arena.match_config.teams==confirmed and arena.duel.relay.teams==confirmed and not settings.has_queued_match(),"one complete successful handoff")
	var stored:Dictionary=settings.selection_book.duplicate(true)
	check(stored.teams==confirmed and not stored.has("singles"),"commit applies chosen mode only")
	await preload("res://tests/support/arena_teardown.gd").release(arena,arena)
	await new_select()
	key(KEY_TAB)
	check(ui.state.singles==[0,1] and ui.squads==[[],[]] and settings.selection_book.teams==confirmed,"committed 3v3 can't seed singles or refill next team")
	key(KEY_A)
	var singles:Array=ui.state.singles.duplicate()
	key(KEY_ENTER)
	await scene_changed
	arena=current_scene
	check(arena.duel.relay==null and settings.selection_book.singles==singles and settings.selection_book.teams==confirmed,"1v1 retains 3v3 book")
	await preload("res://tests/support/arena_teardown.gd").release(arena,arena)
	settings.solo=true
	await new_select()
	check(ui.team_mode and ui.locks==[false,true] and Relay.valid(ui.squads[1]),"CPU roster shown before start")
	var cpu:Array=ui.squads[1].duplicate()
	key(KEY_RIGHT)
	key(KEY_PERIOD)
	key(KEY_SEMICOLON)
	check(ui.locks[1] and ui.squads[1]==cpu,"CPU immutable")
	key(KEY_J)
	check(ui.squads[0]==[0] and ui.fight_button.disabled,"only CPU auto-selects three")
	for n in 2:
		key(KEY_D)
		key(KEY_J)
	key(KEY_J)
	key(KEY_ENTER)
	await scene_changed
	arena=current_scene
	check(arena.combat_ai!=null and arena.duel.relay.teams[1]==cpu,"displayed CPU row starts")
	await preload("res://tests/support/arena_teardown.gd").release(arena,arena)
	settings.solo=false
	check(settings.selection_book.teams==confirmed and settings.selection_book.singles==singles,"CPU never overwrites couch players")
	print("DRAFT_INPUT checks=",count," failures=",failures)
	quit(int(failures>0))
