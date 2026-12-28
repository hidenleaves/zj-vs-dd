extends RefCounted
const MoHD=preload("res://scripts/presentation/mo_hd.gd")
## Paint only committed combat state. No callbacks, timers or animation signals affect damage.
const ST=preload("res://scripts/combat/fighter.gd").State
const SPARK=preload("res://assets/vfx/painted/contact.png")
const Arm=preload("res://scripts/characters/moqianji/arm.gd")
const Spider=preload("res://scripts/characters/moqianji/spider.gd")
var BODY:Texture2D=load("res://assets/characters/moqianji/arm.png")
var APE:Texture2D=load("res://assets/characters/moqianji/wuqiao.png")
const EARS=[322,322,322,271,320,278,275,321,322,322,322,321]
const Shot=preload("res://scripts/characters/moqianji/feathers.gd")
var MAGE:Texture2D=load("res://assets/characters/moqianji/gesture.png")
var HAWK:Texture2D=load("res://assets/characters/moqianji/kite.png")
var FEATHER:Texture2D=load("res://assets/characters/moqianji/feather.png")
const JADE=Color("acffe0")
const JEWEL=[Vector2(273,215),Vector2(275,206),Vector2(271,203),Vector2(267,203),
	Vector2(258,171),Vector2(262,171),Vector2(259,171),Vector2(257,171),
	Vector2(253,205),Vector2(249,219),Vector2(236,206),Vector2(258,210)]
const FLAP:=[3,3,7,4,5,6,4,7]
const Sequence=preload("res://scripts/characters/moqianji/four.gd")
const FIRE=Sequence.FIRE
const TRAP=Sequence.TRAP
var PAIR:Texture2D=load("res://assets/characters/moqianji/guard.png")
var BARREL:Texture2D=load("res://assets/characters/moqianji/cannon.png")
var PARTS:Texture2D=load("res://assets/characters/moqianji/parts.png")
var ENERGY:Texture2D=load("res://assets/characters/moqianji/energy.png")
var STRIP:Texture2D=load("res://assets/characters/moqianji/eyes.png")
const FX_RECTS=[
	Rect2(1,111,414,210),Rect2(449,11,348,375),Rect2(822,0,431,393),
	Rect2(32,414,353,385),Rect2(402,411,406,394),Rect2(817,411,434,382),
	Rect2(1,921,394,192),Rect2(405,896,403,219),Rect2(816,801,437,409)]
const PIECE_RECTS=[
	Rect2(75,90,357,345),Rect2(550,83,355,359),Rect2(985,110,508,294),
	Rect2(78,572,343,358),Rect2(483,601,507,301),Rect2(1090,553,380,404)]
const BRASS=Color("ffd588")

var canvas:CanvasItem
var duel
var p
var q
var w
var test:Shot
var seq:Sequence
var t:=0
var ox:=0.
var oy:=0.
var side:=1
var fx:=true
var done:=0
var round_clock:=0
# Standing height is 47–51 world pixels. Pose sheets have different native proportions.
# Scale the boy around his soles, never the companion, arena coordinates or missile path.
const STANCE:=.82
const STRIDE:=.80
const GESTURE:=.79
const GUNNER:=.80
const ratio=.5

func _map(x:float,y:float)->Vector2:
	return Vector2(x,280.+y)

func _origin(x:float,y:float=0.)->Vector2:
	return _map(ox,oy)+Vector2(x*side,y)*ratio

func _bind(start:float,dir:int,level:=0.):
	ox=start
	side=dir
	oy=level

func _shadow(x:float,y:float,width:float):
	var scale:=maxf(.48,1.+y/260.)
	canvas.draw_set_transform(_origin(x),0,Vector2(1.,.14))
	canvas.draw_circle(Vector2.ZERO,width*.21*scale,Color("13142c",.42*scale))
	canvas.draw_set_transform(Vector2.ZERO)

func layer(target:CanvasItem,match_state,index:int,back:bool,quiet:bool):
	canvas=target
	duel=match_state
	p=duel.players[index]
	q=duel.players[1-index]
	w=p.works
	seq=w.seq
	t=seq.t
	round_clock=duel.tick
	fx=not quiet
	done=0 if p.health>0 else maxi(0,38-p.lock)
	if w.cast and seq.confirmed:
		test=seq.bird
		var base:float=lerpf(q.x-p.face*156.5,p.x,smoothstep(62.,72.,t))
		if back:
			_bind(base,p.face,q.y if t<72 else 0)
			_trap(true)
			_bind(p.x,p.face,p.y)
			_guardian()
			if t<72:ox=base
			_spider()
		else:
			_bind(base,p.face,q.y if t<72 else 0)
			_trap(false)
			_bind(p.x,p.face,p.y)
			_suspension()
			if t<66:ox=lerpf(w.x+p.face*63,p.x,smoothstep(32.,66.,t))
			_ape()
			_bind(p.x,p.face,p.y)
			_hero()
			_bird_action()
			_hit_light()
			_assembly()
			_rings()
			_shotlight()
	elif back:
		_guard(index)
		_net()
		_warrior()
		if not w.cast:_hunter()
		if not w.passive:
			_companion(index)
	else:
		_bind(p.x,p.face,p.y)
		if w.cast:_hero()
		else:_self_art(index)
	canvas.draw_set_transform(Vector2.ZERO)
	# The renderer is owned by the motion. Never retain a reference to its duel.
	duel=null
	p=null
	q=null
	w=null
	seq=null
	test=null
	canvas=null

func panel(target:CanvasItem,actor):
	canvas=target
	seq=actor.works.seq
	t=seq.t
	side=actor.face
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2(.5,.5))
	_panel()
	canvas.draw_set_transform(Vector2.ZERO)
	seq=null
	canvas=null

const Collapse=preload("res://scripts/characters/moqianji/fall_art.gd")
var collapse:=Collapse.new()

