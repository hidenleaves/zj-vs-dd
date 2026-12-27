extends SceneTree
## Independent art / contact contract for the lab chassis.
const Armor=preload("res://scripts/characters/zj/armor.gd")
const Model=preload("res://scripts/combat/match_config.gd")
const D=preload("res://scripts/combat/duel.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=10:printerr("FAIL ",label)

func _initialize():
	call_deferred("run")

func run():
	var scene=load("res://scripts/presentation/arena_renderer.gd")
	var sheet:=Armor.sheet().get_image()
	var coil:=Armor.volts()
	check(sheet.get_size()==Vector2i(1024,896) and coil.get_size()==Vector2(640,640),"authored atlases")
	check(D.Pixels.BOT.resource_path=="res://assets/arena/robot.webp" and Armor.sheet()!=D.Pixels.BOT,"contact mask stays isolated")
	for id in 55:
		var cut=sheet.get_region(Rect2i(Armor.cell(id)))
		var bounds:Rect2i=cut.get_used_rect()
		check(bounds.get_area()>360 and bounds.position.y>0 and bounds.end.y<128,"no empty or clipped tile %d"%id)
		if id in [0,1,2,3,12,13,30,31,32,33,34,35,39]:
			check(absi(bounds.end.y-122)<=1,"grounded %d"%id)
		if id<48:continue
		var whole=sheet.get_region(Rect2i(Armor.cell(Armor.FIRING[id-48])))
		var glow:=0
		var lost:=0
		for y in 88:
			for x in 128:
				var c:Color=whole.get_pixel(x,y)
				if c.a>.95 and c.g>.69 and c.r<.47:
					glow+=1
					if cut.get_pixel(x,y).a<.95:lost+=1
		check(glow>=3 and lost==0,"emissive eye and chest retained %d (%d / %d)"%[id,lost,glow])
		var cuff=Armor.cuff(id)*2.+Vector2(64,122)
		check(cut.get_pixel(int(cuff.x),int(cuff.y)).a>.9,"connected cuff %d"%id)
		if id in [50,51]:
			var ankle=Armor.ankle(id)*2.+Vector2(64,122)
			check(cut.get_pixel(int(ankle.x),int(ankle.y)).a>.9,"connected boot %d"%id)
	var clock:=0
	for side in 2:
		var d=D.new()
		check(Model.apply(d,Model.create(1,[[0],[0]],0,1)),"match")
		var p=d.players[side]
		p.face=1-2*side
		for move in range(1,7):
			p.begin(move)
			var spec:Dictionary=p.moves[move]
			for age in range(1,spec.end+1):
				p.age=age
				var before:=Protocol.digest(d)
				var tip:=D.Pixels.robot_hand(p).rotated(D.Pixels.lean(p))
				var id:=Armor.pose(p,clock,false,tip)
				var local:Transform2D=scene._armor_transform(p)
				var actual:=local*tip-Vector2(p.x,p.y+280)
				var sample:=actual.rotated(-D.Pixels.lean(p)*p.face)*Vector2(p.face,1)
				check(sample.distance_to(D.Pixels.robot_hand(p))<.001,"exact hand for %d, %d, %d"%[side,move,age])
				check(id in range(55),"valid cel")
				if p.strike().has_area():
					check(id>=48 and tip.x>Armor.cuff(id).x,"active pose %d/%d"%[move,age])
				check(Protocol.digest(d)==before,"art did not advance state")
				clock+=1
	var bow:={}
	for tick in 210:bow[Armor.salute(tick)]=true
	for cel in [32,33,34,35]:check(bow.has(cel),"dedicated victory pose")
	print("ZJ_ARMOR checks=",checks," failures=",failures)
	quit(int(failures>0))
