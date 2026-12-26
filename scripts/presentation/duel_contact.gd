extends RefCounted
## Presentation clock for a committed duel. A contact moves the camera during
## hit stop, but never emits twice or ages while waiting for the next packet.
const ATLAS = preload("res://assets/vfx/painted/reversal.png")
const PIVOT := [Vector2(.19,.52),Vector2(.21,.52),Vector2(.94,.745),Vector2(.47,.50)]
const KICK := [.64,1.,.82,.44,.04,-.23,-.29,-.19,-.07,0.]
var wakes:Array[Dictionary]=[]
var time:=100
var force:=0.
var direction:=1.
var vertical:=false
var zoom:=0.
var launch:=[false,false]

func reset():
	wakes.clear()
	time=100
	force=0.
	zoom=0.
	launch=[false,false]

func advance(a, advanced:bool, was_grounded:Array, old_x:Array, shake:bool):
	var quiet:bool=a.hud.reduced or not shake
	if quiet or not a.cinematic.is_empty():
		time=100
		zoom=0.
	else:
		time+=1
		zoom=move_toward(zoom,0.,.004)
	if not advanced:return
	for mark in wakes:mark.age+=1
	while wakes and wakes.front().age>11:wakes.pop_front()
	for i in 2:
		var p=a.players[i]
		var dash:bool=p.state==p.State.DASH
		if dash and not launch[i] and was_grounded[i] and not a.hud.reduced:
			wakes.append({at=Vector2(old_x[i],280+p.support_y),side=p.direction,age=0,
				counter=a.duel.guard_step_side==i})
		launch[i]=dash
	if quiet or not a.cinematic.is_empty():return
	for e in a.duel.impacts:
		var heavy:=is_heavy(e)
		var strength:=3.25 if heavy else 1.45
		if e.blocked:strength=2.45 if e.get("perfect",false) else .7
		elif int(e.spec.get("hits",1))>1 and not heavy:strength=.85
		var actor=a.players[e.source]
		var spear:bool=actor.kind==6 and not e.blocked
		if spear and e.move==5:
			strength=[2.15,2.7,.9,1.12,1.32,1.6,2.3,4.15][clampi(actor.hits-1,0,7)]
		if time<3 and strength<force:continue
		time=0
		vertical=spear and (e.move==4 or (e.move==5 and heavy))
		force=strength
		direction=float(e.side)*(-1. if e.blocked else 1.)
		if strength>2.:zoom=.048 if heavy and not e.blocked else .026

func recoil()->Vector2:
	if time>=KICK.size():return Vector2.ZERO
	if vertical:return Vector2(0.,KICK[time]*force)
	return Vector2(direction*KICK[time],-.49*KICK[mini(time+1,KICK.size()-1)])*force

static func is_heavy(e:Dictionary)->bool:
	return int(e.spec.get("damage",0))>=12 or e.spec.get("knockdown",false) or e.get("guard_breakback",false)

static func paint(c:CanvasItem,index:int,at:Vector2,size:Vector2,face:float,alpha:float,angle:=0.,tint:=Color.WHITE):
	var cell:Vector2=ATLAS.get_size()*.5
	var crop:=Rect2(Vector2(index%2,index/2)*cell+Vector2.ONE,cell-Vector2(2,2))
	c.draw_set_transform(at,angle*face,Vector2(face,1))
	c.draw_texture_rect_region(ATLAS,Rect2(-PIVOT[index]*size,size),crop,Color(tint,alpha))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func draw_wakes(c:CanvasItem):
	for mark in wakes:
		var t:=float(mark.age)/12.
		var span:=Vector2(60.,35.) if mark.counter else Vector2(43.,24.)
		var tint:=Color("98fffe") if mark.counter else Color("ffefe1")
		paint(c,2,mark.at+Vector2(-mark.side*t*8.,-t*t*5.),span*Vector2(.52+.7*t,.55+t),
			mark.side,.84*(1.-t*t),0.,tint)

static func strike(c:CanvasItem,e:Dictionary,age:int):
	var at:=Vector2(e.pos)+Vector2(0,280)
	var face:=float(e.side)
	var hard:=is_heavy(e)
	var t:=age/7.
	var opacity:=1.-smoothstep(.19,1.,t)
	var growth:=.88+.26*smoothstep(0.,.65,t)
	if e.blocked:
		var perfect:bool=e.get("perfect",false)
		var size:=Vector2(60,74) if perfect else Vector2(30,41)
		paint(c,1,at,size*growth,face,opacity*(1. if perfect else .7))
		if e.get("guard_breakback",false):
			paint(c,0,at,Vector2(57,33)*growth,-face,opacity,-.16)
	elif hard:
		paint(c,3,at,Vector2(68,56)*growth,face,opacity)
	else:
		var k:=.69 if int(e.spec.get("hits",1))>1 else 1.
		paint(c,0,at,Vector2(38,30)*k*growth,face,opacity,-.23 if e.move==2 else .03)
