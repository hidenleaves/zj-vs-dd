extends RefCounted
## Presentation clock for a committed duel. A contact moves the camera during
## hit stop, but never emits twice or ages while waiting for the next packet.
const GILT=preload("res://assets/vfx/painted/gilt.png")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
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

# ContactPixels chooses the first intersecting pixel. A hair tip or a strip
# of sleeve may intersect first. Keep the simulation point and debug display
# untouched. Pin a single illustration to the near side of the torso.
static func illustration(event:Dictionary,target)->Vector2i:
	var at:=Vector2i(event.pos)
	var sign_x:int=1 if event.side>=0 else -1
	var grip:=clampi(sign_x*(target.x-at.x),4,13)
	if event.blocked:grip=clampi(grip+6,12,19)
	var height:=clampi(target.y-at.y,22,33 if event.blocked else 28)
	return Vector2i(target.x-sign_x*grip,target.y-height)


static func gilt(event:Dictionary)->bool:
	if event.get("shuriken",false) or event.spirit:return false
	if event.get("source_kind",-1) in [3,4,5,6,7]:return false
	return true


static func strike(c:CanvasItem,e:Dictionary,age:int,reduced:=false):
	var at:=Vector2(e.pos)+Vector2(0,280)
	var face:=float(e.side)
	var hard:=is_heavy(e) or bool(e.get("precise",false))
	var multi:=int(e.spec.get("hits",1))>1
	var stop:=7 if reduced or multi else 11 if hard else 9
	if age>=stop:return
	var t:=float(age)/stop
	var opacity:=(1.-smoothstep(.33,1.,t))*(.81 if reduced else 1.)
	var growth:=.9+.18*smoothstep(0.,.64,t)
	if e.blocked:
		var perfect:bool=e.get("perfect",false)
		var size:=Vector2(39,51) if perfect else Vector2(28,38)
		paint(c,1,at,size*growth,face,opacity*(1. if perfect else .74))
		if perfect:
			var breakback:bool=e.get("guard_breakback",false)
			var extent:=47. if breakback else 35.
			Paint.pose(c,preload("res://assets/vfx/painted/contact.png"),Vector2i(4,4),
				8+mini(age/2,3),at,Vector2.ONE*extent,opacity,face)
			if breakback and not reduced:
				paint(c,0,at,Vector2(56,29)*growth,-face,opacity,-.17)
		return
	# The three cels have different centres. The first one stays locked
	# during hit stop. Only the last two scatter along the push direction.
	var cel:=0 if t<.24 else 1 if t<.56 else 2
	var size:=Vector2(60,47) if hard else Vector2(57,41)
	if multi:size*=.73
	if e.get("precise",false) and not reduced:
		paint(c,0,at+Vector2(-3*face,0),Vector2(59,19)*growth,-face,opacity*.85,-.48)
	if reduced:size*=.81
	var fix:Vector2=[Vector2(.05,0.),Vector2(.03,.02),Vector2(0.,.04)][cel] if hard else [Vector2(-.015,-.056),Vector2(.017,-.024),Vector2(-.02,.02)][cel]
	var angle:=-.05 if e.move==2 else .21
	at+=Vector2((fix.x*size.x+5.*t)*face,fix.y*size.y+t*1.5)
	Paint.pose(c,GILT,Vector2i(3,2),cel+(3 if hard else 0),at,size*growth,opacity,face,angle*face)
