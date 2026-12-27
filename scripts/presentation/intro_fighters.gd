extends RefCounted
## Entry cels belong to the two stage doubles. Neither the companion nor the
## live actor is displaced, even if the player enters on the other side.
const Clock=preload("res://scripts/combat/bout_clock.gd")
const Parasol=preload("res://scripts/presentation/intro_parasol.gd")
const Fox=preload("res://scripts/presentation/intro_fox.gd")
const RING=Fox.RING
const EMERGE=Fox.EMERGE
const REST=Fox.REST
const PALM=Fox.PALM
const FOX=Fox.FOX

# Timing and cell number. Originals occupy 0-15, joint and support cels 16-35.
const CUTS:={
	"boxer":[
		0,0, 5,1, 10,2, 15,3, 19,4, 22,16, 25,17, 28,18, 31,19,
		34,5, 39,6, 43,20, 46,21, 49,22, 52,23, 54,7, 59,8,
		64,24, 67,25, 70,26, 73,27, 76,28, 79,29, 82,9, 87,10,
		91,30, 94,31, 97,32, 100,33, 103,34, 106,11, 109,35,
		112,12, 115,13, 119,14, 124,15],
	"zj":[
		0,0, 5,1, 9,2, 13,16, 16,3, 20,4, 24,17, 28,18, 32,19,
		36,20, 39,5, 43,6, 48,21, 52,22, 55,23, 58,7, 61,24,
		64,25, 67,26, 70,8, 76,27, 79,28, 82,9, 85,10, 89,29,
		92,11, 95,12, 98,30, 101,31, 104,13, 109,32, 112,33,
		115,34, 118,14, 122,35, 126,15],
	"moqianji":[
		0,0, 3,16, 6,1, 8,17, 11,2, 14,18, 16,3, 19,4, 22,19,
		25,5, 28,20, 30,21, 32,6, 35,7, 37,22, 40,8, 43,23,
		46,24, 49,9, 53,25, 56,10, 59,26, 62,11, 66,27, 69,28,
		72,12, 76,29, 80,30, 83,13, 86,31, 90,14,
		114,32, 117,33, 120,34, 124,35, 127,15],
}
# Front knee lifts alone. Foot plants at 93, then shoulder compression,
# gauntlet collision at 105 and recoil. The far sole stays on the ground.
const APE:=[0,0, 81,8, 84,36, 86,37, 88,38, 91,39, 93,40, 95,41,
	98,42, 101,43, 103,44, 105,45, 108,46, 112,45, 115,47, 119,9,
	122,37, 125,36, 128,0]


static func _cel(keys:Array,t:int)->int:
	for i in range(keys.size()-2,-1,-2):
		if t>=keys[i]:return keys[i+1]
	return keys[1]


static func apply(art,p,pose)->void:
	var t:int=art.age
	if art.id=="shenbaiye":
		p.x=art.home.x-4*p.face
		art.frame=Parasol.cel(t)
		return
	if art.id=="xuanling":
		Fox.apply(art,p,pose)
		return
	art.frame=_cel(CUTS[art.id],t)
	if art.id=="moqianji" and p.works:
		p.x=art.home.x+p.face
		_greet_bird(p,t)
		if t<131 and p.works.health>0:
			# The step is painted around the grounded heel in the drawing.
			p.set_meta(&"intro_ape",_cel(APE,t))
		elif p.has_meta(&"intro_ape"):p.remove_meta(&"intro_ape")


static func fox_point(t:int)->Vector2:
	return Fox.fox_point(t)


static func fox_opacity(t:int)->float:
	return Fox.fox_opacity(t)


static func draw(c:Node2D,p,pose,art,behind:bool,quiet:bool)->void:
	if art.id=="shenbaiye":
		Parasol.draw(c,p,pose,art.age,art.frame,behind,quiet)
	elif art.id=="xuanling":
		Fox.draw(c,p,pose,art,behind,quiet)


static func settle(id:String,pose,remaining:int)->void:
	# Synchronize the idle drawing before the handoff. advance() will add
	# one tick. Reset at the start of the loop to avoid replaying guard exit.
	match id:
		"boxer","xuanling":
			var phase:=roundi(float(pose.time)*maxi(0,remaining-1)/maxi(1,remaining))
			pose.time=-1 if phase<5 else phase-1


static func sync_bird(p,elapsed:int,origin:int,duration:=Clock.ENTRANCE)->void:
	var bird=p.works.bird
	if bird.state!=bird.READY:return
	# Bird._wave uses two half cycles at four ticks per sample. Complete
	# one lap on the last visible frame. Relay keeps the old duel tick,
	# while a fresh bird always starts its first wing beat at zero.
	var lap:int=bird.CIRCLE.size()*8
	bird.t=roundi(lap*clampf(float(elapsed)/(duration-1),0.,1.))
	bird.pos=bird.orbit(p,origin+bird.t)


static func _greet_bird(p,t:int)->void:
	var bird=p.works.bird
	if bird.state!=bird.READY:return
	# First let the pilot tighten the wrist. The kite lands above his palm,
	# follows the elbow down and banks away before Wu Qiao advances.
	var point:=Vector2(-26,-83)
	if t>=24 and t<50:
		point=point.bezier_interpolate(Vector2(-4,-93),Vector2(25,-70),Vector2(15,-43),(t-24)/26.)
	elif t>=50 and t<65:
		point=Vector2(15,lerpf(-43.,-34.,smoothstep(50.,64.,t)))
	elif t>=65:
		point=Vector2(15,-34).bezier_interpolate(Vector2(13,-49),Vector2(38,-61),Vector2(49,-90),clampf((t-65)/20.,0.,1.))
	var dip:=smoothstep(0.,24.,t)*(1.-smoothstep(82.,131.,t))
	var target:=Vector2(p.x+p.face*point.x,p.y+point.y)
	target.x=clampf(target.x,18.,p.right_wall+14.)
	if t>=24 and t<88:p.set_meta(&"intro_bird",t)
	elif p.has_meta(&"intro_bird"):p.remove_meta(&"intro_bird")
	bird.pos=Vector2i(Vector2(bird.pos).lerp(target,dip).round())
