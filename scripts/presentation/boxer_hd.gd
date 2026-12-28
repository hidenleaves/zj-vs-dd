extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
## Display-only samples. Keep texture() and _stride_tick under BoxerMotion.
const FILES := ["idle","idle-left","run","run-left","changes","changes-left","protect","protect-left","haltstep","haltstep-left","jab","jab-left","reach","reach-left"]
const START := [0,16,32,56,80,116,152,168,184,192,200,216,232,240]
const SIZE := Vector2(320,256)
static var images:Array[Texture2D] = []
static var _cards:Dictionary = {}
static var _failed:Dictionary = {}

## Update once per sampled pose. Re-reading the same display cell never consumes a tick.
const HISTORY := &"_bh03_pose"
const START_RUN := [0,1,2,3,4]
const STOP_LOADED := [0,1,2,3,4,5,6,7]
const STOP_NEAR := [5,6,7,8,9,10,11]
const STOP_FAR := [31,32,33,34,35,11]
const TURN_RUN := [12,13,14,15,16,17,18,19,20,21,22,23]
const TURN_STOP := [24,25,26,27,28,29,30,18,19,20]
const TURN_IDLE := [12,13,14,15,16,17,18,19,20]
const TURN_REVERSE := [24,25,26,27,28,29,30,18,19,20,21,22,23]
static func track(motion) -> void:
	if motion._tumble>=0 or motion._move!=0 or motion.clip not in [&"idle",&"run"]:
		if motion.has_meta(HISTORY):motion.remove_meta(HISTORY)
		return
	var left:bool=motion.facing<0
	var running:bool=motion.clip==&"run"
	if not motion.has_meta(HISTORY):
		motion.set_meta(HISTORY,[running,left,[],0,80,motion._stride_tick,0])
		return
	var data:Array=motion.get_meta(HISTORY)
	if running!=data[0] or left!=data[1]:
		data[4]=116 if data[1] else 80
		if left!=data[1]:
			if running:
				data[4]=116 if left else 80
				data[2]=[] if data[0] else START_RUN
				if data[0]:
					# Contact advances by 3 per tick. Offset the new drawing by the
					# opposite boot distance plus one step, without restarting movement.
					var last:int=data[5]
					var new_tick:int=[10,9,8,7,6,5,4,3,2,1,0,12,22,21,20,19,18,17,16,15,14,13,12,0][last]
					data[6]=posmod(new_tick-motion._stride_tick,24)
			else:
				data[2]=TURN_STOP if data[0] else TURN_IDLE
		else:
			if not running and data[5] in [13,14,15]:
				data[4]=192 if left else 184
				data[2]=STOP_LOADED
			else:
				data[2]=START_RUN if running else (STOP_NEAR if data[5]>=12 else STOP_FAR)
		data[0]=running
		data[1]=left
		if not running or not data[0]:data[6]=0
		data[3]=0
	elif data[3]<data[2].size():
		data[3]+=1
	data[5]=posmod(motion._stride_tick+data[6],24)

# The same jab has a compressed follow-through on a nearby guard.
# Only the actual contact can change the drawing. These choices never feed combat.
const JAB=[0,2,3,4,18,18,17,4,7,7,2,2,13,13,14,14,14,15,15,15,0]
const STOP_JAB=[0,2,3,3,3,7,7,2,2,13,13,13,14,14,14,15,15,15,15,0,0]
const CROSS=[13,9,12,10,21,22,23,23,22,6,5,21,20,11,10,9,12,12,13,14,15]
static func strike(motion)->int:
	var close=motion.get_meta(&"_checked_jab",false)
	var seq=CROSS if motion._move==2 else (STOP_JAB if close else JAB)
	var id=seq[clampi(motion.time,0,seq.size()-1)]
	return (232 if id>=16 else 200)+(8 if motion.facing<0 and id>=16 else 16 if motion.facing<0 else 0)+(id%16)

static func index(motion) -> int:
	if motion == null or motion.get("_stride_tick")==null:
		return -1
	if motion._move in [1,2] and motion._tumble<0:return strike(motion)
	if motion._tumble>=0 or motion._move!=0:
		return -1
	var left:bool=motion.facing<0
	var protect:int=168 if left else 152
	if motion.clip==&"guard":
		if motion._block_tick>=0 and motion._block_tick<8:
			return protect+[8,9,9,10,10,11,11,12][motion._block_tick]
		var age:int=maxi(0,motion.time)
		if age<4:return protect+[0,2,3,4][age]
		return protect+[4,5,6,7,6,5][(age-4)/4%6]
	if motion.clip==&"idle" and motion.time>=0 and motion.time<5 and motion._came_from==&"guard":
		return protect+[12,2,13,14,15][motion.time]
	if motion.clip==&"idle" and motion.time>=0 and motion.time<5 and motion._came_from==&"jump_fall":
		return -1
	if motion is Object and motion.has_meta(HISTORY):
		var data:Array=motion.get_meta(HISTORY)
		if data[1]==left and motion.clip==(&"run" if data[0] else &"idle") and data[3]<data[2].size():
			return data[4]+data[2][data[3]]
	if motion.clip==&"run":
		var stride:int=motion.get_meta(HISTORY)[5] if motion.has_meta(HISTORY) else motion._stride_tick
		return (56 if left else 32)+stride if stride>=0 and stride<24 else -1
	if motion.clip==&"idle":
		var f:int=motion.frame
		if f>=0 and f<16:
			return (16 if left else 0)+f
	return -1

static func card(motion)->Texture2D:
	if not Engine.has_meta("hd_action_sheets"):
		return null
	var id:=index(motion)
	if id<0:return null
	if _cards.has(id):
		Sheets.use(_cards[id].atlas)
		return _cards[id]
	var page:=START.size()-1
	while page>0 and id<START[page]:page-=1
	if _failed.has(page):return null
	var path:=Sheets.ROOT.path_join("BoxerHD").path_join(FILES[page]+".png")
	if not FileAccess.file_exists(path.get_basename()+".hdb"):return null
	var img:=Sheets.image(path)
	var cols:=4 if page<2 or page>=6 else 6
	var rows:=4 if page in [10,11] else 2 if page>=8 else 6 if page in [4,5] else 4
	if img==null or img.get_size()!=Vector2i(cols*320,rows*256):
		_failed[page]=true
		push_error("Unexpected Boxer HD atlas %s"%path)
		return null
	img.generate_mipmaps()
	var tex:=ImageTexture.create_from_image(img)
	images.append(tex)
	for f in cols*rows:
		var item:=AtlasTexture.new()
		item.atlas=tex
		item.region=Rect2(Vector2(f%cols,f/cols)*SIZE,SIZE)
		item.filter_clip=true
		_cards[START[page]+f]=item
	Sheets.track(tex,_cards,range(START[page],START[page]+cols*rows),images)
	return _cards[id]

static func body(motion)->Texture2D:
	var tex:=card(motion)
	return tex if tex else motion.battle_texture()
