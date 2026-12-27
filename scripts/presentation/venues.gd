extends Node2D
## Background action and exact one-way surface markers. No writes to a match.
## Animation uses the local rendered duel's tick, never a wall clock or random().
const Stream=preload("res://scripts/presentation/altar_stream.gd")
const A="res://assets/arena/duel/"
const PORTER=[preload(A+"porter_a.png"),preload(A+"porter_b.png"),preload(A+"porter_c.png"),preload(A+"porter_b.png")]
const CAT=[preload(A+"cat.png"),preload(A+"stretch.png")]
const CRANE=[preload(A+"crane_a.png"),preload(A+"crane_b.png")]
const DRONE=[preload(A+"courier_a.png"),preload(A+"courier_b.png")]
const TONES:=[Color("ffb982"),Color("ffd794"),Color("fac481"),Color("90edff"),Color("fff3ad"),Color("8dfcf5")]
const SHADOWS:=[Color("211837"),Color("522947"),Color("1a1649"),Color("001941"),Color("242242"),Color("363063")]
var column:Texture2D
var ledge:Texture2D
var floors:Array=[]
var map:=0
var frame:=0
var slow:=false
var t:=0.0
var landings:Array=[]
var water:Stream
var last_impact:=-200
var impulse_x:=-500
var gust:=0.0
var falloff:GradientTexture2D
var edge_alpha:=1.

func contrast(c:Node2D):
	# Only dim the busy tiles and stall wall behind an actor. Do not flatten
	# the skyline, change the sprite tint, or put a dark band on the stage.
	if map not in [1,2,4,5]:return
	if not falloff:
		falloff=GradientTexture2D.new()
		falloff.width=144
		falloff.height=112
		falloff.fill=GradientTexture2D.FILL_RADIAL
		falloff.fill_from=Vector2(.5,.5)
		falloff.fill_to=Vector2(1.,.5)
		var tones:=Gradient.new()
		tones.offsets=PackedFloat32Array([0.,.30,.64,1.])
		tones.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.93),Color(1,1,1,.32),Color(1,1,1,0.)])
		tones.interpolation_mode=Gradient.GRADIENT_INTERPOLATE_CUBIC
		falloff.gradient=tones
	var tiles:=1.
	# The ink painting replaces the tiled background during Yanqiu's cast.
	# Its own pale paper is already clear. Match ink_falls' dissolve here.
	if not c.debug_suppress_combat_fx:
		for artist in c.players:
			if artist.kind==3 and artist.state==artist.State.ATTACK and artist.move==5:
				tiles-=smoothstep(1.,17.,artist.age)*(1.-smoothstep(46.,58.,artist.age))
				break
	if tiles<=0.:return
	for actor in c.players:
		var near:=tiles*smoothstep(-98.,-28.,float(actor.y))
		if near<=0:continue
		var color:=Color("081333",.32*near) if map!=1 else Color("341832",.30*near)
		c.draw_texture(falloff,Vector2(actor.x-72,actor.y+190),color)

func setup(stage:int,surfaces:Array):
	z_index=-1
	texture_filter=TEXTURE_FILTER_NEAREST
	map=clampi(stage,0,5)
	floors=surfaces
	var post_id:int=preload("res://scripts/combat/stage_platforms.gd").POSTS[map]
	if post_id>=0:column=load("res://assets/arena/painted/post_%d.webp"%post_id)
	ledge=load("res://assets/arena/painted/ledge_%d.webp"%map)
	if map==4:
		water=Stream.new()
		add_child(water)

func reset():
	edge_alpha=1.
	self_modulate=Color.WHITE
	landings.clear()
	frame=0
	t=0.
	gust=0.
	last_impact=-200
	impulse_x=-500
	if water:water.flow.set_shader_parameter("seconds",0.)
	queue_redraw()

# Pre-roll environment loops toward the unchanged combat clock. The movement
# guides brighten only when the player can see the two ledges in context.
func entrance(clock:int,remaining:int,focus:float):
	frame=clock
	t=frame/60.
	edge_alpha=1.-smoothstep(2.,22.,remaining)
	self_modulate=Color.WHITE.lerp(Color("bbbdcf"),focus)
	if water:water.flow.set_shader_parameter("seconds",t)
	queue_redraw()


func step(duel,was_grounded:Array,quiet:bool):
	if duel.tick<frame:reset()
	quiet=quiet or not MobileDisplay.options.motion
	if slow!=quiet:
		slow=quiet
		reset()
	if slow:return
	if duel.tick==frame or duel.result!="":return
	frame=duel.tick
	t=frame/60.
	while not landings.is_empty() and frame-landings[0][0]>18:landings.pop_front()
	for i in 2:
		var p=duel.players[i]
		if not was_grounded[i] and p.grounded:
			landings.append([frame,p.x,280+p.support_y])
	for hit in duel.impacts:
		if hit.blocked or hit.spec.damage<7:continue
		last_impact=frame
		impulse_x=hit.pos.x
	var n:=frame-last_impact
	gust=sin(n*.46)*exp(-.071*n) if n>=0 and n<64 else 0.
	if frame%2==0 or not landings.is_empty() or n<5:
		if water:water.flow.set_shader_parameter("seconds",t)
		queue_redraw()

