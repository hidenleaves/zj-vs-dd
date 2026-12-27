extends SceneTree
## Screen-space bounds, side choice, stability and release. The camera is
## deliberately allowed to crop the other fighter while time is suspended.
const Teardown=preload("res://tests/support/arena_teardown.gd")
const Frame=preload("res://scripts/presentation/duel_camera.gd")
const Panels=preload("res://scripts/presentation/duel_panels.gd")
var failures:=0
var checks:=0
var shots:=0
var worst:=0.
var arena
var g
var hud

func _initialize():
	call_deferred("run")

func check(value:bool,label:String):
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",label)

func place(p,x:int,y:int):
	p.x=x
	p.y=y
	p.support_y=y
	p.grounded=true
	p.vy=0

func reset(map:int,kinds:Array,spirit:Array):
	g.map_id=map
	g.roster=kinds
	g.xuanling=spirit
	arena._restart()
	arena.capture.abort()
	arena.set_physics_process(false)
	if arena.intro_active:
		arena.battle_intro.tick(arena.battle_intro.duration)
		# Direct camera sampling below requires the playable camera.
		arena.battle_intro.playable()
	hud=arena.hud
	hud.reduced=false
	hud.round_mark=""
	for p in arena.players:p.energy=100

func safe()->bool:
	var tags:Array=arena.ArenaRenderer.tag_positions(arena)
	for i in 2:
		var at:Vector2=hud.projected[i]
		if at.x<25 or at.x>615 or at.y>299 or at.y-61*arena.camera_zoom<59:return false
		if tags[i].x<17 or tags[i].x>623 or tags[i].y<60:return false
	return true

func ground_composition():
	reset(0,[1,2],[false,false])
	arena.duel.tick=105
	for gap in [100,320,576]:
		place(arena.players[0],320-gap/2,0)
		place(arena.players[1],320+gap/2,0)
		for n in 100:Frame.frame(arena,Vector2.ZERO)
		hud.track_actors(arena)
		check(safe() and absf(hud.projected[0].y-257.)<1.5,"stable floor at gap %d"%gap)
		check(absf(hud.projected[0].x+hud.projected[1].x-640.)<=2.,"centered pair")
		if gap==100:check(arena.camera_zoom>1.44,"close framing")
		if gap==320:check(arena.camera_zoom>1.1,"midrange framing")
		if gap==576:check(arena.camera_zoom<=1.,"full stage visible")

func bounds():
	reset(5,[0,0],[false,false])
	for quiet in [true,false]:
		hud.reduced=quiet
		for badge in ["","第 05 境"]:
			hud.round_mark=badge
			var safe_count:=0
			var n:=0
			var stable:=true
			arena.duel.tick=66
			for positions in [[32,608],[32,77],[567,608],[315,359],[555,555],[100,383],[401,67]]:
				for a in [0,-31,-94,-129,-150,-234]:
					for b in [0,-73,-135,-240]:
						for jitter in [Vector2(3,2),Vector2(-3,-2)]:
							place(arena.players[0],positions[0],a)
							place(arena.players[1],positions[1],b)
							Frame.frame(arena,Vector2.ZERO if quiet else jitter)
							hud.track_actors(arena)
							if safe():safe_count+=1
							if quiet and arena.camera_zoom>1.001:stable=false
							n+=1
			check(safe_count==n,"bounds %d/%d quiet=%s badge=%s"%[safe_count,n,quiet,badge])
			check(stable,"reduced never pushes in")
			shots+=n

func release_test(map:int,x:int,y:int,base:int,side:int):
	reset(map,[0,4] if not side else [4,0],[true,false] if not side else [false,true])
	place(arena.players[0],x,base)
	place(arena.players[1],y,base)
	for k in 64:arena._advance_match([{},{}])
	var peak:=false
	var release:=false
	var good:=true
	var previous:Array=hud.projected.duplicate()
	for j in 135:
		var stopped:bool=not arena.duel.cinematic.is_empty()
		var pair:=[{},{}]
		if not j:pair[side]={"skill":true,"ultimate":true}
		arena._advance_match(pair)
		if j==16:
			var card:=Panels.strip_rect(hud,side)
			var factor:float=hud.panel_clearance(int(hud.portrait_right[side]),card.size.x,card.end.y+18.,card.position.y-7.)
			peak=factor>=.8
			if not peak:print("peak clearance ",factor," ",card," ",hud.projected)
		if stopped and arena.duel.cinematic.is_empty():
			release=true
			for i in 2:worst=maxf(worst,previous[i].distance_to(hud.projected[i]))
		if arena.duel.cinematic.is_empty() and not safe():good=false
		previous=hud.projected.duplicate()
		shots+=1
	check(peak,"card has room for both faces %d %d s%d"%[map,x,side])
	check(release and good,"returns to unobstructed joint shot")

