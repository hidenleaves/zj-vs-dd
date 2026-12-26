extends RefCounted
## White Dew. Source paintings, in reading order. Offsets use local right-facing
## coordinates, reflected once at the canvas. No contacts are generated here.
enum { NEEDLE, LIFT, MOON, WAKE, BURST, PETALS, FAN, PLUM, MOTH }
const ART := "res://assets/characters/shenbaiye/silk.png"
const MID := Vector2(.5,.5)
# Two intact leaves within the original painted cluster.
const LEAVES := [Rect2(.237,.39,.263,.26),Rect2(.65,.11,.23,.276)]
const WIND := [Vector2(23,-32),Vector2(-14,-22),Vector2(36,-9),Vector2(-28,-33),Vector2(9,5)]
const LEAF_SIZE := [9.,7.,6.,9.,7.]
const BACK := Rect2(0,0,1,.5)
const FRONT := Rect2(0,.5,1,.5)
var atlas:Texture2D = load(ART)
var _rim := Vector2.ZERO
var _pitch := 0.
var _flight := PackedVector2Array()

# Update only from the fixed pose tick. A released slash mustn't follow the
# wrist back towards the face. Record actual canopy centres, never a second orbit.
func sample(p,canopy,day_attack:bool,body_scale:=1.)->void:
	if not _flight.is_empty() and (not day_attack or not canopy.airborne):
		_flight.clear()
	if not day_attack:return
	if canopy.airborne:
		if _flight.size()>=5:_flight.remove_at(0)
		_flight.append(canopy.center*lerpf(body_scale,1.,canopy.orbit_weight))
	elif p.age<=p.moves[p.move].start:
		_rim=(canopy.center+Vector2.UP.rotated(canopy.tilt)*canopy.size.y*.5)*body_scale
		_pitch=canopy.tilt-PI*.5

# Clip both source and destination in local atlas space. The handle of the
# turning canopy passes between the far and near halves of the painted wake.
func _paint(c:CanvasItem,id:int,at:Vector2,face:int,turn:float,size:Vector2,
		alpha:float,pivot:=MID,part:=Rect2(0,0,1,1))->void:
	if alpha<.015 or not part.has_area():return
	var cell:=Vector2(id%3,id/3)*192.+Vector2(4,4)
	var source:=Rect2(cell+part.position*184.,part.size*184.)
	c.draw_set_transform(at,turn*face,Vector2(face,1))
	c.draw_texture_rect_region(atlas,Rect2((part.position-pivot)*size,part.size*size),source,Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)

func attack(c:CanvasItem,p,feet:Vector2,canopy,behind:bool,low:bool)->void:
	var face:int=p.face
	var mirror:=Vector2(face,1)
	if canopy.airborne:
		_orbit(c,p.age,feet,face,behind,low)
		return
	var d:int=p.age-p.moves[p.move].start
	if d < -2 or d>8:return
	var force:=smoothstep(-3.,0.,d)
	var fall:=smoothstep(1.,8.,d)
	var ink:=force*(1.-fall)*(.58 if low else .95)
	var at:=feet+_rim*mirror
	var along:=Vector2.RIGHT.rotated(_pitch)*mirror
	var roll:=smoothstep(-2.,5.,d)
	var carry:=maxf(0.,d)
	var turn:=_pitch
	match p.move:
		1,6: # Short downward cut, steeper on a jumping attack.
			if behind:return
			var air:bool=p.move==6
			turn+=(-.38 if not air else -.13)+.63*roll
			_paint(c,MOON,at+Vector2(2*face,1)*carry,face,turn,Vector2(42 if air else 34,54+11*force),ink,Vector2(.85,.48))
		2,4: # Underhand lift. The lower curl trails the umbrella hem.
			if behind:return
			_paint(c,LIFT,at+Vector2(1.4*face,-1)*carry,face,turn+.16-.29*roll,Vector2(48+20*force,34),ink,Vector2(.88,.21))
		3: # Keep a flat, horizontal cut above the stone floor.
			if behind:return
			_paint(c,LIFT,at+Vector2(1.6*face,-.8)*carry,face,-.05,Vector2(76,15),ink,Vector2(.85,.56))
		7: # Four: a furled point. No round arc at the end of a stab.
			if behind:return
			_paint(c,NEEDLE,at+along*(4.+1.3*carry),face,turn,Vector2(36+12*force,12),ink,Vector2(.74,.5),Rect2(fall*.65,0,1.-fall*.65,1))
		10: # Five: an edge-on roll with an empty centre.
			var hub:=at-along*13.+along*carry
			_paint(c,WAKE,hub,face,turn+.35-.64*roll,Vector2(80,30+13*force),ink,MID,BACK if behind else FRONT)
		11: # Six: open ribs, then a detached sheet of silk downrange.
			if behind:
				_paint(c,FAN,at-along*10.+along*carry*2.,face,turn-.09,Vector2(24+28*force+2*carry,35+37*force),ink,Vector2(.08,.5))
			elif not low:
				_paint(c,MOON,at+along*(3.+3.*carry),face,turn-.12,Vector2(28,52+22*force),ink*.86,Vector2(.86,.5))

