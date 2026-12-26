extends RefCounted
## 孤关照雪 · body and lance use combat ticks. Free snow continues through the hit stop.
## The path belongs to the drawing pose. Nothing here advances the duel or its RNG.
const Reveal = preload("res://scripts/characters/yanchi/reveal.gd")
const Rig = preload("res://scripts/characters/yanchi/spear_rig.gd")
const Rules = preload("res://scripts/characters/yanchi/rules.gd")
enum { WINGS, EDGE, GLACIER, ICE, PLUME, STAR, POINT }
const CEL := [
	Rect2(2,2,380,380), Rect2(386,2,380,380), Rect2(2,386,380,380),
	Rect2(386,386,188,188), Rect2(578,386,188,188), Rect2(386,578,130,130),
	Rect2(520,600,246,92),
]
const GOLD := Color(1.5,1.11,.56)
const COLD := Color(1.07,1.17,1.26)
const LANE := float(Rules.DROP_X)
static var atlas:Texture2D
static var storm:Texture2D
var origin:Vector2
var face:int
var step:int
var path:=PackedVector2Array()
var start:=0
var far_side:=PackedByteArray()
var run_path:=PackedVector2Array()
var run_cels:=PackedInt32Array()
# Store only the most recent released sweep. Its afterglow stays in world space.
const SWEEP_FADE := 5
var release_at := Vector2.ZERO
var release_tick := -1
var wind_clock:=0.
var held:=0.
const Display = preload("res://scripts/characters/xuanling/motion.gd")

# Sample the same fist pivot, shortening and perspective as the physical spear.
# Coordinates are world-space so a chip released on a previous tick stays behind.
func track(p,rig:Rig,cel:int)->void:
	var t:=Rules.combo_time(p)
	var body:=Vector2(Display.display_x(p.x,p.right_wall)+rig.shift,p.y)
	if t>=7 and t<=14:
		if t==7:
			run_path.clear()
			run_cels.clear()
		if t-7==run_path.size():
			run_path.append(body)
			run_cels.append(cel)
	if t<Rig.START or t>=Rig.END:return
	if t==Rig.START:release_tick=-1
	if (t-Rig.START+1)%Rules.GAP==0:
		release_at=body+Vector2(0,280)
		release_tick=t
	if t==Rig.START or t<start or t>start+path.size():
		start=t
		path.clear()
		far_side.clear()
	var tip:=rig.grip+Vector2(.5,.5)+Vector2.from_angle(rig.angle)*rig.ahead
	var world:=body+tip*Vector2(p.face,1)
	if t==start+path.size():
		path.append(world)
		far_side.append(int(rig.behind))
	else:
		path[t-start]=world
		far_side[t-start]=int(rig.behind)

func _setup(c:CanvasItem,at:Vector2,side:int)->void:
	origin=at
	face=side
	if atlas==null:atlas=load("res://assets/characters/yanchi/plume.webp")
	var mobile:=c.get_node_or_null("/root/MobileDisplay")
	step=1
	if mobile:
		if not mobile.options.particles:step=0
		elif mobile.options.quality==1:step=2

func _paint(c:CanvasItem,id:int,at:Vector2,size:Vector2,alpha:float,angle:=0.,tint:=Color.WHITE)->void:
	if alpha<.015:return
	c.draw_set_transform(origin+Vector2(at.x*face,at.y),angle*face,Vector2(face,1))
	c.draw_texture_rect_region(atlas,Rect2(-size*.5,size),CEL[id],Color(tint,alpha))

func _reveal(c,id:int,at:Vector2,size:Vector2,alpha:float,mode:int,front:float,erase:float,angle:=0.)->void:
	if alpha<.015:return
	c.draw_set_transform(origin+at*Vector2(face,1),angle*face,size*Vector2(face,1))
	Reveal.draw(c,atlas,CEL[id],mode,alpha,front,erase)

