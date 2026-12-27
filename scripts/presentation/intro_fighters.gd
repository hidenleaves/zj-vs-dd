extends RefCounted
## Stage blocking for the summoner, martial artist, machine and machinist.
## The fox is part of the performance, never a combat summon or a particle.
const Clock=preload("res://scripts/combat/bout_clock.gd")
const Parasol=preload("res://scripts/presentation/intro_parasol.gd")
const CUTS:={
	"xuanling":[0,8,15,23,31,39,47,53,59,66,74,82,89,109,116,123],
	"boxer":[0,6,13,20,28,36,43,51,56,68,80,88,95,103,112,123],
	"zj":[0,6,12,19,25,33,41,49,57,68,75,83,92,100,111,121],
	"moqianji":[0,6,11,18,24,31,37,42,49,57,67,75,83,91,102,119],
}
# A quiet nod over the bell instead of another full fox flight.
const TEA:=[0,0, 4,1, 8,2, 13,3, 20,4, 26,3, 33,2, 38,1, 43,0, 47,15]
const APE := [9,1, 16,0, 22,2, 29,0, 33,1, 38,9, 43,0, 46,4, 50,2,
	53,3, 56,5, 60,11, 66,5, 69,3, 72,2, 76,0, 82,1, 88,7,
	92,9, 98,7, 103,1, 110,0, 114,1]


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
	if art.echo=="tea":
		art.frame=_cel(TEA,t)
		return
	art.frame=CUTS[art.id].bsearch(t,false)-1
	if art.id=="xuanling":
		# The hand passes the half-crouch again on the way up, so the fox
		# springs off the palm rather than through a straightening forearm.
		if t>=104 and t<109:art.frame=11
		# On the upward flick the trailing foot leaves the floor briefly.
		var rise:=roundi(_arc(t,48,69,6.))
		p.y=art.home.y-rise
		p.grounded=rise==0
	elif art.id=="moqianji" and p.works:
		p.x=art.home.x+p.face
		_greet_bird(p,t)
		if t>=9 and t<118 and p.works.health>0:
			var hop:=_arc(t,52,72,1.)
			p.set_meta(&"intro_ape",Vector3(_cel(APE,t),12.*hop,16.*hop))
		elif p.has_meta(&"intro_ape"):p.remove_meta(&"intro_ape")


static func _arc(t:int,start:int,end:int,height:float)->float:
	var phase:=clampf(float(t-start)/(end-start),0.,1.)
	return 4.*height*phase*(1.-phase)


# The first two fox drawings are used only after landing and on the echo.
# The kit comes out of the seal on the bell strike. No shoulder fox before it.
const RING:=53
const EMERGE:=Vector2(3,-76)
const REST:=Vector2(-23,-47)
const PALM:=Vector2(22,-19)
const FOX:=[RING,2, 55,3, 57,4, 61,5,
	65,6, 69,7, 73,8, 76,9, 80,10, 84,11, 88,12, 93,13, 99,14, 103,13,
	104,15, 110,11, 114,10, 119,9, 122,8, 125,1, 129,0]


static func fox_point(t:int,tea:bool)->Vector2:
	if tea:
		var dip:=smoothstep(2.,21.,t)-smoothstep(24.,47.,t)
		return REST+Vector2(-3.,6.)*dip
	if t<=RING:return EMERGE
	if t<62:
		return EMERGE.bezier_interpolate(Vector2(9,-80),Vector2(19,-80),Vector2(27,-77),(t-RING)/float(62-RING))
	if t<77:
		return Vector2(27,-77).bezier_interpolate(Vector2(49,-70),Vector2(53,-46),Vector2(39,-36),(t-62)/15.)
	if t<90:
		return Vector2(39,-36).bezier_interpolate(Vector2(30,-29),Vector2(24,-29),PALM,(t-77)/13.)
	if t<104:
		return PALM+Vector2(-1.5,1.)*(smoothstep(90.,99.,t)-smoothstep(100.,104.,t))
	if t<119:
		return PALM.bezier_interpolate(Vector2(30,-48),Vector2(36,-74),Vector2(-1,-70),(t-104)/15.)
	return Vector2(-1,-70).bezier_interpolate(Vector2(-27,-65),Vector2(-26,-52),REST,clampf((t-119)/10.,0.,1.))


# A separate painted talisman opens above the brass bell. For the
# low-effects path the physical partner still responds to the bell.
static func _seal(c,p,art,t:int,tea:bool)->void:
	var axis:=Vector2(p.face,1)
	var at:=Vector2(17,-39)
	var size:=.39
	var k:=3
	if not tea and t>=39 and t<75:
		var u:=smoothstep(39.,54.,t)
		at=Vector2(13,-10).bezier_interpolate(Vector2(30,-19),Vector2(31,-63),Vector2(3,-72),u)
		at+=Vector2(-6,1)*smoothstep(55.,75.,t)
		size=lerpf(.35,1.05,u)
		k=clampi((t-39)*16/36,0,15)
	elif t<15:
		k=clampi(4-t/3,0,4)
		at.y-=2.*sin(t*.19)
	elif t>=(39 if tea else 116):
		k=mini(4,(t-(39 if tea else 116))/3)
		at.y-=2.*sin(t*.19)
	else:return
	c.draw_set_transform(Vector2(p.x,280.+p.y)+at*axis,0.,axis*size)
	c.draw_texture_rect_region(art.vow,Rect2(-20,-20,40,40),Rect2(k%4*80,k/4*80,80,80))
	c.draw_set_transform(Vector2.ZERO)


static func draw(c:Node2D,p,pose,art,behind:bool,quiet:bool)->void:
	if art.id=="shenbaiye":
		Parasol.draw(c,p,pose,art.age,art.frame,behind,quiet)
		return
	if art.id!="xuanling" or art.age<0:return
	var t:int=art.age
	var tea:bool=art.echo=="tea"
	if behind and not quiet:_seal(c,p,art,t,tea)
	if behind!=(tea or t>=120):return
	var alpha:=fox_opacity(t,tea)
	if alpha<=0.:return
	var k:=_cel(FOX,t) if not tea else (1 if t<12 or t>=32 else 0)
	var axis:=Vector2(p.face,1.)
	var at:=Vector2(art.home)+Vector2(0,280)+fox_point(t,tea)*axis
	c.draw_set_transform(at,0.,axis)
	c.draw_texture_rect_region(art.fox,Rect2(-16,-12,32,24),Rect2(k%4*64,k/4*48,64,48),Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)


static func fox_opacity(t:int,tea:bool)->float:
	if tea:return 1.
	return smoothstep(RING-1.,RING+3.,t)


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
	# The jade bird dips above the open gauntlet, then rejoins the same
	# orbit it would have followed. Never start a dive or a repair.
	var target:=Vector2(19.,-45.)
	var start:=Vector2(-30.,-77.)
	var arc:=start.lerp(target,smoothstep(28.,58.,t))-Vector2(0.,_arc(t,28,58,17.))
	arc=arc.lerp(Vector2(48.,-81.),smoothstep(68.,88.,t))
	var dip:=smoothstep(0.,28.,t)*(1.-smoothstep(84.,124.,t))
	var point:=Vector2(p.x+p.face*arc.x,p.y+arc.y)
	point.x=clampf(point.x,18.,p.right_wall+14.)
	if t>=28 and t<84:p.set_meta(&"intro_bird",true)
	elif p.has_meta(&"intro_bird"):p.remove_meta(&"intro_bird")
	bird.pos=Vector2i(Vector2(bird.pos).lerp(point,dip).round())