func _self_art(index:int):
	var m=duel.poses[index]
	var tint:=Color(1.5,1.42,1.42) if p.state==ST.STUN and duel.freeze>0 and fx else Color.WHITE
	var root:Vector2=_map(p.x,p.y)+m.visual_offset
	var face_dir:int=m.facing
	var hd_slot:=MoHD.pilot_slot(p,m)
	if hd_slot>=0:
		MoHD.paint(canvas,0,hd_slot,root+MoHD.pilot_shift(p,m),MoHD.pilot_face(m),tint)
		return
	var mark:=Collapse.sample(p,m)
	if mark>=0 and mark not in [0,20]:
		var scale:=Vector2(face_dir,1.)*.257*STRIDE
		canvas.draw_set_transform(root-Vector2(155,280)*scale,0,scale)
		if mark==14:
			canvas.draw_texture_rect_region(m.Extra,Rect2(5,-2,313,313),Rect2(626,939,313,313),tint)
		else:collapse.draw(canvas,m.Extra,mark,tint)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	canvas.draw_set_transform(root,0,Vector2(face_dir,1)*m.draw_scale())
	var cel:AtlasTexture=m.texture()
	if not m.pose.is_empty() and m.pose[0]==20:
		# The telescopic wrist still reaches the original contact point at full extension.
		var rail:=Arm.rail(m.pose)
		rail+=roundi((84.+rail)*(1./STANCE-1.)*smoothstep(0.,31.,rail))
		var uv:Vector2=cel.region.position+m.anchor
		canvas.draw_texture_rect_region(BODY,Rect2(-m.anchor,Vector2(180,160)),Rect2(cel.region.position,Vector2(180,160)),tint)
		if rail:canvas.draw_texture_rect_region(BODY,Rect2(56,-74,rail,16),Rect2(uv+Vector2(48,-74),Vector2(6,16)),tint)
		canvas.draw_texture_rect_region(BODY,Rect2(56+rail,-84,39,34),Rect2(uv+Vector2(56,-84),Vector2(39,34)),tint)
	else:canvas.draw_texture_rect_region(cel.atlas,Rect2(-m.anchor,cel.region.size),cel.region,tint)
	canvas.draw_set_transform(Vector2.ZERO)

func _warrior():
	if w.passive or (w.health<=0 and w.age>36):return
	if w.seat<0:
		_bind(clampi(p.x-55*p.face,23,p.right_wall+9),p.face,p.y)
	else:
		_bind(w.x,w.face)
	var id:=0
	match w.action:
		"蓄拳":id=4 if w.age<=7 else 5 if w.age<12 else 6 if w.age<=17 else 7
		"硬直":id=8 if w.age<=4 else 9
		"损毁","瘫痪":id=8
		"召回":id=2 if w.age<9 else 3
		"追击":id=3 if w.age<6 else 5 if w.age<13 else 6 if w.age<21 else 7
		"进击":id=[0,2,1,7][(duel.tick/7)%4]
		_:id=9 if done>5 and p.health==0 else [1,0,1,9][(duel.tick/16)%4]
	if w.cast and w.y<0:id=3 if t<=17 else 7
	if done>0 and p.health==0 and w.operational():
		ox=lerpf(w.x,p.x+48.*p.face,smoothstep(0.,43.,done))
		side=-p.face
		if done>33:id=8
	var at:=Vector2(0,w.y*2.)
	var entry:bool=p.has_meta(&"intro_ape") and p.has_meta(&"intro_art")
	if entry:
		# A planted back leg and separate hands are drawn on the pilot's
		# entry sheet. Never move the real companion to simulate the step.
		id=int(p.get_meta(&"intro_ape"))
		oy=w.y
		at.y=0.
	var col:=Color.WHITE
	if absi(w.x-p.x)<31 and absi(w.y-p.y)<32 and w.action not in ["追击","蓄拳"]:
		col=Color(.8,.85,.87,.58)
	if w.sleep_ticks>0:col=Color(.46,.6,.69,.69+.15*sin(round_clock*.2))
	if w.health==0:col=Color(.62,.54,.51,1. if entry else 1.-smoothstep(3.,36.,w.age))
	_shadow(0,at.y,122.)
	var hd_guard:=MoHD.ape_slot(p,round_clock)
	if hd_guard>=0 and not entry:
		MoHD.paint(canvas,1,hd_guard,_loc(at),side,col)
	elif entry and id>=36:
		var page=p.get_meta(&"intro_art")
		_cel(page.sheet,Rect2(Vector2(id%4,id/4)*page.CELL,page.CELL),page.PIVOT,at,1.,col)
	else:
		_cel(APE,Rect2(id%4*362,id/4*362,362,362),Vector2(183,EARS[id]),at,.37,col)
	if w.action=="蓄拳" and w.age<13:_pilot_light(at+Vector2(28,-61),19+w.age*2.,.86)
	if w.health==0 and not entry:_light(8,at-Vector2(0,35),Vector2.ONE*(50.+w.age*2.),.1,1.-smoothstep(1.,20.,w.age))
	var owner:=Vector2((p.x-w.x)*2*side,p.y*2.)
	if w.action in ["召回","追击"]:_wire(at+Vector2(0,-28.),owner+Vector2(0,-76.)*STANCE,.74)
	if p.state==ST.ATTACK and p.move==11:
		var palm:Vector2=Shot.PALM[2 if p.age<7 else 10 if p.age<15 else 1]*GESTURE
		_wire(at+Vector2(0,-32.),owner+Vector2(palm.x*side*p.face,palm.y),.94,32.)

func _net():
	# The ultimate still places its original fixed seal at the chosen point.
	if p.state!=ST.ATTACK or p.move!=5:return
	if p.age<5 or p.age>=60:return
	var destination:float=p.rig.trap
	var k:=clampf((p.age-5.)/17.,0.,1.)
	_bind(destination,p.face,p.rig.trap_y)
	var pos:=Vector2(lerpf((p.x-destination)*side*2.+42.*GESTURE,87.,k),((p.y-oy)*2.-64.*GESTURE)*(1.-k)-216.*k*(1.-k))
	var n:=1 if k<1. else 3
	var remain:=1.-smoothstep(39,60,p.age)
	if k==1.:_light(0,Vector2(0,-5),Vector2(130,46),0,remain*smoothstep(19,31,p.age))
	_cel(PAIR,Rect2(n*362,0,362,305),Vector2(185,265),pos,.296,Color(1,1,1,remain))