# Rotate the source arc in its own plane, then project it. The bright edge
# always leads, even on the return half of a flat waist or crown turn.
func _arc(c,at:Vector2,span:Vector2,head:float,direction:int,length:float,alpha:float,bank:=0.,depth:=0,wear:=-.04)->void:
	if alpha<.015 or length<.05:return
	var a:=head-direction*Reveal.ARC_HEAD
	var basis:=Transform2D(bank*face,Vector2(face,1),0.,origin+at*Vector2(face,1))
	var project:=Transform2D(0.,span,0.,Vector2.ZERO)
	var spin:=Transform2D(a,Vector2(1,direction),0.,Vector2.ZERO)
	c.draw_set_transform_matrix(basis*project*spin)
	Reveal.draw(c,atlas,CEL[EDGE],Reveal.ARC,alpha,length,wear,depth,Vector2(spin.x.y,spin.y.y))

static func _pulse(t:float,a:float,b:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(b,d,t))

# A small deterministic variation per painted fleck. No global random state.
static func _v(i:int)->float:
	return float((i*73+i*i*11+23)%503)/503.

func _chip(c:CanvasItem,i:int,at:Vector2,size:float,alpha:float,dir:float)->void:
	if i%9==0:
		_paint(c,STAR,at,Vector2.ONE*size*1.3,alpha,dir,GOLD)
	elif i%7==0:
		_paint(c,PLUME,at,Vector2.ONE*size*1.6,alpha,dir+.55)
	else:
		_paint(c,ICE,at,Vector2.ONE*size,alpha,dir+.84,COLD)

# The existing freeze countdown is authoritative, including for network catch-up.
# Drawing twice or waiting for a packet cannot advance a trail.
func _clock(c,p,t:int)->void:
	held=0.
	wind_clock=t
	if p.confirmed and p.hits>0:
		for i in range(p.hits-1):
			wind_clock+=Rules.CONTACT_STOPS[i]*.65
		var stop:int=Rules.CONTACT_STOPS[p.hits-1]
		held=stop-clampi(c.duel.freeze,0,stop) if p.age==p.last_hit else stop
		wind_clock+=held*.65
	elif not c.cinematic.is_empty() and c.players[c.cinematic.player]==p:
		var u:float=float(c.cinematic.age)/maxi(1,c.cinematic.total)
		wind_clock=lerpf(-21.,-9.,u) if c.cinematic.phase==&"slow" else lerpf(-9.,0.,u)

# Slow motion stretches the opening. Use its own ticks, and include the
# frozen ticks of the final impact in the exit without advancing combat.
func _sky(c,p,t:int,recovery:float)->void:
	var opening:=smoothstep(-13.,-1.,t)
	if not c.cinematic.is_empty() and c.players[c.cinematic.player]==p:
		opening=smoothstep(0.,12.,c.cinematic.age) if c.cinematic.phase==&"slow" else 1.
	var opacity:=opening*(.28+.27*smoothstep(1.,14.,t)+.22*smoothstep(74.,91.,t))
	if p.confirmed:
		if t>=Rules.SLAM_T:
			var elapsed:=float(t-Rules.SLAM_T)+held
			opacity*=1.-smoothstep(4.,22.,elapsed)
		opacity*=recovery
	else:
		opacity*=1.-smoothstep(0.,Rules.LAUNCH_WINDOW,t)
	if opacity<.01:return
	if storm==null:storm=load("res://assets/characters/yanchi/squall.webp")
	var z:float=c.camera_zoom
	c.draw_set_transform(-c.position/z,0.,Vector2.ONE/z)
	var gust:=Vector2(11.*face*sin(wind_clock*.041),6.*cos(wind_clock*.06))
	c.draw_texture_rect(storm,Rect2(Vector2(-16,-9)+gust,Vector2(672,378)),false,Color(1,1,1,opacity))
	if step==0:return
	var save:=origin
	origin=(Vector2(320,180)-c.position)/z
	# Distant snow runs across the stage, then falls with the last thrust.
	var fall:=smoothstep(83.,96.,t)
	var rush:=smoothstep(8.,20.,wind_clock)
	var wind:=Vector2(3.*wind_clock+53.*rush-2.6*maxi(0,t-85),1.1*wind_clock+6.*maxi(0,t-85))
	for i in range(0,42,step):
		var xy:=Vector2(673*_v(i+15),410*_v(i+63))+wind*(.5+_v(i+98))
		xy=Vector2(fposmod(xy.x,673.)-336.,fposmod(xy.y,410.)-205.)/z
		var size:=1.9+4.2*_v(i+72)
		_chip(c,i,xy,size,opacity*(.46+.54*_v(i+33)),.26+fall*1.23)
	origin=save