func _draw():
	match map:
		0:_sunset()
		1:_market()
		2:_hall()
		3:_moon()
		4:_altar()
		5:_terminal()
	for surface in floors:_supports(surface)
	for surface in floors:_rim(surface)
	for mark in landings:_landing(mark)

func _box(x:float,y:float,w:float,h:float,color:Color):
	draw_rect(Rect2(roundf(x),roundf(y),roundf(w),roundf(h)),color)

func _glow(x:float,y:float,size:float,c:Color,strength:float):
	if not MobileDisplay.options.glow:return
	var p:=Vector2(roundf(x),roundf(y))
	for j in 4:
		draw_circle(p,size*(1-j*.21),Color(c,strength*(.031+j*.018)))

func _star(x:float,y:float,c:Color,amount:float):
	if amount<.06:return
	_box(x-1,y,3,1,Color(c,amount*.7))
	_box(x,y-1,1,3,Color(c,amount*.7))
	_box(x,y,1,1,Color(Color.WHITE,amount))

func _sunset():
	for i in 2:
		var x:=20+600*i
		var y:=75+12*i
		var pulse:=maxf(0,cos(t*3.2+i*.4))
		_glow(x,y,10,Color("ff7651"),pulse)
		_box(x-1,y,3,1,Color("fff4cd",pulse))
	for pos in [Vector2(119,89),Vector2(515,81),Vector2(575,143)]:
		_star(pos.x,pos.y,TONES[map],maxf(0,sin(t*3.3+pos.x)))
	for j in 2:
		var x:=fposmod(t*33+95+j*381,870.)-160
		var y:=96+28*j
		_box(x,y,7,1,Color("faf2d4a8"))
		_box(x-28,y,26,1,Color("fac7ab40"))
		_box(x+4,y-1,2,3,Color("fff5dec5"))
		_box(x,y,1,1,Color("fd6e69",maxf(0,sin(t*5))))
	for j in 18:
		var x:=fposmod(73*j+t*(5+j%4),640.)
		var y:=fposmod(67*j-t*(4+j%3),200.)+80.
		_box(x,y,1,1,Color("ffdb8c",.35+.28*cos(t*1.7+j)))

func _market():
	var cat_busy:=posmod(frame,447)>366 or (frame-last_impact<46 and impulse_x<240)
	var cat:Texture2D=CAT[int(cat_busy)]
	draw_texture(cat,Vector2(87-cat.get_width(),280-cat.get_height()),Color("edbca4"))
	var cycle:=posmod(frame+120,1470)
	var x:float=125+cycle*.49
	if x<328:
		var step:=int(cycle/9)%4
		var person:Texture2D=PORTER[step]
		var fade:=smoothstep(125,157,x)*(1.-smoothstep(299,328,x))
		draw_texture(person,Vector2(roundf(x)-16,280-person.get_height()),Color("c195a7",.92*fade))
	_leaves(Color("cc6650"),14,23.)

func _hall():
	for i in 3:
		var phase:=fposmod(t*.046+i*.34,1.)
		var x:=126+143*i+phase*36
		var y:=215-phase*112
		var a:=smoothstep(0,.25,phase)*(1.-smoothstep(.78,1,phase))
		_box(x,y,4,5,Color("fd9a59",a*.7))
		_box(x+1,y+2,2,3,Color("fff2a9",a))
		_glow(x+2,y+2,9,Color("ff9454"),a*.77)
	_leaves(Color("efa586"),11,15.)

func _moon():
	# The birds' body pivots stay level as the two distinct wing drawings swap.
	for i in 3:
		var x:=fposmod(100+t*29,1150.)-121-i*38.
		if x< -40 or x>680:continue
		var phase:=posmod(frame+8*i,40)/20
		var y:=roundf(99.+i*14.+sin(t*1.2+i)*4.)
		var w:=28 if not i else 21-i
		var h:=roundi(CRANE[phase].get_height()*w/34.)
		var ink:=Color("605184") if x<209 else Color("9eb7edbd")
		draw_texture_rect(CRANE[phase],Rect2(roundf(x),y-roundf((.77 if not phase else .22)*h),w,h),false,ink)
	for i in 33:
		var x:=(i*79+4)%640
		var y:=(i*137+21)%176
		if Vector2(x-320,y-150).length()<48:continue
		var l:=smoothstep(.43,1.,sin(t*1.86+i*1.53))
		if i%5==0:_star(x,y,Color("eaefff"),l*.72)
		else:_box(x,y,1,1,Color("eaf8ff",.13+l*.64))

	_leaves(Color("e6c3ef"),13,15.)

func _altar():
	for i in 25:
		var x:=181+(83*i)%273
		var y:=182+(27*i)%75
		var u:=fposmod(t*(.61+(i%4)*.06)+i*.13,1.)
		var loc:=Vector2(x+u*(7*sin(i*3.21)),y-u*(21+(i%4)*3))
		if x>211 and x<429 and y>194:continue
		_box(loc.x,loc.y,2 if i%4==0 else 1,1,Color("e7fcff",.77*sin(u*PI)))
	for x in [31,610]:
		var a:=.32+.22*sin(t*1.17+x)
		_glow(x,209,9,Color("ffcb61"),a)
	_leaves(Color("ffcc65"),10,23.)