func _hunter():
	var bot=w.spider
	var a:int=bot.t
	if bot.debris>0:
		_bind(bot.pos.x,bot.face,bot.pos.y-14)
		var u:float=1.-bot.debris/float(bot.SHATTER)
		_light(8,Vector2.ZERO,Vector2.ONE*(62.+57.*u),.16,1.-smoothstep(.06,.65,u))
		for j in 4:
			var part:Rect2=PIECE_RECTS[[0,1,3,5][j]]
			var hop:=Vector2((j-1.5)*41.*u,22.*u-(40.+j%2*16.)*4.*u*(1.-u))
			_cel(PARTS,part,part.size*.5,hop,.042,Color(1,1,1,1.-u*u),j+u*4.)
	if a==0 or p.health<=0:return
	_bind(bot.pos.x,bot.face,bot.pos.y)
	var sprite:=1
	var tilt:=0.
	var bob:=0.
	if a<bot.LAND:tilt=(a-bot.LAND)*.09
	elif a<bot.AIM:
		sprite=[0,1,2,0][(a/2)%4] if bot.running else 2
		if bot.running:
			bob=-absf(sin(a*.91))*5.
			tilt=cos(a*.91)*.10
	elif a<=bot.CATCH+3:
		sprite=3
		tilt=-.09*sin((a-bot.AIM)*.7)
	else:sprite=0
	var fade:=1.-smoothstep(bot.CATCH+4,bot.END,a)
	if a>=bot.LAND:_shadow(0,0,102.*fade)
	var kick:=1.-smoothstep(bot.SPIT,bot.SPIT+4,a) if a>=bot.SPIT else 0.
	_cel(PAIR,Rect2(sprite*362,0,362,305),Vector2(185,265),Vector2(-6.*kick,bob),.32,Color(1,1,1,fade),tilt)
	if a>=bot.LAND and a<=bot.CATCH:
		var coil:=Vector2(0,-Spider.CORE_HEIGHT/ratio)
		var head:Rect2=PIECE_RECTS[0]
		for flank in [-1,1]:
			var foot:=Vector2(flank*15.,-32.+bob)
			var spoke:=coil-foot
			_light(6,foot+spoke*.5,Vector2(spoke.length(),8.),spoke.angle(),.98)
		_cel(PARTS,head,head.size*.5,coil,.087,Color.WHITE,a*.16)
		_pilot_light(coil,19. if a<bot.AIM else 32.,.84)
	if a>=bot.AIM-3 and a<=bot.CATCH+4:
		var start:=Vector2(bot.mouth()-bot.pos)*Vector2(side,1)/ratio
		var aim:=Vector2(bot.target-bot.pos)*Vector2(side,1)/ratio
		_pilot_light(start,33.+kick*21.,.96)
		if a<bot.SPIT:return
		var u:=smoothstep(bot.SPIT-1,bot.CATCH,a)
		var tip:=start.lerp(aim,u)+Vector2(0.,-30.*u*(1.-u))
		var alpha:=1.-smoothstep(bot.CATCH,bot.CATCH+4,a)
		for j in [-1,0,1]:
			var strand:=tip+Vector2(0,j*13.*u)
			var thread:=strand-start
			if thread.length()<3.:continue
			var size_y:=16. if j==0 else 7.
			_light(6,(start+strand)*.5,Vector2(thread.length()*1.10,size_y),thread.angle(),alpha)
		_pilot_light(tip,23.,alpha)
		# Keep the physical snare readable with particles disabled.
		var size:=Vector2(22,18).lerp(Vector2(64,51),u)
		canvas.draw_set_transform(_loc(tip),.23*a,Vector2(side,1)*ratio)
		canvas.draw_texture_rect_region(ENERGY,Rect2(-size*.5,size),FX_RECTS[0],Color(1,1,1,alpha))

# Above both fighter sprites regardless of the caster's seat.
func draw_silk(target:CanvasItem,victim,left:int,quiet:bool):
	if left<=0 or victim.health<=0 or victim.state!=ST.STUN:return
	canvas=target
	_bind(victim.x,1,victim.y)
	var grow:=smoothstep(0,5,Spider.STUN+1-left)
	var alpha:=.84*minf(1.,left/9.)
	var size:=Vector2(88.-12.*grow,51.+19.*grow)
	canvas.draw_set_transform(_loc(Vector2(0,-38)),.055*sin(left*.17),Vector2.ONE*ratio)
	canvas.draw_texture_rect_region(ENERGY,Rect2(-size*.5,size),FX_RECTS[1],Color(1,1,1,alpha))
	canvas.draw_set_transform(Vector2.ZERO)
	fx=not quiet
	if fx:
		_light(0,Vector2(0,-3),Vector2(93,31),0.,alpha*.78)
		for i in [-1,1]:
			_wire(Vector2(-34,-42+i*16),Vector2(31,-42-i*16),alpha*.8,8.)
	canvas=null

func _guard(index:int):
	var m=duel.poses[index]
	var hd_guard:=MoHD.sentinel_slot(p,m)
	var present:bool=p.state in [ST.GUARD,ST.BLOCK] or w.lightning!=0
	if hd_guard<0 and not present:return
	_bind(p.x,p.face,p.y)
	if hd_guard>=0:
		var at:Vector2=m.hd_step.ward_foot
		MoHD.paint(canvas,0,hd_guard,_map(at.x,at.y),m.hd_step.ward_dir,Color(1,1,1,.88))
	else:
		var i:=8 if w.lightning>10 else 10 if p.state==ST.BLOCK else 4
		var floor_level:=323 if i==4 else 376
		_cel(PAIR,Rect2(i%4*362,305 if i==4 else 648,362,343 if i==4 else 438),Vector2(184,floor_level),Vector2(-32,0),.482,Color(1,1,1,.88))
	if w.lightning>0:_light(8,Vector2(62,-62),Vector2.ONE*(129.-w.lightning*3.),0,w.lightning/18.)


func _loc(where:Vector2)->Vector2:
	return _origin(where.x,where.y)

# Draw behind both fighters. World position is the centre of the bird, whereas
# JEWEL pins the jade clasp near the beak. Keep that offset on the flight axis.
func _plumage(i:int,size:float,pitch:float,tint:=Color.WHITE):
	var pin:Vector2=JEWEL[i]-Vector2(58,0)
	_cel(HAWK,Rect2(i%4*384,i/4*341,384,341),pin,Vector2.ZERO,size,tint,pitch)