func perform(c,p,pose,rear:bool)->void:
	var t:=Rules.combo_time(p)
	if not p.confirmed and t>Rules.LAUNCH_WINDOW:return
	_setup(c,pose.origin,p.face)
	_clock(c,p,t)
	var recovery:=1.-smoothstep(Rules.ULT_END-4.,Rules.ULT_END+1.,p.age)
	if rear:_sky(c,p,t,recovery)
	if t<6:_raise(c,p,pose,rear,t)
	if not p.confirmed:return
	if t>=5 and t<22:_rush(c,pose,rear,t)
	if t>=Rig.START and t<Rig.END+6:_spin(c,p,pose,rear,t)
	if t>=Rig.END:_dive(c,pose,rear,t)
	if pose.landing_age>=0:_land(c,pose,rear,p.age-pose.landing_age,recovery)

func _raise(c,p,pose,rear:bool,t:int)->void:
	var reach:float=p.moves[5].reach
	var draw_in:=smoothstep(-20.,-1.,wind_clock)
	var lift:=smoothstep(-8.,.5,wind_clock)
	var tip:=Vector2(41,-11).lerp(Vector2(reach-13,-54),lift)
	var force:=_pulse(wind_clock,-8.,0.,7.)
	var peel:=smoothstep(0.,7.,wind_clock)
	if not p.confirmed and t>0:force*=1.-smoothstep(1.,5.,t)
	if rear:
		pose.brush(c,6,Vector2(reach*.48,-39),Vector2(reach*1.21,68),force,-.24,Reveal.RISE,1.28*lift,peel-.18)
		_arc(c,Vector2(13,-49),Vector2(143,104),1.13-2.48*lift-.9*peel,-1,.09+lift*.99-.6*peel,.96*force)
		pose.brush(c,9,Vector2(-7,-4),Vector2(157,21),.68*_pulse(t,-12,-4,3),0.,Reveal.OUTWARD,1.29*draw_in,peel-.18)
		if step>0:
			for i in range(0,38,step):
				var u:=fposmod(draw_in+_v(i),1.)
				var point:=Vector2(-112+_v(i+38)*214,-8-91*_v(i+53))
				var at:=point.lerp(tip,u*u)+Vector2(0,7*sin(PI*u))
				_chip(c,i,at,4.+9.*_v(i+10),sin(PI*u)*_pulse(t,-12,-4,4),(tip-at).angle())
	else:
		_paint(c,STAR,tip,Vector2(24,30),.88*draw_in*(1.-smoothstep(0.,4.,t)),.08)