func pair_test(reduced:bool):
	reset(5,[0,0],[true,true])
	hud.reduced=reduced
	place(arena.players[0],115,-148)
	place(arena.players[1],845,-148)
	for n in 60:arena._advance_match([{},{}])
	var both={"skill":true,"ultimate":true}
	arena._advance_match([both,both])
	for n in 14:arena._advance_match([{},{}])
	check(hud.portrait_right[0]!=hud.portrait_right[1],"simultaneous portraits on opposite edges")
	var tags:Array=arena.ArenaRenderer.tag_positions(arena)
	for i in 2:
		var rect:=Panels.strip_rect(hud,i)
		check(rect.size.x==184. and rect.end.y+18.<304,"short cut-in clears footer")
		var person:Vector2=hud.projected[i]
		check(not rect.grow_individual(2,9,3,19).intersects(Rect2(person-Vector2(19,60*arena.camera_zoom),Vector2(38,60*arena.camera_zoom))),"actor clear at high ledge")
		check(Panels.obscures_tag(hud,rect.get_center()),"obstructed tag suppressed")
		check(not Panels.obscures_tag(hud,Vector2(320,99)),"unobstructed tag remains")
		check(tags[i].y>59,"no tag above gauge")
	hud.portrait_ticks[0]=0
	hud.track_actors(arena)
	check(Panels.strip_rect(hud,1).size.x==184.,"interrupted panel keeps width through fade")

func draw_test(side:int,altitude:int):
	reset(0,[7,6] if side==0 else [6,7],[false,false])
	for i in 2:place(arena.players[i],282+76*i,0)
	for step in 60:arena._advance_match([{},{}])
	var actor=arena.players[side]
	var opponent=arena.players[1-side]
	var rules=actor.Moves.RULES.shenbaiye
	rules._set_units(actor,rules.CAP)
	var held:=0
	var previous:=[]
	for step in 72:
		var input:=[{},{}]
		if altitude and step==0:input[1-side]={jump=true}
		arena._advance_match(input)
		if arena.duel.awakening_mask()==0:continue
		for i in 2:
			var feet:Vector2=hud.projected[i]
			check(feet.y<=315. and feet.y-65.*arena.camera_zoom>=65.,"draw clears HUD and floor")
			check(feet.x>=31. and feet.x<=609.,"draw includes both players")
		if arena.cinematic.phase==&"stop":
			if altitude:check(opponent.y< -80,"airborne target")
			var pose:=[arena.duel.tick,opponent.y,actor.umbrella.shift,arena.costumes[side].time]
			if held==0:
				previous=pose
				check(hud.portrait_ticks[side]>0 and hud.portrait_ticks[1-side]==0,"night portrait")
				check(arena.accent.stream==arena.ActionAudio.STEEL,"blade accent")
			check(previous==pose,"hold without client-side animation drift")
			held+=1
		shots+=1
	check(held==18 and hud.portrait_ticks[side]==0 and actor.umbrella.phase==rules.Phase.YELAN,"redraw releases both fighters")

func run():
	g=root.get_node("GameInput")
	g.solo=false
	g.training=false
	g.shake=false
	root.get_node("MatchLog").recording_enabled=false
	arena=load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	ground_composition()
	for side in 2:
		for air in 2:draw_test(side,air)
	bounds()
	pair_test(false)
	pair_test(true)
	for fixture in [[5,32,928,0],[5,805,928,0],[0,32,126,0],[0,514,608,0],[0,160,480,0],[3,160,248,-94],[1,390,480,-147],[5,77,157,-148],[2,265,385,-148],[0,44,136,-86],[4,320,390,-135]]:
		for i in 2:release_test(fixture[0],fixture[1],fixture[2],fixture[3],i)
	check(worst<6.,"release moves less than six logical pixels")
	print("DUEL_CAMERA shots=%d release_max=%.3f checks=%d failures=%d"%[shots,worst,checks,failures])
	await Teardown.release(arena,arena)
	quit(int(failures>0))
