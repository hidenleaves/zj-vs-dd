extends SceneTree
const Duel=preload("res://scripts/combat/duel.gd")
const AI=preload("res://scripts/combat/ai_controller.gd")
const Platforms=preload("res://scripts/combat/stage_platforms.gd")
var failures:=0
var checks:=0

func good(value:bool,key:String):
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",key)
func _initialize():
	call_deferred("run")

func run():
	for side in 2:
		for level in AI.Pursuit.DELAYS.size():
			var d:=Duel.new()
			d.platforms=[{x_from=80,x_to=360,y=-90}]
			var enemy=d.players[1-side]
			var path:=AI.Pursuit.new()
			var agent:=AI.new(side,level,74)
			var seen:=agent._fighter_snapshot(enemy)
			enemy.support_y=-90
			enemy.x=200
			enemy.health=90
			d.tick=200
			path.steer(d,side,level,{},seen)
			good(path.observed_height==0 and path.observed_x==seen.x and path.last_hp[1]==100,"route cannot read a hidden move")
			d.tick+=9
			path.steer(d,side,level,{},agent._fighter_snapshot(enemy))
			good(path.observed_height==-90 and path.observed_x==200 and path.last_hp[1]==90,"route accepts the delayed move")
	var flat=Duel.new()
	var c=AI.new(1,3,141)
	var baseline=AI.new(1,3,141)
	var equal:=true
	var navigation=AI.Pursuit.new()
	var spacing_safe:=true
	for _n in 360:
		var raw=baseline.think(flat)
		if navigation.steer(flat,1,3,raw,c._fighter_snapshot(flat.players[0]))!=raw:equal=false
		var next=c.fight_input(flat)
		if next!=raw and (flat.tick-c.spacing.since<90 or c.spacing.adjustments==0):
			spacing_safe=false
		flat.advance([{},next])
	good(equal and c.ledge_pursuit.plans==0,"floor navigation never changes any flat-stage input")
	good(spacing_safe and c.spacing.adjustments>0 and flat.players[0].health<70,"after five missed punches the CPU closes in without platform navigation")
	c.reset(141)
	good(c.spacing.adjustments==0 and c.ledge_pursuit.plans==0,"a new round forgets spacing and the previous floor")
	flat=Duel.new()
	baseline=AI.new(1,3,141)
	equal=true
	for n in 360:
		var next=c.fight_input(flat)
		if baseline.think(flat)!=next:equal=false
		flat.advance([{"axis":1 if n%72<36 else -1,"jump":n%66==0,"attack":n%26==0},next])
	good(equal and c.spacing.adjustments==0,"normal flat-stage play against a moving opponent is unchanged")
	for map in 6:
		var surfaces:=Platforms.for_map(map)
		for ledge in surfaces:
			for up in [true,false]:
				for level in [0,3,5]:
					verify(map,surfaces,ledge,level,up)
	print("FLOOR_ROUTES checks=",checks," failures=",failures)
	quit(int(failures!=0))

func verify(map:int,surfaces:Array,ledge:Dictionary,level:int,up:bool):
	var d=Duel.new()
	d.map_id=map
	d.platforms=surfaces
	var top:int=0 if up else 1
	var x:int=(ledge.x_from+ledge.x_to)/2
	d.players[top].x=x
	d.players[top].y=ledge.y
	d.players[top].support_y=ledge.y
	d.players[1-top].x=clampi(x+(-50 if x>320 else 50),32,608)
	var ai=AI.new(1,level,424)
	var target=d.players[0]
	var pawn=d.players[1]
	var acted:=false
	var first:=-1
	var plan_started:=-1
	var changed:=false
	var original:=Vector2i(pawn.x,pawn.y)
	for n in 760:
		var key=ai.fight_input(d)
		if ai.ledge_pursuit.plans>0 and plan_started<0:
			plan_started=n
			original=Vector2i(pawn.x,pawn.y)
		d.advance([{},key])
		if plan_started>=0 and n<=plan_started+120 and Vector2i(pawn.x,pawn.y)!=original:changed=true
		if target.health<100:
			acted=true
			first=n
			break
	var tag:="%d %s %d up=%s level=%d"%[map,ledge.kind,x,up,level]
	good(acted,tag+" reachable")
	good(plan_started<0 or changed or acted and first<=plan_started+120,tag+" movement inside two seconds")
	print("FLOOR ",tag," hit=",first," plans=",ai.ledge_pursuit.plans," xy=",pawn.x,",",pawn.y," target=",target.x,",",target.y)