func _rush(c,pose,rear:bool,t:int)->void:
	var elapsed:=float(t)+(.8*held/Rules.CONTACT_STOPS[1] if t==14 else 0.)
	var surge:=_pulse(elapsed,7,14,22)
	var wake:=.08+1.15*smoothstep(8.,15.,elapsed)
	var peel:=-.22+1.25*smoothstep(14.,22.,elapsed)
	if rear:
		pose.brush(c,4,Vector2(-59,-27),Vector2(128,54),_pulse(t,5,10,16),0.,Reveal.TO_LEFT,1.25*smoothstep(5.,11.,t),-.2+smoothstep(10.,16.,t))
		if t>=9 and t<20:
			for j in range(run_path.size()):
				var age:=float(t-7-j)+(.42*held if t>=14 else 0.)
				if age<=0. or age>=6.:continue
				var stamp:=run_path[j]+Vector2(0,280)
				var reveal:=smoothstep(8.,10.,t)*smoothstep(5.,16.,stamp.distance_to(origin))
				if reveal<.01:continue
				pose.rush_echo(c,stamp,run_cels[j],.38*reveal*(1.-smoothstep(0.,6.,age)))
		pose.brush(c,10,Vector2(-44,-24),Vector2(319,38),surge,0.,Reveal.TO_LEFT,wake,peel)
		_reveal(c,POINT,Vector2(-29,-24),Vector2(219,47),surge,Reveal.TO_RIGHT,wake+.09,peel,PI)
		if step>0:
			for i in range(0,34,step):
				var u:=fposmod(wind_clock*.068+_v(i),1.)
				var band:=smoothstep(peel,peel+.20,u)*(1.-smoothstep(wake-.2,wake,u))
				var at:=Vector2(70-255*u,-24+98*(_v(i+64)-.5))
				var span:=21+65*_v(i+108)
				_paint(c,POINT,at,Vector2(span,3+5*_v(i+31)),surge*.78*band,PI,COLD)
	else:
		_reveal(c,POINT,Vector2(49,-24),Vector2(97,14),.9*surge,Reveal.TO_RIGHT,wake+.2,peel,PI)
		_paint(c,STAR,Vector2(76,-24),Vector2(25,31),surge,.18,GOLD)

func _spin(c,p,pose,rear:bool,t:int)->void:
	var power:=smoothstep(Rig.START-1,Rig.START+1,t)*(1.-smoothstep(Rig.END-1,Rig.END+SWEEP_FADE-1,t))
	var style:=(t-Rig.START)/Rules.GAP
	var beat:=(t-Rig.START)%Rules.GAP
	# Let the old arc turn past the release point as the new one catches up.
	# Only the painted light overlaps. The spear and hands are always opaque.
	var tail:=t-release_tick
	if style>0 and tail>0 and tail<SWEEP_FADE and release_tick>=Rig.START:
		var offset:=(release_at-origin)*Vector2(face,1)
		var trail:=1.-smoothstep(0.,SWEEP_FADE,tail)
		_orbit(c,pose,rear,style-1,Rules.GAP-1,trail,offset,tail)
	if t<Rig.END:
		var enter:=smoothstep(-1.,1.,beat)
		_orbit(c,pose,rear,style,beat,enter)
	if rear and step>0:_shed(c,p,t,power)
	_ribbon(c,t,rear,power)
	if t<Rig.END and rear==pose.rig.behind:
		var angle:float=pose.rig.angle
		var at:Vector2=pose.rig.grip+Vector2(.5,.5)+Vector2.from_angle(angle)*pose.rig.ahead
		var tip:=power*(1.-smoothstep(Rig.END-2.,Rig.END,t))
		_paint(c,STAR,at,Vector2.ONE*(24.+7.*_pulse(beat,7.,12.,15.)),tip,angle+.2)
		_paint(c,POINT,at-Vector2.from_angle(angle)*8,Vector2(33,11),tip,angle+PI)

