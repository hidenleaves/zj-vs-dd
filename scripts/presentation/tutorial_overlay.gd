extends Control
## Field guide. Both text bands stay outside the standing and landing areas.
signal start_requested
signal restart_requested
signal menu_requested

const Print = preload("res://scripts/presentation/manga.gd")
const MENTOR = preload("res://assets/ui/duel/mentor.webp")
const PAPER := Print.PAPER
const MUTED := Print.DIM
const GOLD := Print.GOLD
const CYAN := Print.CYAN
const ORANGE := Print.CORAL
const INK := Print.INK
const PANEL := Color("0e172bf5")
const SUCCESS := Color("87f8b3")
var view: Dictionary = {}
var start_button: Button
var restart_button: Button
var menu_button: Button
var _last_phase := ""

func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	start_button = _make_button("开始训练     ›     ENTER", Rect2(321, 269, 262, 36))
	start_button.pressed.connect(func(): start_requested.emit())
	restart_button = _make_button("再来一局   /   R", Rect2(157, 219, 152, 35))
	restart_button.pressed.connect(func(): restart_requested.emit())
	menu_button = _make_button("返回主菜单   /   ESC", Rect2(333, 219, 152, 35))
	menu_button.pressed.connect(func(): menu_requested.emit())
	sync({"phase": "welcome"})