func _terminal():
	var phase:=posmod(frame,1190)
	var u:=smoothstep(0,545,phase)
	var v:=smoothstep(647,941,phase)
	var x:=roundf(35+u*733+v*230)
	var y:=roundf(113+67*u-98*v+3*sin(t*2.77))
	if x<982:
		var released:=phase>=584
		var drone:Texture2D=DRONE[int(released)]
		draw_texture(drone,Vector2(x-16,y-10),Color("d4c4ef"))
		if released and phase<628:
			var d:=phase-584
			var py:=y+11+roundf(.028*d*d)
			_box(x-4,py,9,6,Color("904469"))
			_box(x-4,py,9,2,Color("dd6478"))
			_box(x-1,py+2,3,2,Color("ffe093"))
	var pulse:=phase-625
	if pulse>=0 and pulse<73:
		_glow(768,249,14,Color("8ef6ed"),sin(PI*pulse/73.))
	for i in 16:
		var yy:=fposmod(i*63-t*19,210)+58
		var xx:=(i*139+60)%960
		_box(xx,yy,1,3,Color("ebf8ff",.24+.21*sin(t*1.7+i)))

func _leaves(c:Color,count:int,speed:float):
	if not MobileDisplay.options.particles:return
	for i in count:
		var phase:=t*(.97+i%4*.071)+i*1.37
		var x:=fposmod(i*137+t*speed+sin(phase)*13.+gust*6,662.)-11
		var y:=fposmod(i*41+t*(9+i%6)+cos(phase)*6.,216.)+64.
		var a:=.66*smoothstep(64.,92.,y)*(1.-smoothstep(259.,280.,y))
		_box(x,y,2,1,Color(c,a))
		if sin(phase)>0.:_box(x+2,y-1,1,1,Color(c,a*.8))

func _supports(s:Dictionary):
	if column==null:return
	var edge:int=s.x_from
	var span:int=s.x_to-edge
	var top:int=284+s.y
	var base:=280
	var width:int=[30,26,34,32,48,26][map]
	var points:=[edge+span/2]
	if map==1 and s.y < -110:
		base=208
		points=[174,243] if edge<320 else [397,466]
	elif map==5 and s.kind=="upper_deck":
		base=212
		points=[183 if edge<480 else 777]
	elif map==0:
		points=[71 if edge<320 else 569]
	elif map!=4:
		var inset:=minf(span*.24,48.)
		points=[edge+inset,edge+span-inset]
	for px in points:
		var foot:=280 if map==1 and px in [243,397] else base
		draw_texture_rect(column,Rect2(roundf(px-width*.5),top,width,foot-top),false,Color("a1a4bc") if map!=4 else Color("bac9cb"))

func _rim(s:Dictionary):
	var x:int=s.x_from
	var w:int=s.x_to-x
	var y:int=280+s.y
	var c:Color=TONES[map]
	var shadow:Color=SHADOWS[map]
	# The authored foot line is stored as a fraction of each sprite.
	var height:=clampi(roundi(w*ledge.get_height()/float(ledge.get_width())),19,30)
	if map==5 and s.kind=="middle_deck":height=19
	var lip:=roundi(height*[.04,.19,.05,.45,.06,.05][map])
	draw_texture_rect(ledge,Rect2(x,y-lip,w,height),false)

	if edge_alpha<=0.:return
	c.a*=edge_alpha
	shadow.a*=edge_alpha
	_box(x,y,w,1,Color(c,.62*edge_alpha))
	# Two small brackets designate the actual limits, even where the art curls up.
	for j in 2:
		var side:=x+(w-5)*j
		_box(side,y-1,5,2,shadow)
		_box(side,y-1,5,1,c)
		_box(side+4*j,y,1,4,c)
		_box(side+(1-j)*4,y,1,2,c)
	if map==1:
		for u in range(x+12,x+w-6,14):_box(u,y+1,3,1,Color("e8ab75",.514*edge_alpha))
	elif map==5:
		for u in range(x+14,x+w-14,29):
			_box(u,y+2,11,1,Color("aca8df",edge_alpha))
			_box(u,y+2,9,1,Color(c,edge_alpha*(.4+.35*sin(t*2.8-u*.07))))
	if map in [3,5]:
		var a:=fposmod(t*.20+x*.038,1.)
		_star(x+4+(w-8)*a,y,c,sin(PI*a)*.86*edge_alpha)

func _landing(event:Array):
	var u:float=(frame-event[0])/18.
	var c:Color=TONES[map]
	var length:=13.+u*22.
	for sign_x in [-1,1]:
		var x:float=event[1]+sign_x*length
		_box(x-4,event[2],9,1,Color(c,.9*(1.-u)))
		for j in 3:
			var dy:=sin(PI*u)*(3+j*2)
			_box(x+sign_x*j*4,event[2]-dy,3-j,1,Color(c,1.-u))