func _orbit(c:CanvasItem,t:int,feet:Vector2,face:int,behind:bool,low:bool)->void:
	if _flight.is_empty():return
	var mirror:=Vector2(face,1)
	var center:=feet+_flight[-1]*mirror
	var opacity:=smoothstep(11.,16.,t)*(1.-smoothstep(66.,77.,t))
	var tilt:=.26*sin((t-17)*TAU/18.)
	_paint(c,WAKE,center,face,tilt,Vector2(74,38+8*cos(t*TAU/12.)),opacity*(.36 if low else .81),MID,BACK if behind else FRONT)
	if low or not behind or _flight.size()<4:return
	var tail:=_flight[0]
	var dir:=_flight[-1]-tail
	if dir.length_squared()<64.:return
	_paint(c,PETALS,feet+tail*mirror,face,dir.angle()+.4,Vector2(23+dir.length()*.39,21),opacity*.86)

# Lift a few intact painted petals out of the burst. Opposing directions
# and a delayed fall keep the entire cluster from scaling like a single decal.
func _scatter(c:CanvasItem,at:Vector2,face:int,age:int,heavy:bool,high:bool)->void:
	if age==0:return
	var u:=float(age)/12.
	var spread:=1.-(1.-u)**2
	var fade:=smoothstep(0.,2.,age)*(1.-smoothstep(6.,12.,age))
	for i in (5 if heavy else 3):
		var leaf:Rect2=LEAVES[i%2]
		var wind:Vector2=WIND[i]
		if high:wind.y*=.72
		var pos:=at+Vector2(wind.x*face*spread,wind.y*spread+13.*u*u)
		var size:float=LEAF_SIZE[i]*(.66+.34*spread)
		var width:=size*(.40+.60*absf(cos(i+age*.31)))
		_paint(c,PETALS,pos,face,i*1.8+u*(2.8 if i%2 else -2.2),Vector2(width,size*.75)/leaf.size,fade,leaf.get_center(),leaf)

# plum_at is the stored torso position. Offset the artwork only, leaving
# contact position, hit stop, actual damage and guard events untouched.
static func impact_offset(move:int,hit:int)->float:
	match move:
		1:return -4.
		2:return -12.
		3:return 16.
		4:return -10. if hit==1 else (4. if hit%2==0 else -4.)
		10:return -8.
		11:return -2.
	return 0.

func impact(c:CanvasItem,event:Dictionary,age:int,low:bool)->void:
	var id:int=event.move
	var hit:int=event.strike_index
	var face:int=event.side
	var heavy:=id==11 or (id==4 and hit>=7)
	var repeat_hit:=id==4 and not heavy
	var life:=8 if repeat_hit else 12
	if age>=life:return
	var at:Vector2=event.plum_at+Vector2(0,impact_offset(id,hit))
	var grow:=smoothstep(-1.,4.,age)
	var disperse:=smoothstep(1.,life,age)
	var kick:=1.-smoothstep(1.,4. if id==4 else 6.,age)
	var diameter:float=(60. if heavy else 30. if repeat_hit else 41.)*(.72+.56*grow)
	var turn:float=-.13 if (id+hit)%2 else .18
	if id==7:turn=.32
	elif id==2:turn=-.28
	elif id==3:turn=.14
	var height:=.43 if id in [3,7] else .90
	_paint(c,BURST,at,face,turn,Vector2(diameter,diameter*height),kick*(.72 if low else 1.))
	if low:return
	var spread:=1.-(1.-age/float(life))**2
	if id==7:
		# The narrow point emerges on the far side of the contact, clear
		# of the physical silk even when the two fighters overlap.
		var run:=1.-smoothstep(1.,6.,age)
		_paint(c,NEEDLE,at+Vector2(face*age,0),face,-.06,Vector2(32.+7.*grow,7.),run,Vector2(.55,.5))
	if repeat_hit:
		var cloud:=at+Vector2(face*spread*16.,-spread*6.+disperse*5.)
		_paint(c,PETALS,cloud,face,turn+.46*spread,Vector2(1,.6)*(14.+spread*30.),grow*(1.-disperse))
	else:
		_scatter(c,at,face,age,heavy,id==2)
	if not heavy:return
	if id==11:
		var side:=Vector2(face,1)
		var span:=12.+9.*absf(sin(.66*age))
		_paint(c,MOTH,at+Vector2(21.*spread,-28.*spread)*side,face,.45,Vector2(span,20),grow*(1.-disperse))
	else:
		var bloom:=smoothstep(2.,5.,age)
		var fade:=1.-smoothstep(6.,12.,age)
		_paint(c,PLUM,at,face,.06*age,Vector2.ONE*(12.+18.*bloom),.97*bloom*fade)