func _make_button(title: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.text = title
	button.position = rect.position
	button.size = rect.size
	Print.button(button, INK, CYAN, 14)
	add_child(button)
	return button

func sync(data: Dictionary) -> void:
	view = data
	var current_phase := String(view.get("phase", "welcome"))
	start_button.visible = current_phase == "welcome"
	restart_button.visible = current_phase == "practice_over"
	menu_button.visible = current_phase == "practice_over"
	if current_phase != _last_phase:
		_last_phase = current_phase
		if current_phase == "welcome":
			start_button.grab_focus.call_deferred()
		elif current_phase == "practice_over":
			restart_button.grab_focus.call_deferred()
	queue_redraw()


func _text(s:String,x:float,y:float,px:int,c:Color=PAPER,w:int=-1,a:int=0) -> void:
	Print.text(self,s,x,y,px,c,w,a,840 if px>=17 else 620)

func _draw() -> void:
	match String(view.get("phase", "welcome")):
		"welcome":_draw_welcome()
		"lesson", "success":_draw_lesson()
		"practice", "practice_over":_draw_practice()

func _draw_welcome() -> void:
	draw_rect(Rect2(0,0,640,360),INK)
	draw_circle(Vector2(122,164),177,Color("5b2461"))
	draw_circle(Vector2(118,155),163,Color("b43a5a"))
	draw_circle(Vector2(118,155),136,ORANGE)
	Print.tone(self,Vector2(3,3),64,63,Color("3d133476"),5.)
	for j in 18:
		var a := Vector2.RIGHT.rotated(j*.349)
		draw_line(Vector2(126,190)+a*73,Vector2(126,190)+a*232,Color("fff3cb55"),j%3+1)
	Print.skew(self,313,0,440,360,CYAN,-81)
	Print.skew(self,321,0,440,360,PAPER,-81)
	Print.tone(self,Vector2(556,4),18,13,Color("d881681f"),5.)
	Print.tone(self,Vector2(279,286),14,18,Color("40105419"),5.)
	draw_texture_rect(MENTOR,Rect2(-11,2,290,435),false)
	Print.skew(self,20,290,207,46,INK,-10,Color("522840"))
	Print.skew(self,28,285,194,45,Color("a72b50"),-10,PAPER)
	_text("契灵使",38,314,14,PAPER)
	_text("玄 铃",100,316,23,PAPER)
	_text("01",185,313,13,GOLD)
	Print.skew(self,351,38,98,20,INK,-5)
	_text("入 门 卷   /   01",349,52,11,CYAN,98,1)
	_text("新手教程",342,102,38,INK)
	_text("八课  +  实战",512,98,12,Color("9b3151"),89,2)
	draw_line(Vector2(338,113),Vector2(604,113),INK,2)
	draw_line(Vector2(338,113),Vector2(401,113),Color("c12d51"),3)
	var rows := [
		["身法","走位、跳跃与冲刺"],
		["拳法","从直拳起手，接四段连招"],
		["灵契","远攻、召唤灵狼与焚息"],
		["实战","和 ZJ 陪练打完一局"],
	]
	for i in rows.size():
		var y := 141+i*31
		var x := 338-i*4
		Print.skew(self,x,y-15,45,21,INK if i<3 else Color("9b3151"),-4)
		_text(rows[i][0],x-2,y,12,PAPER,45,1)
		_text(rows[i][1],x+56,y,14,INK,212)
	_text("使用当前 P1 键位       /       Esc 返回主菜单",304,331,11,Color("474359"),286,1)

func _draw_lesson() -> void:
	var step := int(view.get("stage_index",0))
	var lesson:Dictionary = view.get("lesson",{})
	var completed := bool(view.get("success"))
	var hue := SUCCESS if completed else CYAN
	draw_rect(Rect2(0,0,640,70),PANEL)
	draw_rect(Rect2(0,69,640,1),Color("536880"))
	Print.skew(self,0,0,79,70,hue,-12)
	_text("%02d"%(step+1),0,35,25,INK,72,1)
	_text("共 08 课",0,55,10,INK,68,1)
	_text(lesson.tag,88,21,11,hue,142)
	_text(lesson.title,87,46,18,PAPER,182)
	for j in int(view.total):
		Print.skew(self,88+20*j,56,16,4,hue if j<step or completed and j==step else GOLD if j==step else Color("43526d"),-2)
	var energy := int(view.get("energy",0))
	_text("灵力  %d"%energy,257,29,11,GOLD if energy>=50 else MUTED,84,1)
	Print.skew(self,269,39,66,6,Color("33455c"))
	Print.skew(self,269,39,energy*.66,6,GOLD)
	draw_line(Vector2(365,9),Vector2(354,60),Color("5d7284"),1.)
	for j in lesson.lines.size():
		_text(lesson.lines[j],379,19+18*j,12,PAPER if j==0 else MUTED,247)
	draw_rect(Rect2(0,300,640,60),PANEL)
	draw_rect(Rect2(0,300,640,1),hue)
	Print.skew(self,0,301,236,59,Color("1d3450") if not completed else SUCCESS,-14)
	if completed:
		_text("本课完成",14,329,17,INK,193,1)
		_text("进入实战" if step==7 else "下一课   ›",14,348,11,INK,193,1)
	else:
		if view.ready:Print.skew(self,0,301,236,59,Color("19505a"),-14)
		_text("追击时机" if view.ready else "再试一次" if view.recovery else "出招提示",16,321,11,hue)
		if step in [1,2,3,4]:
			for j in step:Print.skew(self,91+j*25,314,20,5,hue if j<view.combo_hits else Color("557085"),-2)
		_text(lesson.key_hint,15,344,14,GOLD,197)
	var goals: Array = view.get("goals",[])
	for j in goals.size():
		var done := bool(goals[j].done)
		var x := 246+121*(j%2) if goals.size()>2 else 246
		var y := 325+22*floori(j*.5) if goals.size()>2 else 325+22*j if goals.size()==2 else 336
		var tint := SUCCESS if done else MUTED
		draw_rect(Rect2(x,y-10,10,10),tint,done)
		if done:
			draw_polyline(PackedVector2Array([Vector2(x+1,y-5),Vector2(x+4,y-2),Vector2(x+9,y-9)]),INK,2)
		_text(goals[j].text,x+16,y,12,tint,103 if goals.size()>2 else 247)
	draw_line(Vector2(528,311),Vector2(520,349),Color("5d7284"),1.)
	_text("R     重练本课",538,325,11,PAPER,94)
	_text("Esc  返回菜单",538,347,11,MUTED,94)

func _draw_practice() -> void:
	draw_rect(Rect2(0,0,640,57),PANEL)
	Print.skew(self,272,0,107,56,Color("223049"),-10)
	_text("实战练手",262,23,14,GOLD,116,1)
	_text("简单",262,42,11,PAPER,116,1)
	for i in 2:
		var x := 19+373*i
		var hue := CYAN if i==0 else ORANGE
		var hp := int(view.health if i==0 else view.rival_hp)
		var energy := int(view.energy if i==0 else view.rival_energy)
		_text("玄铃   /   P1" if i==0 else "ZJ   /   陪练",x,22,13,hue,104)
		_text("%d 灵力     %d HP"%[energy,hp],x+97,22,11,PAPER,133,2)
		Print.skew(self,x+2,29,230,9,Color("48546a"),-2)
		Print.skew(self,x+2,29,230*clampf(hp/100.,0,1),9,hue,-2)
		Print.skew(self,x,42,230,4,Color("293f56"),-1)
		Print.skew(self,x,42,energy*2.30,4,GOLD,-1)
	draw_rect(Rect2(0,304,640,56),PANEL)
	_text(view.legend,15,326,12,PAPER,610,1)
	_text("满灵力时按住防御再按技能     /     R  重开练习     /     Esc  返回主菜单",16,348,11,GOLD,608,1)
	if String(view.phase)!="practice_over":return
	draw_rect(Rect2(0,0,640,360),Color("060a16b8"))
	Print.skew(self,143,88,396,188,CYAN,-31)
	Print.skew(self,138,82,396,188,INK,-31)
	Print.tone(self,Vector2(157,96),9,12,Color("5ef6dd32"))
	var result := String(view.get("practice_result",""))
	var title := "实战告捷" if result=="P1 WINS" else "陪练获胜" if result=="P2 WINS" else "平局"
	_text("入 门 卷   /   八 课 完 成",0,112,12,CYAN,640,1)
	_text(title,0,151,27,PAPER,640,1)
	_text("最高连击  %d      ·      用时  %d:%02d"%[view.best,view.clock/3600,view.clock/60%60],0,179,12,GOLD,640,1)
	_text("再试一次，把第四段追踢接进连招。",0,202,11,MUTED,640,1)
