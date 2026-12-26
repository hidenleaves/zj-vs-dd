extends Control
## Portraits and captions follow the intro clock.
const Paint = preload("res://scripts/presentation/fx/painted.gd")
const BANNERS = preload("res://assets/vfx/painted/banners.png")
const Panels=preload("res://scripts/presentation/duel_panels.gd")
const Print=preload("res://scripts/presentation/manga.gd")
const HINTS=[
	"天台两翼  ·  近身按住防御，抓准时机可完美防御。",
	"两侧矮檐可落脚，再向中央跳一次登上高楼。",
	"从两侧镜台跃向中央，抢占回廊最高处。",
	"借月下的长屋脊换位，沿屋脊两端可落回地面。",
	"两尊石狮之间有四根石柱，金色边沿标出落脚点。",
	"宽阔长街利于远攻，借两侧甲板避开地面弹道。"
]
const TOUCH_HINTS=[
	"攻击命中前点按防御，抓准时机触发完防",
	"借矮檐登上高楼，摇杆向下双拨可穿台",
	"上拨摇杆跃上镜台，再跳向中央回廊",
	"摇杆向下双拨，可从屋脊落回地面",
	"石柱的金边可以落脚，向上拨动摇杆起跳",
	"借两侧甲板避开弹道，拉开距离后远攻"
]
var hud
var frame:=0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func sync(f:int):
	frame=f
	if hud!=null:hud.intro_shutters=frame<238
	queue_redraw()

func _draw():
	if hud==null or hud.duel==null:return
	var pct:=smoothstep(0.,17.,frame)*(1.-smoothstep(205.,238.,frame))
	if pct<=0.:return
	var shift:=roundf((1.-pct)*60.)
	var room:=NetRoom.phase>=NetRoom.LOADING
	var direct:=NetDuel.phase>=NetDuel.LOADING
	var seat:=NetRoom.seat if room else NetDuel.seat
	var mode:="联机对战" if room or direct else ("人机对战" if GameInput.solo else "同屏对战")
	if NetRoom.cpu_battle():mode="联机人机  ·  "+GameInput.ai_level_name(NetRoom.ai_level)
	if hud.round_mark!="":mode=hud.round_mark
	if hud.touch_play and hud.duel.relay:mode="三人接力"
	draw_set_transform(Vector2(0,-shift))
	Paint.stamp(self,BANNERS,Vector2i(1,3),0,Rect2(88,-13,464,77))
	for i in 2:
		var fighter=hud.duel.players[i]
		var id:=Panels.slot(fighter)
		var facing:=1 if i==0 else -1
		var hue:Color=hud.COLORS[i]
		var sign:="P%d"%(i+1)
		if i==1 and NetRoom.cpu_battle():sign="CPU"
		elif direct or room:sign="我方" if seat==i else "对手"
		elif i==1 and GameInput.solo:sign="CPU"
		if hud.touch_play:
			sign="我方" if (seat==i if direct or room else i==0) else "电脑" if NetRoom.cpu_battle() or not (direct or room) else "对手"
		draw_set_transform(Vector2(i*640,-shift),0,Vector2(facing,1))
		if id>=0 and Panels.art(id)!=null:
			var q:=PackedVector2Array([Vector2(0,7),Vector2(127,7),Vector2(113,48),Vector2(0,48)])
			Panels._paint(self,id,q,Vector2(58,28),111.,1.)
		draw_set_transform(Vector2(0,-shift))
		Print.text(self,sign,136 if i==0 else 458,32,13,hue,46,1,860)
		var title:String=hud._fighter_title(i,fighter)
		Print.text(self,title,184 if i==0 else 382,33,17,Print.PAPER,74,1,830)
	draw_set_transform(Vector2(0,-shift))
	Print.text(self,mode,255,20,12 if hud.touch_play else 10,Print.GOLD,130,1,750)
	Print.text(self,GameInput.map_name(),251,39,15,Print.PAPER,138,1,850)
	draw_set_transform(Vector2(0,shift))
	Paint.stamp(self,BANNERS,Vector2i(1,3),1,Rect2(27,303,586,55))
	if hud.touch_play:
		var tip:String=TOUCH_HINTS[clampi(GameInput.map_id,0,TOUCH_HINTS.size()-1)]
		Print.text(self,tip,85,336,15,Print.PAPER,470,1,740)
		draw_set_transform(Vector2.ZERO)
		return
	Print.text(self,"场地提示",51,336,13,Print.GOLD,80,1,850)
	Print.text(self,HINTS[clampi(GameInput.map_id,0,HINTS.size()-1)],146,336,13,Print.PAPER,430,0,650)
	draw_set_transform(Vector2.ZERO)
