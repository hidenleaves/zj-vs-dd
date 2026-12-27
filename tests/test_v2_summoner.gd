extends SceneTree
## The summoned fox must appear once, after the bell, even without flourishes.
## The waiting actor may never borrow gameplay idle (it already includes the fox).
## Exercise both sides, lone entry, catch-up and the optional sibling tag.
const Cast=preload("res://scripts/presentation/entrance_cast.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const Wire=preload("res://scripts/net/protocol.gd")
const Audio=preload("res://scripts/presentation/action_audio.gd")
const F=Cast.Fighters
const R=Match.Roster
var checks:=0
var failed:=0
var largest:=0.


func _initialize():
	call_deferred("run")


func check(passed:bool,detail:String):
	checks+=1
	if not passed:
		failed+=1
		if failed<9:printerr("FAIL ",detail)


func verify(side:int,mask:int,rival:String):
	var slot:int=R.IDS.find("xuanling")
	var other:int=R.IDS.find(rival)
	var line:=[[slot],[other]] if side==0 else [[other],[slot]]
	var d=Cast.D.new()
	check(Match.apply(d,Match.create(1,line,4,1)),"legal pair")
	var stamp:=Wire.digest(d)
	var stage:=Cast.new()
	var late:=Cast.new()
	stage.start(d,mask)
	late.start(d,mask)
	var p=stage.actors[side]
	var has_entry:=bool(mask & (1<<side))
	var first:=stage.first_tick(side)
	var signs:={}
	var poses:={}
	var arrived:=false
	var echoed:=false
	var last:=Vector2.ZERO
	var visible_frames:=0
	var bloom:=0.
	for k in stage.duration+1:
		stage.sync(k)
		check(p.state==p.State.FREE and p.move==0 and not p.strike().has_area(),"inactive actor")
		check(stage.motions[side].clip==&"idle","battle sampler left idle")
		var t:=k-first
		var featured:=has_entry and t>=0 and t<Cast.LENGTH
		if k%11==0 or k==first+60 or k==first+99 or k==stage.duration:
			late.sync(k)
			var other_p=late.actors[side]
			check(other_p.has_meta(&"intro_art")==p.has_meta(&"intro_art"),"skipped entry state")
			if p.has_meta(&"intro_art"):
				var late_art=other_p.get_meta(&"intro_art")
				var current=p.get_meta(&"intro_art")
				check(late_art.age==current.age and late_art.frame==current.frame and late_art.echo==current.echo and p.x==other_p.x and p.y==other_p.y,"skipped palm or fox")
		if has_entry and k<first:
			var waiting=stage.pages[side]
			check(p.has_meta(&"intro_art") and waiting.age==-1 and waiting.frame in [0,1] and waiting.echo.is_empty(),"waiting on the bell without a fox")
			continue
		if not featured:
			if p.has_meta(&"intro_art"):
				echoed=true
				check(rival=="xuanyi" and mask==3 and k>=Cast.D.BoutClock.ENTRANCE and p.get_meta(&"intro_art").echo=="tea","unrelated encore")
			continue
		check(p.has_meta(&"intro_art"),"missing entrance layer")
		var page=p.get_meta(&"intro_art")
		check(page.age==t and page.frame in range(16) and page.sheet.resource_path.ends_with("/xuanling/entry/arrival.png"),"combat drawing reused")
		check(page.fox!=page.sheet and page.vow!=page.sheet and page.fox!=page.vow,"independent fox and seal")
		check(page.transform(p).x.x==p.face,"facing")
		poses[page.frame]=true
		var pos:=F.fox_point(t,false)
		var cell:=F._cel(F.FOX,t)
		var alpha:=F.fox_opacity(t,false)
		check((alpha>0.)==(t>=Cast.ACCENT-Audio.LEAD["xuanling"]),"summon synchronized to sound")
		check(alpha>=bloom,"unmotivated disappearance")
		bloom=alpha
		if alpha<=0.:continue
		signs[cell]=true
		visible_frames+=1
		if visible_frames>1:
			largest=maxf(largest,pos.distance_to(last))
			check(pos.distance_to(last)<7.5,"abrupt fox jump at "+str(t))
		if visible_frames==1:check(pos.distance_to(F.EMERGE)<.1 and page.frame==7,"kit appeared outside the seal")
		if t==Cast.LENGTH-1:check(pos.distance_to(F.REST)<.1 and cell==0,"shoulder seam")
		if t in [54,60]:check(pos.y< -67. and page.frame in [7,8],"summon above the bell")
		if t>=90 and t<=103:
			# Sprite 12's supporting palm is (118,105) on the drawing.
			# The left-facing kit's forepaws are 5 by 5 units from its centre.
			var palm:=Vector2(15.,-13.5)
			var paws:=pos+Vector2(-5.,5.)
			check(page.frame==12 and cell in [12,13,14] and palm.distance_to(paws)<=2.1,"fox missed the open hand")
			arrived=true
		last=pos
	check(visible_frames==(Cast.LENGTH-F.RING if has_entry else 0),"one continuous partner arc")
	check(arrived==has_entry,"substitute resurrected the survivor")
	if has_entry:check(signs.size()==16 and poses.size()==16,"missing summoner or fox drawings")
	check(echoed==(rival=="xuanyi" and mask==3),"sibling cue")
	check(not p.has_meta(&"intro_art") and stamp==Wire.digest(d),"battle affected")


func run():
	root.get_node("NetRoom").block_auto=true
	for side in 2:
		for mask in [1,2,3]:
			for rival in ["boxer","xuanyi","xuanling"]:
				verify(side,mask,rival)
	var slot:int=R.IDS.find("xuanling")
	var versus:=R.resources(slot,true)
	var practice:=R.resources(slot,false)
	for name in ["arrival.png","ashuang.png","vow.png","bell.ogg"]:
		var path:String=R.ENTRY_ROOT%"xuanling"+name
		check(versus.count(path)==1 and not practice.has(path) and ResourceLoader.exists(path),"pack "+name)
	check(R.gesture_sound("xuanling").ends_with("/bell.ogg"),"summon accent")
	print("SUMMONER bodies=16 companion=16 peak_fox_step=",largest," checks=",checks," failures=",failed)
	quit(int(failed>0))
