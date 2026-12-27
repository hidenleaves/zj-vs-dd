extends RefCounted
## The new sheet is body-only for the first 28 drawings. A full-size lance
## pivots through the painted fists even with trails and particles disabled.
const RULES = preload("res://scripts/characters/yanchi/rules.gd")
const GRIP := [
	Vector2(23,-33), Vector2(10,-48), Vector2(1,-31), Vector2(20,-19),
	Vector2(8,-26), Vector2(-9,-26), Vector2(-8,-26), Vector2(1,-26),
	Vector2(-16,-28), Vector2(-10,-49), Vector2(0,-38), Vector2(-10,-28),
	Vector2(4,-54), Vector2(0,-54), Vector2(-4,-54), Vector2(0,-54),
	Vector2(16,-21), Vector2(14,-31), Vector2(8,-20), Vector2(25,-27),
	Vector2(34,-24), Vector2(40,-23), Vector2(40,-23), Vector2(40,-21),
	Vector2(32,-41), Vector2(40,-19), Vector2(40,-17), Vector2(18,-42),
]
const PIVOT := Vector2(72,89)
const WRIST := [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 0, 0, 0]
const WAIST := [7, 7, 4, 4, 4, 5, 5, 5, 6, 6, 6, 7, 7, 7]
const BACK := [8, 8, 8, 9, 9, 9, 10, 10, 11, 11, 11, 11, 11, 11]
const CROWN := [12, 12, 12, 13, 13, 13, 14, 14, 14, 14, 15, 15, 15, 15]
const FORMS := [WRIST, WAIST, BACK, CROWN]
const START := 16
const END := START + RULES.GAP * 4
static var lance:Texture2D
# Independent painted sockets through the final turn. The point crosses
# horizontal once, then settles on DROP_X before the linear drive starts.
const ROLL_GRIP:=[Vector2(16,-35),Vector2(15,-28),Vector2(13,-22),Vector2(15,-21),
		Vector2(20,-24),Vector2(26,-27),Vector2(34,-24),Vector2(37,-23)]
const ROLL_ANGLE:=[-13.,-4.,10.,26.,43.,60.,75.,83.]
const ROLL_REACH:=[36.,38.,41.,41.,37.,34.,27.,25.]
var roll:=-1
var form := -1
var grip := Vector2.ZERO
var angle := 0.
var length_px := 90.
var ahead := 48.
var behind := false
var locked_x := 0
var shift := 0

static func spin_frame(t:int) -> int:
	return FORMS[(t-START)/RULES.GAP][(t-START)%RULES.GAP]

# Hand turns, in degrees, at each committed pose. The twelfth sample after
# pickup is the contact. Follow through it instead of holding at 360 degrees.
const TURNS := [
	[0, 12, 31, 61, 99, 145, 193, 231, 259, 280, 301, 329, 360, 374],
	[0, 9, 22, 48, 86, 139, 176, 198, 215, 242, 286, 332, 360, 371],
	[0, 26, 69, 112, 146, 170, 180, 180, 198, 226, 270, 321, 360, 381],
	[0, 17, 46, 87, 126, 162, 196, 214, 226, 244, 278, 326, 360, 370],
]
static func turn_at(style:int, phase:int)->float:
	return deg_to_rad(TURNS[style][clampi(phase,0,RULES.GAP-1)])