const CENTERS:=[Vector2(11,-32),Vector2(0,-28),Vector2(-6,-35),Vector2(0,-55)]
const SPANS:=[Vector2(135,135),Vector2(184,52),Vector2(159,127),Vector2(182,62)]
func _orbit(c,pose,rear:bool,style:int,beat:int,opacity:float,offset:=Vector2.ZERO,tail:=0)->void:
	var flat:=style in [1,3]
	if not rear and not flat:return
	var direction:=1 if style in [1,2] else -1
	var turn:=Rig.turn_at(style,beat)
	var center:Vector2=CENTERS[style]
	var axes:Vector2=SPANS[style]
	var bank:float=[0.,-.08,.0,.12][style]
	var depth:=(-1 if rear else 1) if flat else 0
	# The projection is driven by the sampled tip, including foreshortening.
	var head:=direction*turn
	var index:=Rig.START+style*Rules.GAP+beat-start
	if index>=0 and index<path.size():
		var tip:=(path[index]+Vector2(0,280)-origin)*Vector2(face,1)-offset-center
		var aim:=(tip.rotated(-bank)/axes).angle()
		head+=clampf(angle_difference(head,aim),-.41,.41)
	var follow:=0.
	if beat==Rules.GAP-2:
		follow=held/float(Rules.CONTACT_STOPS[style+2])
	head+=direction*(.10*follow+.14*tail)
	var speed:=turn-Rig.turn_at(style,maxi(0,beat-1))
	var bite:=_pulse(beat,7.,12.,15.)
	var span:=axes*(.85+.12*sin(PI*minf(beat/12.,1.))+.20*bite)
	var length:=minf(.17+turn/PI, .55+.48*speed+.25*bite)
	length-=.11*follow+.125*tail
	var strength:=(.77+.23*bite)*opacity*(1. if rear else .85)
	var at:=offset+center
	_arc(c,at,span,head,direction,length,strength,bank,depth)
	# A delayed second stroke rolls inward at the crown. The back pass unrolls
	# a sideways figure-eight as the lance passes from hand to hand.
	if style==3:
		_arc(c,at+Vector2(0,2),span*.76,head-direction*.46,direction,length-.16,.60*strength,-.035,depth)
	elif style==1:
		_arc(c,at+Vector2(0,3),span*.84,head-.32,direction,length-.24,.46*strength,.035,depth)
	elif style==2:
		pose.brush(c,8,at,Vector2(164,75),.64*opacity,.52*sin(turn),Reveal.TO_RIGHT,1.3*smoothstep(1.,11.,beat),-.18+smoothstep(8.,17.,beat+tail))
	elif style==0 and rear:
		_arc(c,at,span*.74,head+.42,direction,length-.17,.42*strength)

# A tapered wake follows the actual tip through foreshortening and hand changes.
# Each segment belongs to the same depth layer as its leading sample.
func _ribbon(c,t:int,rear:bool,power:float)->void:
	var n:=t-start
	for lag in 4:
		var j:=n-lag
		if j<1 or j>=path.size() or bool(far_side[j])!=rear:continue
		var v:=(path[j]-path[j-1])*Vector2(face,1)
		var span:=v.length()
		if span<3. or span>61.:continue
		var pos:=((path[j]+path[j-1])*.5+Vector2(0,280)-origin)*Vector2(face,1)
		var strength:=(1.-lag*.23)*clampf(span/22.,.38,1.)
		_paint(c,POINT,pos,Vector2(span*1.46,4.+12.*strength),.88*power*strength,v.angle()+PI,COLD)

func _shed(c,p,t:int,power:float)->void:
	# Chips leave along the instantaneous tangent, not the spear shaft.
	for age in range(1,9):
		var n:=t-age-start
		if n<1 or n>=path.size():continue
		var v:=(path[n]-path[n-1])*Vector2(face,1)
		var at:=(path[n]+Vector2(0,280)-origin)*Vector2(face,1)
		var fade:=power*(1.-smoothstep(2.,9.,age))
		for j in range(0,5,step):
			var i:=n*5+j
			var a:=v.angle()+(_v(i+14)-.5)*1.23
			var drift:=age+.45*held*(1.-smoothstep(0.,5.,p.age-p.last_hit))
			var dist:=drift*(1.4+7.*_v(i+16))
			var pos:=at+Vector2.from_angle(a)*dist+Vector2(0,.13*age*age)
			_chip(c,i,pos,4.+11.*_v(i),fade,a+.04*age)