func _companion(index:int):
	var bird=w.bird
	if fx and bird.burst>0:
		_bind(bird.burst_at.x,bird.burst_face,bird.burst_at.y)
		_shatter(bird.BURST_TICKS-bird.burst)
	if p.health<=0 or bird.state==bird.BROKEN or (w.cast and bird.state==bird.READY):return
	# A relay keeps the duel clock but spawns a fresh bird. Before its first
	# simulation step, sample the inherited phase instead of orbit(p, 0).
	var clock:=round_clock
	if p.has_meta(&"entrance_origin"):
		clock=int(p.get_meta(&"entrance_origin"))+bird.t
	var fresh:bool=bird.state==bird.READY and (w.seat<0 or bird.t==0)
	var at:Vector2i=bird.orbit(p,clock) if fresh and not p.has_meta(&"entrance_origin") else bird.pos
	_bind(at.x,p.face if w.seat<0 else bird.face,at.y)
	var age:int=bird.t
	if bird.state==bird.DIVE:
		_swoop(bird,age)
	elif bird.state==bird.REPAIR:
		_refit(index,age,bird.REPAIR_TICKS)
	else:
		# Bank into the return half of the ellipse. A running pilot carries the bird along.
		var way:int=(1-2*index)*(1 if clock%144<72 else -1)
		if p.has_meta(&"intro_bird"):way=p.face
		side=p.visual_facing if p.moving else way
		var beat:=age+index*11
		var i:int=FLAP[(beat/3)%FLAP.size()]
		var depth:=smoothstep(89.,111.,float(p.y-at.y))
		var size:=lerpf(.243,.207,depth)
		var pitch:=.075*sin(beat*TAU/24.)-.19*cos(clock*TAU/144.)*way*(1-2*index)
		if p.has_meta(&"intro_bird"):
			var age_on_stage:int=p.get_meta(&"intro_bird")
			if age_on_stage>=50 and age_on_stage<66:
				i=3
				pitch=-.03
		var hd_flight:=MoHD.kite_slot(p,beat)
		if hd_flight>=0:
			MoHD.paint(canvas,2,hd_flight,_loc(Vector2.ZERO),side,Color.WHITE.lerp(Color(.85,.93,1.),depth),pitch,size*ratio)
		else:
			_plumage(i,size,pitch,Color.WHITE.lerp(Color(.85,.93,1.),depth))
		_pilot_light(Vector2(58.*size,0).rotated(pitch),15.,.49+.17*sin(beat*.12))

func _swoop(bird,age:int):
	var cue:=smoothstep(0.,bird.LOCK,age)
	var flight:Vector2i=bird.target-bird.pos
	if age>bird.LOCK and bird.velocity!=Vector2i.ZERO:flight=bird.velocity
	var course:=Vector2(flight.x*side,flight.y).angle()
	var axis:=Vector2.RIGHT.rotated(course)
	var run:int=age-bird.LOCK
	var i:=8 if run<0 else 9 if run<2 else 10 if run<4 else 11
	var pitch:=lerpf(-.21,course,cue)
	# The folded gliding frame has its beak just above the jade clasp.
	if i==11:pitch+=.14
	var size:=lerpf(.225,.265,cue)
	if fx and run>0:
		var span:=minf(126.,float(run)*22.)
		_ink(5,-axis*15.,Vector2(398,194),Vector2(span,62.),course,.85)
	_plumage(i,size,pitch,Color(1.,1.+.18*cue,1.+.12*cue) if fx else Color.WHITE)
	_pilot_light(Vector2(58.*size,0).rotated(pitch),24.+26.*cue,.9)

func _shatter(age:int):
	var expand:=smoothstep(-4.,7.,age)
	var fade:=1.-smoothstep(4.,19.,age)
	_light(8,Vector2.ZERO,Vector2.ONE*(64.+84.*expand),-.18,fade)
	if age<6:_pilot_light(Vector2.ZERO,98.,1.-age/6.)
	if age<2:return
	var scatter:=smoothstep(0.,19.,age)
	_ink(8,Vector2(0,-9.*expand),Vector2(209,190),Vector2(100.,82.)*(.7+scatter),-.06*age,fade)
	for j in 3:
		var part:Rect2=PIECE_RECTS[1 if j==1 else 4]
		var drift:=Vector2.RIGHT.rotated(-2.86+j*1.32)*(9.+56.*scatter)
		drift.y+=.08*age*age
		_cel(PARTS,part,part.size*.5,drift,.034,Color(1,1,1,fade),j+.35*age)

# Mechanical glove in each stride cel, relative to the soles in drawing units.
const RUN_GLOVE:=[Vector2(-14,-39),Vector2(1,-39),Vector2(-20,-45),Vector2(35,-55),
	Vector2(40,-59),Vector2(27,-39),Vector2(-15,-47),Vector2(37,-56)]

func _refit(index:int,age:int,total:int):
	var lift:=total-24
	var rise:=smoothstep(lift,total,age)
	var seal:=smoothstep(95.,123.,age)
	if fx and age<lift:
		var motion=duel.poses[index]
		var cel:AtlasTexture=motion.texture()
		var stride:bool=motion.id>=0 and motion.id<RUN_GLOVE.size() and cel.atlas==motion.Extra
		if cel.atlas==MAGE or stride:
			var hand:=int(cel.region.position.x/192.)+4*int(cel.region.position.y/160.)
			var palm:Vector2=RUN_GLOVE[motion.id] if stride else Shot.PALM[hand]*GESTURE
			var start:=Vector2((p.x-ox)*side,p.y-oy)/ratio+Vector2(palm.x*motion.facing*side,palm.y)
			_wire(start,Vector2.ZERO,.73,17.)
			_pilot_light(start,19.,.75)
	# Lock the brass mechanism, then key the two feather vanes onto it.
	# Parts and the finished bird are physical sprites even in reduced FX mode.
	if seal<1.:
		var core:Rect2=PIECE_RECTS[1]
		_cel(PARTS,core,core.size*.5,Vector2.ZERO,.079,Color(1,1,1,1.-seal),-.045*age)
		for j in 2:
			var u:=smoothstep(8.+j*35.,48.+j*35.,age)
			if u<=0.:continue
			var wing:Rect2=PIECE_RECTS[4]
			var flank:=-1. if j==0 else 1.
			var joint:=Vector2(-6,flank*lerpf(34.,3.,u))
			var tilt:=flank*lerpf(1.8,-.26,u)+.2
			_cel(PARTS,wing,Vector2(433,166),joint,.056,Color(1,1,1,(1.-seal)*minf(1.,u*4.)),tilt)
	if seal>0.:
		var i:=0
		if age>=lift:i=FLAP[((age-lift)/3)%FLAP.size()]
		elif age>=lift-9:i=1 if age<lift-4 else 2
		_plumage(i,lerpf(.18,.23,rise),-.29*sin(PI*rise),Color(1,1,1,seal))
	if age<lift:
		var pulse:=sin(age*PI/35.)
		_pilot_light(Vector2.ZERO,26.+19.*pulse*pulse,.78)
	elif age<lift+9:_pilot_light(Vector2.ZERO,60.,1.-(age-lift)/9.)

