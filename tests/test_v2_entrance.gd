extends SceneTree
## Sample the stage actors independently of physics. BattleIntro's actual input,
## relay and network barriers are exercised in test_battle_intro.gd.
const Match=preload("res://scripts/combat/match_config.gd")
const R=Match.Roster
const Duel=preload("res://scripts/combat/duel.gd")
const Cast=preload("res://scripts/presentation/entrance_cast.gd")
const Palette=preload("res://scripts/presentation/mirror_palette.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
const Loader=preload("res://scripts/select/match_loader.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")
const END:=Duel.BoutClock.ENTRANCE
const MID:=Duel.BoutClock.SOLO_ENTRANCE
const PEAK:=Cast.FIRST+Cast.ACCENT
const ANSWER:=Cast.REPLY+Cast.ACCENT
var checks:=0
var failures:=0


func _initialize():
	run.call_deferred()


func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=12:printerr("FAIL ",label)


# Record the cell, not the AtlasTexture reference. A number of samplers reuse
# their texture and change its region on every tick.
func cell(cast,seat:int)->Array:
	var p=cast.actors[seat]
	var pose=cast.motions[seat]
	if p.has_meta(&"intro_art"):
		var page=p.get_meta(&"intro_art")
		return [page.sheet.resource_path,page.region()]
	if not pose:return ["machine_idle"]
	if pose.has_method("drawing_pose"):pose=pose.drawing_pose(p)
	var tex:AtlasTexture=pose.battle_texture() if p.kind==1 else pose.texture()
	if not tex or not tex.atlas or not tex.region.has_area():return []
	return [tex.atlas.resource_path,tex.region]


func pair(first:int,second:int)->bool:
	var d:=Duel.new()
	if not Match.apply(d,Match.create(1,[[first],[second]],0,1)):return false
	var mirror:=first==second
	# Reverse mirror seats so seat numbers alone cannot pass the order check.
	var left:=1 if mirror else 0
	if mirror:
		for i in 2:
			d.players[i].x=480-320*i
			d.players[i].face=2*i-1
	var stamp:=Protocol.digest(d)
	var cast:=Cast.new()
	cast.start(d,3)
	var idle:=Cast.new()
	if mirror:idle.start(d,0)
	var label:="%s / %s"%[R.IDS[first],R.IDS[second]]
	var cells:=[{},{}]
	var distinct:=[{},{}]
	var sheets:=[{},{}]
	for i in 2:
		var live=d.players[i]
		var actor=cast.actors[i]
		check(actor!=live and actor.kind==live.kind and actor.spirit==live.spirit and actor.face==live.face,label+" independent on-stage identity")
	var bonded:bool="xuanyi" in [R.IDS[first],R.IDS[second]] and ("qingya" in [R.IDS[first],R.IDS[second]] or "xuanling" in [R.IDS[first],R.IDS[second]])
	var fox_pair:bool=bonded and "xuanling" in [R.IDS[first],R.IDS[second]]
	check(cast.duration==(420 if bonded else 300),label+" variable opening")
	for k in cast.duration:
		cast.sync(k)
		var half:=MID
		var local:=k%half-Cast.FIRST
		var side:=(left if k<half else 1-left) if k<2*half and local>=0 and local<Cast.LENGTH else -1
		var current:=cast.active_side()==side
		for seat in 2:
			current=current and cast.local_tick(seat)==(local if side==seat else -1)
		check(current,"%s order at %d"%[label,k])
		if k in [PEAK,ANSWER]:
			check(Palette.variant_for(cast.actors)==(first if mirror else -1),label+" entrance palette")
		if mirror and side>=0:
			idle.sync(k)
			var key:=cell(cast,side)
			var p=cast.actors[side]
			if R.IDS[first] in R.ENTRY:
				check(p.state==Duel.Fighter.State.FREE and not p.move,"%s no attack" % label)
				if R.IDS[first]!="yanchi" or (local>=Cast.Blades.Spear.CHASE and local<Cast.Blades.Spear.IDLE):
					check(key[0]==R.ENTRY_ROOT%R.IDS[first]+"arrival.png",label+" only dedicated drawings")
					sheets[side][key[1]]=true
				if p.spirit:
					check(p.get_meta(&"intro_art").fox.resource_path==R.ENTRY_ROOT%"xuanling"+"ashuang.png","independent fox")
			check(not key.is_empty(),"%s missing drawing at %d"%[label,k])
			cells[side][key]=true
			if key!=cell(idle,side):distinct[side][key]=true
		check(Protocol.digest(d)==stamp,"%s changed combat at %d"%[label,k])
	if fox_pair:check(cast.bond=="tea","fox watch has a dedicated silent shot")
	if mirror:
		print("ENTRANCE_CELLS ",R.IDS[first]," left=",cells[left].size()," right=",cells[1-left].size(),
				" distinct_from_idle=",[distinct[left].size(),distinct[1-left].size()])
		for seat in 2:
			check(cells[seat].size()>1,label+" moving stage actor")
			# This slot uses the existing idle animation only.
			if R.IDS[first] in R.ENTRY:
				var size:Vector2=cast.pages[seat].sheet.get_size()
				check(sheets[seat].size()>=24 and sheets[seat].size()<=36,label+" 24–36 body drawings")
				if R.IDS[first]=="qingya":
					check(size==Vector2(880,1008),label+" 5 x 7 unique body drawings")
				else:
					check(size.x==704 and int(size.y)%144==0,label+" atlas grid")
				for region in sheets[seat]:
					check(Rect2(Vector2.ZERO,size).encloses(region),label+" region within actual imported sheet")
				print("BODY_CELS ",R.IDS[first]," ",seat," ",sheets[seat].size())
			check(not cast.actors[seat].has_meta(&"intro_art") and cast.actors[seat].state==Duel.Fighter.State.FREE,label+" returns to idle")
	return true


func rendered_actors(a)->bool:
	await RenderingServer.frame_post_draw
	if not a.actor_layers.active:return false
	var picture=a.actor_layers.panels[2].frame
	var u=a.battle_intro
	if not picture or picture.playing!=u.active:return false
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--shots="):continue
		var tag:="map%d-%s-%03d.png"%[a.duel.map_id,"reduced" if a.hud.reduced else "full",u.frame+int(u.fight_age==0)]
		var path:=arg.trim_prefix("--shots=").path_join(tag)
		check(root.get_texture().get_image().save_png(path)==OK,"save "+path)
	var expected:Array=u.cast.actors if u.active else a.players
	return picture.actors==expected and picture.actors.size()==2


func camera(a,reduced:bool)->bool:
	var u=a.battle_intro
	a.hud.reduced=reduced
	a._start_round()
	var stamp:=Protocol.digest(a.duel)
	var before:Transform2D=a.transform
	var peaks:=[0.,0.]
	var release:=0.
	var shots:={}
	for k in range(1,END+1):
		a._physics_process(1./60.)
		check(Protocol.digest(a.duel)==stamp,"CPU waits for the player")
		if k in [PEAK,MID,ANSWER,END-1,END]:
			shots[k]=a.transform
			if DisplayServer.get_name()!="headless":
				check(await rendered_actors(a),"mirror layers use the correct on-stage actors at %d"%k)
		for i in 2:
			var at:=Vector2(a.players[i].x,280.)
			var feet:Vector2=a.transform*at
			if k>=END-1:release=maxf(release,feet.distance_to(before*at))
			if k==PEAK+MID*i:
				peaks[i]=a.camera_zoom
				check(feet.x>0 and feet.x<640 and feet.y<360 and feet.y-64*a.camera_zoom>0,"featured actor in shot")
				if not reduced:check(absf(feet.x-320.)<96.,"camera follows the correct fighter")
			if k in [MID,END]:check(feet.x>=32 and feet.x<=608 and feet.y<=296,"joint shot between gestures and before control")
		before=a.transform
	print("ENTRANCE_CAMERA map=",a.duel.map_id," reduced=",reduced," peaks=",peaks," release=",release)
	check(release<6.,"smooth handoff to live camera")
	check(peaks.max()<=1.001 if reduced else peaks.min()>1.,"camera respects reduced motion")
	check(u.armed and not u.visible and not a.intro_active,"solo ready for FIGHT")
	check(a.venue.frame==a.duel.tick and a.venue.self_modulate==Color.WHITE,"venue clock and lighting restored")
	for bay in a.painted_bays:check(bay.self_modulate==Color.WHITE,"backdrop returns to full brightness")
	a._start_round()
	for k in shots:
		a.sync_online_intro(k)
		check(a.transform.is_equal_approx(shots[k]),"coalesced and single commits share shot %d"%k)
	# A final packet can skip the entire pullback from either close-up.
	for last in [PEAK,ANSWER+6]:
		a._start_round()
		a.sync_online_intro(last)
		a.sync_online_intro(END)
		check(a.transform.is_equal_approx(shots[END]),"catch-up from close-up %d restores the playable shot"%last)
	a._start_round()
	a.sync_online_intro(PEAK)
	a.hud.reduced=not reduced
	a.sync_online_intro(ANSWER)
	check(a.camera_zoom>1. if reduced else a.camera_zoom<=1.001,"change reduced motion during reply")
	a.sync_online_intro(END)
	var game=root.get_node("GameInput")
	check(u.shake_enabled==(game.shake and not a.hud.reduced) and u.flash_enabled==(game.flash and not a.hud.reduced),"FIGHT uses current motion settings")
	check(a.transform.is_equal_approx(shots[END]),"change reduced motion before release")
	return true


func stage(game,map:int,training:bool)->bool:
	game.training=training
	game.solo=true
	var slot:=R.IDS.find("yanchi" if map==0 else "boxer")
	var config:=Match.create(1,[[slot],[slot]],map,1)
	var loader:=Loader.new(not training)
	if not await loader.prepare(self,config) or not game.submit_match(config,loader.resources,false):return false
	var a=loader.resources[loader.arena_path].instantiate()
	a.force_intro_for_test=true
	root.add_child(a)
	a.set_physics_process(false)
	var u=a.battle_intro
	if training:
		for attempt in 2:
			if attempt:a._restart()
			check(a.training and not a.intro_active and not u.visible and not u.active and not u.armed,"training skips entrance on load and reset")
			a._advance_match([{attack=true},{}])
			check(a.duel.tick==1 and a.players[0].state==Duel.Fighter.State.ATTACK and u.fight_age<0 and not a.system_sound.playing,"training accepts first strike without FIGHT")
	else:
		check(a.combat_ai!=null and u.active,"solo match starts on stage")
		for reduced in [false,true]:
			check(await camera(a,reduced),"completed camera sequence")
		a._advance_match([{},{}])
		check(a.duel.tick==1 and u.fight_age==0,"first solo input opens FIGHT")
		if DisplayServer.get_name()!="headless":
			check(await rendered_actors(a),"mirror layers show the live fighters on FIGHT")
	await Teardown.release(a,a)
	return true


func run():
	root.get_node("VersionClient").checked=true
	root.get_node("NetRoom").block_auto=true
	root.get_node("MatchLog").recording_enabled=false
	var game=root.get_node("GameInput")
	check(MID>=120 and MID<=180 and END==2*MID,"Q037 two full 2 to 3 second slots")
	check(Cast.REPLY==MID+Cast.FIRST and Cast.FIRST+Cast.LENGTH<=MID,"one solo at a time")
	for i in R.COUNT:
		var cue:=R.gesture_sound(R.IDS[i])
		check(cue in R.resources(i,true) and load(cue) is AudioStream,"voice pack contains "+R.IDS[i]+" greeting")
		if R.IDS[i]!="naruto":
			check(("res://assets/ui/select_fx/cards/"+R.IDS[i]+".webp") not in R.resources(i,true),"no poster prefetch "+R.IDS[i])
		for j in R.COUNT:
			check(pair(i,j),"completed pair %d/%d"%[i,j])
	for map in [0,5]:check(await stage(game,map,false),"solo stage %d"%map)
	check(await stage(game,5,true),"training stage")
	print("V2_ENTRANCE pairs=",R.COUNT*R.COUNT," checks=",checks," failures=",failures)
	quit(int(failures>0))
