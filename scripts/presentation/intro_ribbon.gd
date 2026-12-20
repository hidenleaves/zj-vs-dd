extends Control
## Captions travel with the two existing shutters, on the same frame clock.
const Panels=preload("res://scripts/presentation/duel_panels.gd")
const Print=preload("res://scripts/presentation/manga.gd")
const HINTS=[
	"平坦天台  ·  近身按住防御，抓准时机可完美防御。",
	"三处街铺可落脚，从右侧矮檐再跳一次可登上高楼。",
	"回廊没有高台，冲刺可以穿过对手，换到背后出招。",
	"借月下的长屋脊换位，沿屋脊两端可落回地面。",
	"两尊石狮之间有四根石柱，金色边沿标出落脚点。",
	"先跳上中央平台，再向两侧跃上浮空甲板。"
]
var hud
var frame:=0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func sync(f:int):
	frame=f
	# Only one stage number during the countdown. The lock overlaps the
	# small in-fight chip, so return it once the shutters have cleared.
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
	for i in 2:
		var fighter=hud.duel.players[i]
		var id:=Panels.slot(fighter)
		var facing:=1 if i==0 else -1
		var hue:Color=hud.COLORS[i]
		var sign:="P%d"%(i+1)
		if i==1 and NetRoom.cpu_battle():sign="CPU"
		elif direct or room:sign="我方" if seat==i else "对手"
		elif i==1 and GameInput.solo:sign="CPU"
		draw_set_transform(Vector2(i*640,-shift),0,Vector2(facing,1))
		Print.skew(self,0,6,132,42,Print.INK,-14)
		if id>=0 and Panels.TEX[id]!=null:
			var q:=PackedVector2Array([Vector2(0,7),Vector2(127,7),Vector2(113,48),Vector2(0,48)])
			Panels._paint(self,id,q,Vector2(58,28),111.,1.)
		else:
			Print.skew(self,24,10,68,34,Color(hue,.21),-11)
		draw_line(Vector2(126,6),Vector2(112,48),hue,2.)
		Print.skew(self,143,13,41,28,hue,-8)
		draw_set_transform(Vector2(0,-shift))
		Print.text(self,sign,136 if i==0 else 458,32,13,Print.INK,46,1,860)
		var title:String=hud._fighter_title(i,fighter)
		Print.text(self,title,184 if i==0 else 382,33,17,Print.PAPER,74,1,830)
	draw_set_transform(Vector2(0,-shift))
	Print.text(self,mode,255,20,10,Print.GOLD,130,1,750)
	Print.text(self,GameInput.map_name(),251,39,15,Print.PAPER,138,1,850)
	draw_set_transform(Vector2(0,shift))
	Print.skew(self,25,319,80,25,Print.PAPER,-6)
	Print.text(self,"场地提示",22,336,13,Print.INK,80,1,850)
	Print.text(self,HINTS[clampi(GameInput.map_id,0,HINTS.size()-1)],118,336,13,Print.PAPER,419,0,650)
	for i in 3:
		var at:=Vector2(554+i*20,325)
		var on:=frame>=25+i*60
		Print.skew(self,at.x,at.y,13,14,Color("ffcf79") if on else Color("535270"),-5)
	draw_set_transform(Vector2.ZERO)