func _draw_gesture(i:int):
	_cel(MAGE,Rect2(i%4*192,i/4*160,192,160),Vector2(96,147),Vector2(Shot.ROOT[i]*GESTURE,0),GESTURE)

func _bird_position(pos:Vector2)->Vector2:
	# Follow the smaller hand for launch, then join the fixed flight path before firing.
	return pos*lerpf(GESTURE,1.,smoothstep(14.,24.,test.t))

func _pilot_light(p:Vector2,w:float,alpha:float):
	if fx:_ink(6,p,Vector2(214,188),Vector2(w,w),.0,alpha)

func _kite():
	var k=test.eagle()
	if k.is_empty():return
	var i:int=k[0]
	var root:=_bird_position(k[1])
	var chest:Vector2=JEWEL[i]
	var s:float=k[2]
	var primed:=test.t in [30,31,32,33,39,40,49,50,51]
	canvas.draw_set_transform(_loc(root),0,Vector2(side,1)*ratio*s)
	canvas.draw_texture_rect_region(HAWK,Rect2(-chest,Vector2(384,341)),Rect2(i%4*384,i/4*341,384,341),Color(1.06,1.26,1.2) if primed and fx else Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO)
	if fx and test.t>=18 and test.t<55:
		_pilot_light(root,39 if primed else 20,.91 if primed else .5)
		if primed:
			var wingtip:Vector2=[Vector2(71,33),Vector2(75,33),Vector2(57,50),Vector2(89,10),Vector2(69,133),Vector2(119,222),Vector2(92,157),Vector2(49,64),Vector2(140,18),Vector2(79,53),Vector2(222,305),Vector2(90,129)][i]
			_pilot_light(root+(wingtip-chest)*s,34,.93)

func _ink(slot:int,center:Vector2,pin:Vector2,dims:Vector2,angle:float,alpha:float):
	var mult=dims*ratio/418.
	canvas.draw_set_transform(_loc(center),side*angle,Vector2(side,1)*mult)
	canvas.draw_texture_rect_region(FEATHER,Rect2(-pin,Vector2(418,418)),Rect2(slot%3*418,slot/3*418,418,418),Color(1.,1.,1.,alpha))
	canvas.draw_set_transform(Vector2.ZERO)

func _signal():
	if not fx or test.t<12 or test.t>53:return
	var point:Vector2=test.palm()*GESTURE
	if test.t>=14 and test.t<=18:return
	var eagle=test.eagle()
	if test.t>=22 and test.t<53 and not eagle.is_empty():
		var end:=_bird_position(eagle[1])
		var a:Vector2=end-point
		# Curled hand lets the filament go before the downward wrist flick.
		var strength:=.86 if test.t<35 or test.t>=45 else .4
		_ink(3,end,Vector2(398,195),Vector2(a.length()*1.14,24),a.angle(),strength)
	_pilot_light(point,32 if test.t in [12,24,34,35,51,52] else 21,.87)

func _projectiles():
	for m in test.missiles:
		var k:int=m.id
		var tip:Vector2=m.tip
		var angle:float=m.v.angle()
		var course:Vector2=m.v.normalized()
		var flown:float=tip.distance_to(m.origin)
		var length:float=minf([56.,54.,68.][k],flown+9.)
		var slot:int=[0,1,2][k]
		if fx and flown>length*.55:
			var trail:=minf(flown-length*.42,112. if k==2 else 87.)
			_ink(3+k,tip-course*length*.42,Vector2(398,194),Vector2(trail,67 if k!=2 else 74),angle,.97)
		_ink(slot,tip,Vector2([392,372,385][slot],222),Vector2(length,length*(1.8 if k==1 else 1.08)),angle,1.)
		_pilot_light(tip,21. if k<2 else 29.,.91)
	if not fx:return
	for imp in test.impacts:
		var age:int=test.t-imp[0]
		if age<0 or age>=15:continue
		var p:Vector2=imp[1]
		var k:int=imp[2]
		var target:int=imp[3]
		var power:=1.22 if k==2 else 1.
		if target==1:
			var span:float=61*power
			canvas.draw_set_transform(_loc(p),0,Vector2(side,1)*ratio)
			canvas.draw_texture_rect_region(SPARK,Rect2(-span*.42,-span*.5,span,span),Rect2(mini(3,age/3)*128,128,128,128),Color(1,1,1,1.-age/15.))
			canvas.draw_set_transform(Vector2.ZERO)
		if age<5:_pilot_light(p,82.*power,1.-age/7.)
		if target==0 and age>=1 and age<8:
			var wide:=power*(47+age*3)
			_ink(7,p,Vector2(78,198),Vector2(wide,wide),PI+imp[4]*.6,1.-age/9.)
		if age>=2:
			var size:=power*(46+age*3)
			var loc:=p+Vector2(-age*.83,-age*1.65+age*age*.075)
			if target==2:loc.y-=size*.21
			_ink(8,loc,Vector2(209,190),Vector2(size,size*.82),-.41,1.-age/15.)

func _cel(tex:Texture2D,rect:Rect2,pin:Vector2,root:Vector2,sc:float,col:Color=Color.WHITE,turn:float=0.):
	canvas.draw_set_transform(_loc(root),side*turn,Vector2(side,1)*sc*ratio)
	canvas.draw_texture_rect_region(tex,Rect2(-pin,rect.size),rect,col)
	canvas.draw_set_transform(Vector2.ZERO)

