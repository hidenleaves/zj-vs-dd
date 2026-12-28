extends RefCounted
var hd_step:=preload("res://scripts/presentation/mo_step.gd").new()
const Arm=preload("res://scripts/characters/moqianji/arm.gd")
const Rules=preload("res://scripts/characters/moqianji/rules.gd")
var Body:Texture2D=load("res://assets/characters/moqianji/arm.png")
var Extra:Texture2D=load("res://assets/characters/moqianji/movement.png")
var Hand:Texture2D=load("res://assets/characters/moqianji/gesture.png")
const Feet=[289,289,289,270,603,603,603,578,918,904,882,904,1220,1219,1221,1220]
const Center=[164,474,789,1105,163,477,788,1109,163,464,763,1081,161,468,776,1099]
var is_atlas_motion:=true
var pose_scale:=.5
var visual_offset:=Vector2.ZERO
var facing:=1
var anchor:=Vector2.ZERO
var cell:=AtlasTexture.new()
var age:=0
var last_state:=-1
var pose:Array=[]
var id:=-1
var clip:="idle"
var time:=0.
const tiles={"0": [0, 0, 19.0, 62.0], "1": [288, 0, 21.0, 57.0], "10": [1152, 160, 35.0, 56.5], "11": [0, 320, 53.0, 52.5], "12": [288, 320, 45.0, 51.5], "13": [576, 320, 36.0, 48.5], "14": [864, 320, 36.0, 45.0], "15": [1152, 320, 30.0, 52.0], "16": [0, 480, 29.0, 55.5], "17": [288, 480, 30.0, 56.5], "19": [576, 480, 37.0, 56.0], "2": [576, 0, 23.0, 53.5], "20": [864, 480, 43.0, 54.0], "22": [1152, 480, 36.0, 54.5], "23": [0, 640, 28.0, 57.0], "24": [288, 640, 26.0, 50.0], "25": [576, 640, 37.0, 53.0], "26": [864, 640, 33.0, 56.5], "27": [1152, 640, 38.0, 56.5], "28": [0, 800, 29.0, 62.0], "3": [864, 0, 31.0, 55.0], "30": [288, 800, 33.0, 51.5], "31": [576, 800, 27.0, 58.0], "32": [864, 800, 17.0, 62.5], "33": [1152, 800, 27.0, 61.0], "34": [0, 960, 26.0, 61.0], "35": [288, 960, 20.0, 61.0], "36": [576, 960, 26.0, 57.0], "37": [864, 960, 22.0, 57.0], "38": [1152, 960, 36.0, 55.0], "39": [0, 1120, 27.0, 47.5], "4": [1152, 0, 36.0, 53.0], "40": [288, 1120, 27.0, 52.5], "41": [576, 1120, 36.0, 58.0], "42": [864, 1120, 34.0, 59.0], "43": [1152, 1120, 25.0, 58.0], "5": [0, 160, 29.0, 54.5], "6": [288, 160, 23.0, 58.0], "8": [576, 160, 26.0, 47.5], "9": [864, 160, 30.0, 47.0]}

func texture()->AtlasTexture:return cell
func facing_scale(dir:int)->float:return float(dir)

func _more(i:int):
	id=i
	pose_scale=.257
	var x0:=i%4*313
	var y0:=i/4*313
	cell.atlas=Extra
	cell.region=Rect2(x0,y0,313,313)
	anchor=Vector2(Center[i]-x0,Feet[i]-y0)

func _hand(i:int):
	cell.atlas=Hand
	cell.region=Rect2(i%4*192,i/4*160,192,160)
	anchor=Vector2(96,147)

func _refit(t:int):
	if t<12:_hand([1,2,3][t/4])
	elif t<144:_hand([3,9,10,1,3,4,3,9,10,11,1][((t-12)/4)%11])
	else:_hand([3,4,5,6,7,8,9,10,11][mini(8,(t-144)/4)])

# Presentation only. Remember an airborne knockdown through a transition to KO.
# -2 is a grounded hit, -1 is flight, 0..2 is the impact and settling.
var landing_art:=-2

func advance(p):
	hd_step.sample(p)
	if p.state in [p.State.STUN,p.State.KO] and p.fallen:
		if not p.grounded:landing_art=-1
		elif landing_art>=-1:landing_art=mini(2,landing_art+1)
	else:landing_art=-2
	if p.state!=last_state:age=0
	else:age+=1
	time=age
	last_state=p.state
	facing=p.visual_facing
	pose_scale=.5
	visual_offset=Vector2.ZERO
	id=-1
	pose=[]
	if p.works.repairing() and p.state==p.State.FREE and p.grounded and not p.moving:
		_refit(p.works.bird.t)
		return
	match p.state:
		p.State.STUN:_more(13);return
		p.State.KO:_more(13 if p.lock>20 else 14);return
		p.State.DOWN:_more(14);return
		p.State.RISE:_more(15);return
		p.State.DASH:_more(3 if p.dash>=3 else 7);return
		p.State.BLOCK,p.State.GUARD:_more(12);return
		p.State.ATTACK:
			if p.move==6:_more(9 if p.age<4 else 10 if p.age<=12 else 11);return
			if p.move==11:_hand(2 if p.age<7 else 10 if p.age<15 else 1);return
			if p.move==8:
				_hand([1,3,4,5,6,7,8,8,8,9,10,11][mini(11,(p.age-1)/2)])
				return
			if p.move in [4,5]:
				_hand([1,2,3,8,9,10,11][mini(6,p.age/5)])
				return
			var i:int=Rules.CHAIN.find(p.move)
			pose=Arm.get_pose(i,p.age-1)
			visual_offset.y=-pose[2]*.5
		_:
			if not p.grounded:_more(9 if p.vy<2 else 11);return
			if p.moving:_more((age/3)%8);return
			pose=Arm.get_pose(-1,age)
	cell.atlas=Body
	var r:Array=tiles[str(pose[0])]
	cell.region=Rect2(r[0],r[1],288,160)
	anchor=Vector2(124,144)

# Only the presentation creates the large effects atlas set.
const Drawing=preload("res://scripts/characters/moqianji/drawing.gd")
var drawing:Drawing
# ContactPixels reads pose_scale. Keep the visual proportions out of the simulation.
func draw_scale()->float:
	if cell.atlas==Extra:return pose_scale*Drawing.STRIDE
	if cell.atlas==Hand:return pose_scale*Drawing.GESTURE
	return pose_scale*Drawing.STANCE

func layer(canvas,duel,index:int,back:bool,quiet:bool):
	if drawing==null:drawing=Drawing.new()
	drawing.layer(canvas,duel,index,back,quiet)
