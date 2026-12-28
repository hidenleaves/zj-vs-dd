extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
## Visual only. Use from the p.spirit branch, never from collision sampling.
## 0..15 idle R, 16..31 idle L, 32..43 run R, 44..55 run L.
const FILES := ["idle","idle-left","fh04-right","fh04-left","fh04-right-half","fh04-left-half","fh04-change","fh05-turn","fh05-reverse","fh04-right-body","fh04-left-body","fh04-right-half-body","fh04-left-half-body","fh06-air","fh06-brake"]
const START := [0,16,32,44,56,68,80,96,120,144,156,168,180,192,216]
const SIZE := Vector2(320,256)
static var images: Array[Texture2D] = []
static var _cards: Dictionary = {}
static var _failed: Dictionary = {}

## 56..79 contact in-betweens R/L. 80..95 antic and brake R/L. 96..119 turning to rest. 120..143 reversal at takeoff.
## This bookkeeping lives on the display sampler; no reads from combat or contact.
const START_R := [80,81,82,83]
const START_L := [88,89,90,91]
const STOP_R := [84,85,86,87]
const STOP_L := [92,93,94,95]
const TURN_RUN_R := [132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 143]
const TURN_RUN_L := [120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131]
const TURN_REST_R := [109,107,106,105,104,103,102,100,99,98,97,96]
const TURN_REST_L := [117,118,119,100,102,103,104,105,115,114,113,112]
const HISTORY := &"_fh05_pose"
static func track(motion) -> void:
	if motion.using_sheet or motion.down_visual >= 0 or motion.clip not in [&"idle",&"run"]:
		if motion.has_meta(HISTORY):
			motion.remove_meta(HISTORY)
		return
	var left:bool = motion.facing < 0
	var running:bool = motion.clip == &"run"
	if not motion.has_meta(HISTORY):
		motion.set_meta(HISTORY,[running,left,[],0,12,motion.frame])
		return
	var data:Array = motion.get_meta(HISTORY)
	data[4]=mini(12,data[4]+1)
	if data[0] != running or data[1] != left:
		if running and data[0]:
			data[4] = 0 if data[4]>=12 else maxi(0,11-data[4])
			data[2] = [] # Continuous running follows the same contact phase in the other direction.
		elif data[1] != left:
			data[4]=12
			data[2] = (TURN_RUN_L if left else TURN_RUN_R) if running else (TURN_REST_L if left else TURN_REST_R)
		else:
			data[4]=12
			data[2] = (START_L if left else START_R) if running else (STOP_L if left else STOP_R)
			if not running and data[5] in [0,6]:
				data[2]=[221,222,223,94,95] if left else [217,218,219,86,87]
		data[0] = running
		data[1] = left
		data[3] = 0
	elif data[3] < data[2].size():
		data[3] += 1
	data[5]=motion.frame

static func index(motion) -> int:
	if motion == null or motion.using_sheet or motion.down_visual >= 0:
		return -1
	var left:bool = motion.facing < 0
	var f:int = motion.frame
	if motion is Object and motion.has_meta(HISTORY):
		var data:Array = motion.get_meta(HISTORY)
		if data[1] == left and motion.clip == (&"run" if data[0] else &"idle") and data[3] < data[2].size():
			return data[2][data[3]]
	if motion.clip == &"idle" and f >= 0 and f < 16:
		return f + (16 if left else 0)
	if motion.clip == &"run" and f >= 0 and f < 12:
		var extra=112 if motion.has_meta(HISTORY) and motion.get_meta(HISTORY)[4]<12 else 0
		if motion.time % 2:
			return f + extra + (68 if left else 56)
		return f + extra + (44 if left else 32)
	return -1

static func card(motion) -> Texture2D:
	if not Engine.has_meta("hd_action_sheets"):
		return null
	return cell(index(motion))

static func draw_cub(canvas,motion,feet:Vector2,tint:Color):
	if not Engine.has_meta("hd_action_sheets") or motion==null or not motion.has_meta(HISTORY):return
	var state:Array=motion.get_meta(HISTORY)
	if state[4]>=12 or index(motion) not in range(144,192):return
	var tex=cell(192+int(state[4])+(0 if state[1] else 12))
	if tex:canvas.draw_texture_rect(tex,rect(feet,tex),false,tint)

static func cell(id:int) -> Texture2D:
	if id < 0:
		return null
	if _cards.has(id):
		Sheets.use(_cards[id].atlas)
		return _cards[id]
	var page := START.size()-1
	while page > 0 and id < START[page]:
		page -= 1
	if _failed.has(page):
		return null
	var path := Sheets.ROOT.path_join("FoxHD").path_join(FILES[page] + ".png")
	if not FileAccess.file_exists(path.get_basename()+".hdb"):
		return null
	var raw := Sheets.image(path)
	var rows := 3 if page in [2,3,4,5,9,10,11,12] else (6 if page in [7,8,13] else 2 if page==14 else 4)
	var cell_size := Vector2(320,320) if page in [7,8,13] else SIZE
	if raw == null or raw.get_size()!=Vector2i(1280,int(cell_size.y)*rows):
		_failed[page]=true
		push_error("Unexpected Xuanling HD atlas %s" % path)
		return null
	raw.generate_mipmaps()
	var texture := ImageTexture.create_from_image(raw)
	images.append(texture)
	for f in rows*4:
		var item := AtlasTexture.new()
		item.atlas=texture
		item.region=Rect2(Vector2(f%4,f/4)*cell_size,cell_size)
		item.filter_clip=true
		_cards[START[page]+f]=item
	Sheets.track(texture,_cards,range(START[page],START[page]+4*rows),images)
	return _cards[id]


## A 64-source-pixel headroom for the cub. Visible body and foot coordinates stay fixed.
static func rect(feet: Vector2, tex: Texture2D) -> Rect2:
	if tex is AtlasTexture and tex.atlas in images and tex.region.size == Vector2(320,320):
		return Rect2(feet-Vector2(40,74),Vector2(80,80))
	return Rect2(feet-Vector2(40,58),Vector2(80,64))