# Grips stay in body space. Flip the whole local basis once for player two.
func sample(p, index:int) -> void:
	roll = -1
	form = index
	shift = 0
	if p.state == p.State.ATTACK and p.move == 4:
		if p.age == RULES.SKILL_HIT-7:locked_x = p.x
		if p.age > RULES.SKILL_HIT-7 and locked_x > 0:
			shift = roundi((locked_x-p.x)*(1.-smoothstep(RULES.SKILL_HIT+1,RULES.SKILL_HIT+6,p.age)))
	else:
		locked_x = 0
	if form < 0 or form >= GRIP.size():return
	grip = GRIP[form]
	behind = false
	length_px = 90.
	ahead = 48.
	if p.state==p.State.ATTACK and p.move==5 and p.confirmed:
		var i:=RULES.combo_time(p)-(RULES.SLAM_T-12)
		if i>=0 and i<ROLL_GRIP.size():
			roll=i
			grip=ROLL_GRIP[i]
			angle=deg_to_rad(ROLL_ANGLE[i])
			ahead=ROLL_REACH[i]
			behind=i in [4,5]
			return
	if form >= 16:
		# Roll over the shaft. When the body changes sides the tip stays
		# planted on the same column, independent of cloth and hair.
		angle = [0.53,-.68,.34,1.12,1.42,PI/2,PI/2,PI/2,PI/2,PI/2,PI/2,1.97][form-16]
		if form >= 21 and form <= 26:
			ahead = -grip.y + (1. if form < 24 else 2.)
			# Slide the hand down the pole when driving the point into stone.
			# The red tassel sits a little above the fist on the deepest pose.
		elif form == 27:
			var lift:int=p.age-RULES.SKILL_HIT if p.move==4 else RULES.combo_time(p)-RULES.SLAM_T
			ahead = 43.
			angle = lerpf(PI/2,-.53,smoothstep(9.,14.,lift))
			shift += roundi(15.*p.face*(1.-smoothstep(9.,13.,lift)))
		elif form == 16:
			angle=PI/2
			ahead=20.
			length_px=84.
		elif form == 20:ahead = 28.
		elif form == 19:ahead = 35.
		return
	var t := RULES.combo_time(p)
	var phase := (t-START)%RULES.GAP
	var style := form/4
	var turn := turn_at(style,phase)
	# Keep the fist and spear in one local basis as weight passes over the hips.
	var coil:float = [3.,6.,5.,4.][style]
	shift = p.face*roundi(-coil*sin(PI*phase/12.)+2.*smoothstep(9.,12.,phase))
	match form/4:
		0: # At the wrist, tip cuts a full wheel in the screen plane.
			angle = -turn-.06
			ahead = 41.
			behind = form == 2 and phase<7
		1,3: # A flat orbit foreshortens as the point turns toward the camera.
			var a := turn if form<8 else -turn
			var axis := Vector2(cos(a),sin(a)*(.23 if form<8 else .32))
			angle = axis.angle()
			if form==15:angle+=.24*smoothstep(9.,12.,phase)
			length_px = 94.*maxf(.32,axis.length())
			ahead = length_px*.55
			behind = (form==5 or form==13) and sin(a)<-.08
		2: # Pass over the shoulder, catch on the opposite side.
			angle = PI if form==10 else turn-.08
			behind = form==8 or (form==11 and phase<11)
			# Transfer from the rear hand to the raised hand, then across
			# the shoulder blades. Bring the head past the far shoulder.
			ahead = 57. if form in [8,11] else 50.

func draw(c:CanvasItem,feet:Vector2,face:int,atlas:Texture2D,rear:bool) -> void:
	if form<0 or form>=GRIP.size() or rear!=behind:return
	if lance==null:lance=load("res://assets/characters/yanchi/lance.png")
	var base := feet+Vector2(shift,0)
	var socket := base+Vector2((grip.x+.5)*face,grip.y+.5)
	c.draw_set_transform(socket,angle*face,Vector2(face,1))
	c.draw_texture_rect(lance,Rect2(ahead-length_px,-10,length_px,20),false)
	if not rear:
		c.draw_set_transform(base,0.,Vector2(face,1))
		# The near knuckles occlude only the shaft. Redraw from the original
		# unmirrored art so that no second hand appears on left-facing poses.
		var cell := Vector2(form%8*144,form/8*96)+PIVOT
		if roll>=0:
			cell=Vector2(roll*144,0)+PIVOT
			if roll<4:
				_knuckles(c,atlas,cell,grip)
				if roll<2:_knuckles(c,atlas,cell,grip+Vector2(10,-2 if roll==0 else -1))
			else:
				_knuckles(c,atlas,cell,grip+Vector2(0,-3))
				_knuckles(c,atlas,cell,grip+Vector2(0,4))
		elif form==10:
			_knuckles(c,atlas,cell,grip+Vector2(-23,0))
			_knuckles(c,atlas,cell,grip+Vector2(23,0))
		elif form in [4,5,6,7,12,14]:
			_knuckles(c,atlas,cell,grip)
			if absf(sin(angle))<.21:
				var span:float={4:-16,5:10,6:16,7:8,12:-10,14:8}[form]
				_knuckles(c,atlas,cell,grip+Vector2(span,0))
		elif form in [16,17,19,20,21,22,23,24,25,26,27] and absf(cos(angle))<.4:
			_knuckles(c,atlas,cell,grip+Vector2(0,-4))
			_knuckles(c,atlas,cell,grip+Vector2(0,4))
		else:
			_knuckles(c,atlas,cell,grip)
	c.draw_set_transform(Vector2.ZERO)

func _knuckles(c:CanvasItem,atlas:Texture2D,cell:Vector2,center:Vector2) -> void:
	var box:=Rect2(center-Vector2(2,2),Vector2(5,5))
	c.draw_texture_rect_region(atlas,box,Rect2(cell+box.position,box.size))