func _light(which:int,root:Vector2,span:Vector2,angle:=0.,opacity:=1.,pin:=Vector2(.5,.5)):
	if not fx or opacity<=0.:return
	var rect:Rect2=FX_RECTS[which]
	canvas.draw_set_transform(_loc(root),angle*side,Vector2(side,1)*ratio)
	canvas.draw_texture_rect_region(ENERGY,Rect2(-span*pin,span),rect,Color(1,1,1,opacity))
	canvas.draw_set_transform(Vector2.ZERO)

func _wire(begin:Vector2,end:Vector2,alpha:float,wide:=17.):
	if not fx or alpha<=0.:return
	var v:=end-begin
	if v.length()<3:return
	_ink(3,end,Vector2(397,194),Vector2(v.length()*1.12,wide),v.angle(),alpha)

func _key(keys:Array,at:int)->int:
	var i:=0
	for pair in keys:
		if at<pair[0]:break
		i=pair[1]
	return i

func _mage_pose()->int:
	if not seq.confirmed and t>=32:return _key([[0,9],[43,10],[52,11],[63,0]],t)
	if t>=32 and t<91:return test.cel()
	if not seq.ape and t>=91 and t<127:
		return _key([[91,9],[95,2],[101,10],[106,1],[115,3],[121,4]],t)
	return _key([[0,0],[4,1],[9,2],[13,3],[16,8],[20,9],[26,10],[30,1],
		[91,7],[94,8],[102,3],[105,8],[110,9],[113,7],[116,8],[122,10],[127,2],[134,3],
		[140,4],[146,6],[157,7],[166,8],[172,3],[307,10],[312,1],[320,11],[331,0]],t)

func _arm_position()->Vector2:
	var i:=_mage_pose()
	return (Vector2(Shot.ROOT[i],0)+Shot.PALM[i])*GESTURE

func _hero():
	if seq.confirmed and t>=191 and t<307:
		_cannon()
		return
	_draw_gesture(_mage_pose())
	if t>=4 and t<=29:_pilot_light(_arm_position(),26,.8)
	if t>32 and t<88 and seq.confirmed:_signal()
	if not seq.ape and seq.confirmed and t>=95 and t<=114:
		_pilot_light(_arm_position(),32.+14.*sin(t),1.-smoothstep(106,114,t))

func _gun_id()->int:
	return _key([[191,0],[213,1],[219,2],[225,3],[230,4],[235,5],[251,6],[258,5],
		[271,6],[278,5],[284,7],[290,3],[294,2],[297,1],[301,8]],t)

func _kick()->float:
	return -8.*maxf(0.,1.-absf(t-254.)/6.)-11.*maxf(0.,1.-absf(t-274.)/7.)

func _muzzle()->Vector2:
	var p:Vector2=[Vector2(57,-76),Vector2(48,-73),Vector2(53,-72),Vector2(65,-79),
		Vector2(83,-95),Vector2(98,-98),Vector2(80,-106),Vector2(75,-74),Vector2(24,-11)][_gun_id()]
	return p*GUNNER+Vector2(_kick(),0.)

func _cannon():
	var i:=_gun_id()
	var off:=Vector2([249,242,249,243,228,234,240,222,253][i],[316,318,318,317,317,317,327,327,331][i])
	_cel(BARREL,Rect2(i%3*512,i/3*341,512,341),off,Vector2(_kick(),0),.394*GUNNER)

func _spider():
	if t<10 or t>=208 or (not seq.confirmed and t>=61):return
	var u:=clampf((t-10.)/15.,0.,1.)
	var loc:=Vector2(lerpf(49.*GESTURE,400.,u),-56.*GESTURE*(1.-u)-4.*u*(1.-u)*69.)
	var j:=_key([[0,0],[12,1],[25,2],[29,3],[46,2],[56,0],[138,2],[152,3],[204,2]],t)
	if not seq.confirmed and t>34:
		var v:=smoothstep(38,61,t)
		loc+=Vector2((41.*GESTURE-400.)*v,-4*v*(1-v)*73)
		j=1 if v>0. else 0
	var sc:=.34 if t<50 else .28
	if not seq.confirmed and t>48:sc*=1.-smoothstep(52,61,t)
	_shadow(loc.x,loc.y,105)
	_cel(PAIR,Rect2(j*362,0,362,305),Vector2(185,265),loc,sc)
	if t<32:_wire(_arm_position(),loc+Vector2(0,-32),.7)
	if t>27 and t<81 and seq.confirmed:_wire(loc+Vector2(0,-32),Vector2(TRAP,-9.),.76)

func _trap(back:bool):
	if t<19 or t>=151:return
	var grow:=smoothstep(19.,31.,t)
	var fade:float=1.-smoothstep(32.,43.,t) if not seq.confirmed else 1.-smoothstep(95.,143.,t)
	if back:_light(0,Vector2(TRAP,-4),Vector2(185.,57.)*grow,0.,fade)
	elif seq.confirmed:
		var release_at:=95. if seq.ape else 145.
		var twist:=0. if seq.ape else smoothstep(92.,108.,t)
		var hold:=1.-smoothstep(release_at-17.,release_at,t)
		_light(1,Vector2(seq.x,-44),Vector2(100.+6*sin(t*.24)-twist*25.,84.-twist*8.),.12*twist,.80*hold)
		if not seq.ape and t>=90 and t<140:
			var knot:=Vector2(seq.x-25.,-48.)
			_wire(_arm_position(),knot,hold*.84,22)
			_pilot_light(knot,31.,hold*.82)
	elif seq.mode==2 and t>=31 and t<=39:
		_pilot_light(Vector2(TRAP-28,-66),90,1.-(t-31.)/9.)

func _bird_action():
	if not seq.confirmed:return
	if t<=90:
		_kite()
	elif t<215:
		var v:=smoothstep(90,144,t)
		var pos:=Vector2(184.-127.*v,-242.+54.*v+3.*sin(.28*t))
		var j:int=[7,3,4,5,6,7][(t-91)/4%6]
		_cel(HAWK,Rect2(j%4*384,j/4*341,384,341),JEWEL[j],pos,.34)
	if t<116:
		_rain()
		_projectiles()