func _dive(c,pose,rear:bool,t:int)->void:
	if t>Rules.SLAM_T+2:return
	var end_phase:=float(t)
	if t==Rules.SLAM_T:
		end_phase+=held/float(Rules.CONTACT_STOPS[-1])
	# Spend the seventh hit stop opening the primaries, then hold the full
	# silhouette at the apex. Only the feather clock uses these four ticks.
	var wing_time:=float(t)
	if t==Rules.SLAM_T-Rules.GAP:wing_time+=held
	elif t>Rules.SLAM_T-Rules.GAP:wing_time+=Rules.CONTACT_STOPS[-2]
	var wings:=smoothstep(74.,81.,wing_time)*(1.-smoothstep(96.,99.,end_phase))
	var stab:=_pulse(end_phase,90,97,100)
	var x:=LANE
	if rear and t<85:
		# Let the slash travel from behind the shoulder through the seventh contact.
		var arc:=smoothstep(73.,84.,t)
		var bank:=lerpf(3.35,6.02,arc)
		var follow:=Vector2(cos(bank)*48.,-38.+sin(bank)*23.)
		_paint(c,POINT,follow,Vector2(57.,10.),_pulse(t,72,80,85)*.86,bank-PI/2)
	if rear:
		var unfold:=smoothstep(74.,87.+Rules.CONTACT_STOPS[-2],wing_time)
		# The roots belong to the shoulder until the body rolls over.
		# Only the inverted pose aligns the beak with the spear lane.
		var roll:=smoothstep(83.+Rules.CONTACT_STOPS[-2],92.+Rules.CONTACT_STOPS[-2],wing_time)
		var fold:=smoothstep(93.,98.,t)
		var span:=(188+72*unfold)*(1.-.64*fold)
		var height:=74.+25.*unfold+12.*roll+55.*fold
		var center:=Vector2(lerpf(-5.,x,roll),-height*.412-16.*(1.-roll)-27.*fold)
		var extension:=.10+1.16*unfold-.84*fold
		_reveal(c,WINGS,center,Vector2(span,height),wings,Reveal.FEATHERS,extension,-.25)
		var swing:=smoothstep(72.,85.,t)
		pose.brush(c,6,Vector2(31,-34),Vector2(114,104),_pulse(t,76,84,90),-.18,Reveal.RISE,1.24*swing,-.21+smoothstep(84.,90.,t))
		var sweep:=_pulse(wing_time,72.,81.,91.)
		_arc(c,Vector2(5,-31),Vector2(147,121),3.35+2.67*swing,1,.11+swing-.58*smoothstep(84.,91.,wing_time),sweep)
		if t>=90:
			var length:=lerpf(92,249,smoothstep(90,98,t))
			var front:=.16+1.14*smoothstep(90.,98.,end_phase)
			var erase:=-.23+1.22*smoothstep(98.,100.,end_phase)
			_reveal(c,POINT,Vector2(x,11.-length*.46),Vector2(length,61),stab,Reveal.TO_RIGHT,front,erase,-PI/2)
			pose.brush(c,10,Vector2(x,5.-length*.5),Vector2(length,31),stab,PI/2,Reveal.TO_LEFT,front,erase)
		if step>0:
			for i in range(0,44,step):
				var side:float=1 if i%4<2 else -1
				var u:=fposmod(_v(i+8)+wind_clock*.037,1.)
				var drift:=(17+104*_v(i+42))*(1.-.72*stab)
				var pos:=Vector2(center.x+side*drift,-168+u*184)
				var reveal:=smoothstep(drift/150.,drift/150.+.22,unfold)
				var s:=6.+14.*_v(i+61)
				if i%3==1:
					_paint(c,PLUME,pos,Vector2.ONE*s,reveal*wings*sin(PI*u),side*.9+u*2.)
				else:
					_chip(c,i,pos,s*.7,reveal*wings*sin(PI*u),PI/2+side*.13)
	else:
		_paint(c,POINT,Vector2(x,-13),Vector2(54,13),.91*stab,-PI/2)
		_paint(c,STAR,Vector2(x,0),Vector2(31,48),stab)