func _rain():
	# Six escorts behind each real projectile. They do not create extra strikes.
	if not fx:return
	for m in test.missiles:
		var path:Vector2=m.aim-m.origin
		var u:float=clampf(m.tip.distance_to(m.origin)/path.length(),0.,1.)
		for j in 6:
			var flank:float=-1. if j<3 else 1.
			var n:int=j%3
			var along:=path.normalized()
			var across:=along.orthogonal()*flank
			var pos:Vector2=m.origin+across*(10.+9.*n)-along*(6.+3.*n)
			var end:Vector2=m.aim+across*(9.+10.*n)
			var progress:float=clampf(u*(1.+.15*n)-.048*n,0.,1.)
			var arc:=13.+5.*n
			var at:=pos.lerp(end,progress)+across*arc*sin(PI*progress)
			var angle:=(end-pos+across*arc*PI*cos(PI*progress)).angle()
			var size:float=(37.-n*3.)*smoothstep(0.,.22,progress)
			var alpha:=.94*(1.-smoothstep(.75,1.,progress))
			if size<2. or alpha<.03:continue
			_ink(3,at,Vector2(398,194),Vector2(size*1.65,21),angle,alpha*.66)
			_ink(0,at,Vector2(392,222),Vector2(size,size*1.08),angle,alpha)

func _suspension():
	if not fx or not seq.confirmed or t<153 or t>=255:return
	var u:=smoothstep(153,168,t)*(1.-smoothstep(247,255,t))
	var core:=Vector2(seq.x,seq.y-55.)
	var anchor:=Vector2(400,-30).lerp(_muzzle(),smoothstep(209,232,t))
	var tilt:=.63+.04*sin((t-168.)*.146)
	for s in [-1.,1.]:
		var knot:=core+Vector2(0.,s*23.).rotated(tilt)
		_wire(anchor+Vector2(s*5,0),knot,.88*u,28.)
		_pilot_light(knot,23.,u*.79)
	_light(1,core,Vector2(79.,64.+4.*sin(t*.18)),tilt,.64*u)

func _guardian():
	if not seq.confirmed or t<119 or t>=213:return
	var u:=smoothstep(119.,130.,t)
	var slot:=_key([[0,4],[134,5],[140,6],[145,7],[149,8],[154,9],[165,10],[171,11]],t)
	var raise:=smoothstep(154,172,t)
	var root:=Vector2((237. if seq.ape else 213.)+24.*raise*(0 if seq.ape else 1),-260.*(1.-u))
	_shadow(root.x,root.y,214)
	var y0:=305 if slot<=7 else 648
	var h:=343 if slot<=7 else 438
	var feet:int=[323,321,321,321,376,377,377,375][slot-4]
	_cel(PAIR,Rect2(slot%4*362,y0,362,h),Vector2(184,feet),root,.586)
	if t>=135 and t<145:
		var pin:Vector2=Vector2(23,-119) if slot==5 else Vector2(20,-91)
		_light(4,root+pin,Vector2.ONE*(25.+3.*(t-135)),0.,.8)
	if t>=130 and t<137:_pilot_light(Vector2(root.x+62,-12),61,1.-(t-130.)/7.)

func _ape():
	if not seq.ape:return
	if t>=207:
		if t>=293:_restore_ape()
		return
	var loc:=Vector2(-126,0)
	var i:=1 if t>23 else 0
	if seq.confirmed and t>=65:
		if t<94:
			var f:=clampf((t-72.)/22.,0.,1.)
			loc=Vector2(-126+374*f,-15*f-4.*f*(1.-f)*132.)
			i=_key([[65,4],[73,2],[76,3],[83,7],[87,5],[93,6]],t)
		elif t<120:
			i=_key([[94,6],[97,7],[100,4],[103,5],[105,6],[108,7],[111,4],[114,5],[116,6]],t)
			loc=Vector2(248.+8.*smoothstep(96,105,t)+8.*smoothstep(108,116,t),-15.+13.*smoothstep(95,102,t)-30.*smoothstep(108,116,t))
		else:
			var f:=smoothstep(120,132,t)
			i=_key([[120,7],[128,8],[141,0],[155,9],[168,1],[196,8]],t)
			loc=Vector2(264-151*f,-32*(1-f)-4*f*(1-f)*27)
	_shadow(loc.x,loc.y,138)
	_cel(APE,Rect2(i%4*362,i/4*362,362,362),Vector2(183,EARS[i]),loc,.37)
	if seq.confirmed and fx and t>=80 and t<=116:_wire(_arm_position(),loc+Vector2(0,-36),.53)

func _restore_ape():
	# During recovery the brass wrist coupling deploys back into the living partner.
	var f:=clampf((t-293.)/20.,0.,1.)
	var anchor:=Vector2(lerpf(38.*GUNNER,-126.,f),-67.*GUNNER*(1.-f)-4.*f*(1.-f)*98.)
	var emerge:=smoothstep(298,305,t)
	if t<305:
		var r:Rect2=PIECE_RECTS[1]
		_cel(PARTS,r,r.size*.5,anchor,.081,Color(1,1,1,1.-emerge),-f*4.)
	if t<308:
		_wire(_arm_position() if t>=307 else _muzzle(),anchor,.7*(1.-smoothstep(299,308,t)))
		_pilot_light(anchor,47.,1.-smoothstep(301,308,t))
	if t<299:return
	var pose:=_key([[299,2],[305,3],[309,7],[313,8],[318,9],[326,0]],t)
	var toe:=anchor+Vector2(0.,36.*(1.-f))
	_shadow(toe.x,toe.y,128.*emerge)
	_cel(APE,Rect2(pose%4*362,pose/4*362,362,362),Vector2(183,EARS[pose]),toe,.37*emerge)

func _hit_light():
	if not seq.confirmed or not fx:return
	for h in seq.hits:
		var age:int=t-h[1]
		if age>13:continue
		var p:Vector2=h[2]
		if h[0]=="悟巧" or h[0]=="封阵":
			var size:=52.+age*3
			_pilot_light(p,size,clampf(1.-age/8.,0.,1.))
			if h[0]=="悟巧":_light(5,p,Vector2(size*.63,size*.55),.28,clampf(1.-age/9.,0.,1.),Vector2(.12,.5))
		if h[0]=="撼山":
			var f:=clampf(age/5.,0.,1.)
			_light(8,Vector2(p.x,-13.-f*11.),Vector2(81.+f*68.,36.+f*29.),0.,.92*(1.-smoothstep(3.,11.,age)))
			_ink(8,Vector2(p.x,-11.-f*12.),Vector2(207,186),Vector2(104.+67.*f,38.+13.*age),-.025,.85*(1.-smoothstep(1,11,age)))
			_pilot_light(p,87.,clampf(1.-age/7.,0.,1.))