func _land(c,pose,rear:bool,age:int,recovery:float)->void:
	if age<0 or age>=13:return
	var fade:=recovery*(1.-smoothstep(6.,13.,age))
	var bloom:=(.54+.46*smoothstep(0.,2.,age))*fade
	var spread:=smoothstep(-1.,9.,age)
	var span:=lerpf(75.,318.,spread)
	# Keep the roots in place. The shock front reaches the outside row
	# ahead of the ice, then the cracks erase from the impact outwards.
	var ice_front:=.10+1.14*smoothstep(0.,8.,age)
	var wave_front:=.17+1.09*smoothstep(-1.,5.,age)
	var melt:=-.23+1.27*smoothstep(7.,13.,age)
	if rear:
		_reveal(c,GLACIER,Vector2(LANE,-53.),Vector2(266,137),bloom,Reveal.SHARDS,ice_front,melt)
		pose.brush(c,2,Vector2(LANE,-22),Vector2(243,63),.86*bloom,0.,Reveal.SHARDS,wave_front,melt+.09)
		var rebound:=.19+1.04*smoothstep(0.,3.,age)
		pose.brush(c,10,Vector2(LANE,-87),Vector2(180,47),1.-smoothstep(2.,7.,age),PI/2,Reveal.TO_LEFT,rebound,-.20+smoothstep(3.,7.,age))
		if step>0:
			for i in range(0,66,step):
				var side:float=1 if i%4<2 else -1
				var angle:=lerpf(-1.45,-.08,_v(i+30))
				var v:=Vector2(side*cos(angle),sin(angle))*(6.+17.*_v(i+12))
				var life:=float(age+1)-2.*_v(i+11)-2.8*absf(cos(angle))
				if life<=0.:continue
				var pos:=Vector2(LANE,-3)+v*life+Vector2(0,.44*life*life)
				if pos.y>1.:continue
				_chip(c,i,pos,6.+16.*_v(i+6),fade,angle*side+.11*life)
	else:
		pose.brush(c,11,Vector2(LANE,-7),Vector2(318,39),bloom,0.,Reveal.OUTWARD,wave_front,melt)
		_paint(c,STAR,Vector2(LANE,-7),Vector2(95,35),1.-smoothstep(0.,3.,age))
		for side in [-1,1]:
			var at:=Vector2(LANE+side*span*.34,-5)
			_paint(c,POINT,at,Vector2(span*.48,19),bloom,PI if side>0 else 0.)

# Contact is pinned to the actual victim rather than to the moving caster.
func strike(c:CanvasItem,event:Dictionary,ticks:int)->void:
	if ticks>=13:return
	_setup(c,event.spear_at,event.side)
	var index:=clampi(int(event.strike_index)-1,0,Rules.HIT_COUNT-1)
	var stop:int=Rules.CONTACT_STOPS[index]
	var elapsed:=stop-clampi(int(c.get("duel").freeze),0,stop) if ticks==0 else stop
	var age:=ticks+.49*elapsed*(1.-smoothstep(0.,11.,ticks))
	var angle:float=[-.98,0.,-.38,.33,-.68,.23,-1.12,PI/2][index]
	var weight:float=[1.07,1.18,.81,.87,.94,.98,1.22,1.55][index]
	var k:=smoothstep(0.,11.,age)
	var flash:=1.-smoothstep(0.,3.,ticks+elapsed)
	_paint(c,STAR,Vector2.ZERO,Vector2(53,29)*weight,flash,angle,GOLD)
	_paint(c,STAR,Vector2.ZERO,Vector2(26,42)*weight,.91*flash,angle+.42)
	if step>0:
		var count:=int(25*weight)
		for i in range(0,count,step):
			var n:=i+index*27
			var a:=angle+(_v(n+61)-.5)*(TAU if i%3==0 else 2.37)
			var speed:=(9.+54.*_v(n+4))*weight
			var pos:=Vector2.from_angle(a)*speed*(.18+1.5*k-k*k*.62)
			pos.y+=11.*k*k
			if index==Rules.HIT_COUNT-1 and pos.y>19.:
				# Deflect the downward spray off the floor into two side jets.
				var overflow:=pos.y-19.
				pos.x+=(1. if pos.x>=0. else -1.)*overflow*.88
				pos.y=19.-overflow*.43
				a=pos.angle()
			_chip(c,n,pos,4.+9.*_v(n+15),1.-k,a+age*.06)
	c.draw_set_transform(Vector2.ZERO)