func _assembly():
	if not seq.confirmed or t<199 or t>250:return
	var pins:=[Vector2(36,-72),Vector2(39,-70),Vector2(53,-75),Vector2(26,-73),Vector2(34,-107),Vector2(99,-98)]
	var starts:=[205,207,211,214,215,218]
	for j in 6:
		var d:int=Sequence.LOCKS[j]
		if t<starts[j] or t>d+4:continue
		var p:Vector2=pins[j]*GUNNER
		if t>=d:
			_pilot_light(p,42.,1.-(t-d)*.2)
			continue
		var f:float=float(t-starts[j])/(d-starts[j])
		var start:Vector2=Sequence.RETURN[j]
		if not seq.piece(j):start=Vector2(-6,-57)*GUNNER
		var at:=start.lerp(p,f)+Vector2(0.,-sin(f*PI)*[68.,25.,76.,113.,39.,128.][j])
		if not seq.piece(j):at=start.lerp(p,f)
		var r:Rect2=PIECE_RECTS[j]
		_wire(p,at,.77,20)
		var w:float=lerpf([51.,46.,76.,54.,82.,38.][j],[25.,25.,59.,21.,41.,24.][j],f)
		if not seq.piece(j):w=21.
		_cel(PARTS,r,r.size*.5,at,w/r.size.x,Color.WHITE,(1.-f)*[4.,1.3,-.9,3.7,.8,4.8][j]-.18)
		_pilot_light(at,w*.5,.57)

func _rings():
	if not seq.confirmed or t<229 or t>249:return
	var mouth:=_muzzle()
	var axis:=mouth.direction_to(Vector2(366,-173))
	for j in 4:
		var snap:int=Sequence.RATCHETS[j]
		var u:=smoothstep(snap-9,snap,t)
		if u==0. or t>snap+2:continue
		var p:=mouth+axis*(9.+(48.+j*11.)*(1.-u))
		var a:=smoothstep(snap-9,snap-6,t)*(1.-smoothstep(snap,snap+3,t))
		var width:=14.+8.*(1.-u)
		_light(3,p,Vector2(width,43.+17.*(1.-u)),axis.angle(),a)
		if t>=snap:_pilot_light(p,41.,a*.8)

func _shotlight():
	if not seq.confirmed or t<230 or t>297:return
	var mouth:=_muzzle()
	var strike:=Vector2(366,-173)
	var beam:=strike-mouth
	var rotation:=beam.angle()
	if t<FIRE:
		var u:=smoothstep(230.,251.,t)
		var size:=17.+58.*u
		_light(4,mouth,Vector2.ONE*size,t*.135,.66+.34*u)
		_pilot_light(mouth,1.2*size,.7)
		return
	if t<279:
		var span:=1.55*beam.length()*clampf((t-FIRE+1.)/6.,0.,1.)
		var fall:=1.-smoothstep(271.,279.,t)
		var height:float=(67.+14.*sin((t-FIRE)*1.91))*fall
		var frame:=6+int((t-FIRE)/3)%2
		if fx:
			_light(frame,mouth,Vector2(span,height if frame==6 else height*1.23),rotation,fall,Vector2(.015,.5))
			_light(5,mouth,Vector2(120.,104.)*fall,rotation,.92*fall,Vector2(.09,.5))
			_pilot_light(mouth,85*fall,.95)
		else:
			# The damaging core remains visible in motion review with decorative effects off.
			var r:Rect2=FX_RECTS[6]
			canvas.draw_set_transform(_loc(mouth),side*rotation,Vector2(side,1)*ratio)
			canvas.draw_texture_rect_region(ENERGY,Rect2(0,-9,span,18),r)
			canvas.draw_set_transform(Vector2.ZERO)
	if t>=255 and t<271:
		_light(4,strike,Vector2.ONE*(61+9*cos(t*.77)),t*.13,.8)
	if t>=271:
		var u:=clampf((t-271.)/21.,0.,1.)
		var width:=110.+108.*(1.-pow(1.-u,3.))
		_light(8,strike,Vector2.ONE*width,-.18,1.-smoothstep(.25,1.,u))
		_pilot_light(strike,width*1.13,1.-smoothstep(0.,.56,u))
		if fx:_ink(8,strike,Vector2(207,186),Vector2.ONE*(141.+191.*u),.22,1.-u)

func _panel():
	if not seq.confirmed or t<175 or t>=205:return
	var k:=t-175
	var ph:=0 if k<10 else 1 if k<19 else 2
	var phase_t:int=k-[0,10,19][ph]
	var f:=minf(smoothstep(-1,4,k),1.-smoothstep(25,30,k))
	var half:=147.*f
	var middle:=334.-k*.24
	var dy:float=-side*41.
	var rect=Rect2(0,[5,348,690][ph],1536,328)
	var corners=PackedVector2Array([Vector2(-8,middle-half-dy),Vector2(1288,middle-half+dy),Vector2(1288,middle+half+dy),Vector2(-8,middle+half-dy)])
	var across:=.025*phase_t/10.
	var uv=PackedVector2Array()
	var edge=PackedVector2Array()
	for j in 4:
		var u:float=[0.,1.,1.,0.][j]
		var v:float=[0.,0.,1.,1.][j]
		if side<0:u=1.-u
		uv.append(Vector2(lerpf(across,1.-across,u),(rect.position.y+rect.size.y*lerpf(.5-.49*f,.5+.49*f,v))/1024.))
		edge.append(corners[j]+Vector2(0.,(-3 if j<2 else 3)))
	canvas.draw_colored_polygon(edge,Color("311a0d"))
	canvas.draw_colored_polygon(corners,Color.WHITE,uv,STRIP)
	if k>=19:
		var lightpos=Vector2(640+side*(240.-phase_t*29.),273.+phase_t*7.)
		var width:=72.+23.*sin(k)
		canvas.draw_texture_rect_region(FEATHER,Rect2(lightpos-Vector2.ONE*width*.5,Vector2.ONE*width),Rect2(0,836,418,418),Color(1.,.92,.57,f))
