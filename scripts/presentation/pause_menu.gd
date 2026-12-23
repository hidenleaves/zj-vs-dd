extends Control
## The diagram reads InputMap, including player two's actual gamepad and aliases.
signal resume
signal restart
signal quit
signal next_drill

const Hud = preload("res://scripts/presentation/duel_hud.gd")
const Print = Hud.Print
const COLORS = Hud.COLORS
const INK = Print.INK
const PAPER = Print.PAPER
const Roster = preload("res://scripts/characters/roster.gd")
var hud
var page := "main"
var _main: VBoxContainer
var _resume: Button
var _back: Button
var _restart_button: Button
var _controls_button: Button
var _leave: Button
var drill_button: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_main = VBoxContainer.new()
	_main.add_theme_constant_override(&"separation", 9)
	add_child(_main)
	var title := Label.new()
	title.text = "对局暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",Print.face(840))
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_color_override("font_color",PAPER)
	_main.add_child(title)
	_resume = _button("继续对局",resume.emit)
	_restart_button = _button("重新开始",restart.emit)
	_leave = _button("返回主菜单",quit.emit)
	drill_button=_button("切换陪练",next_drill.emit)
	drill_button.hide()
	_controls_button=_button("操作一览",_show_controls)
	for b in [_resume,_restart_button,drill_button,_controls_button,_leave]:
		_main.add_child(b)
	_main.position = Vector2(330,79)
	_main.size = Vector2(184,200)
	_back = _button("返回暂停菜单",_show_main)
	_back.position = Vector2(228,292)
	add_child(_back)

var _touch
const SKINS:=preload("res://scripts/mobile/touch_pad.gd").SKIN_NAMES

func attach_pad(pad) -> void:
	_touch=pad
	_controls_button.pressed.disconnect(_show_controls)
	_controls_button.pressed.connect(_cycle_skin)
	_update_skin_label()

func _cycle_skin() -> void:
	if _touch.has_method("set_skin"):
		_touch.set_skin((int(_touch.skin)+1)%SKINS.size())
		_update_skin_label()

func _update_skin_label() -> void:
	var style:int=int(_touch.get("skin")) if _touch.has_method("set_skin") else 0
	_controls_button.text="按键  /  "+SKINS[style]+"  ›"

func open(target: String) -> void:
	page = target
	_main.visible = target=="main"
	_back.visible = target=="controls"
	var streak:bool = hud!=null and hud.outcome_owner
	var practice:bool = hud!=null and hud.training
	drill_button.visible=practice
	if practice:
		var dummy=hud.duel.players[1]
		drill_button.text="陪练  /  "+dummy.NAMES[dummy.drill]+"  ›"
	_main.position.y=61 if practice else 79
	_main.add_theme_constant_override(&"separation",5 if practice else 9)
	_restart_button.text = "重试本境" if streak else "复位训练" if hud and hud.training else "重新开始"
	_leave.text = "结束挑战" if streak else "返回主菜单"
	visible = true
	queue_redraw()
	if target=="main": _resume.grab_focus()
	else: _back.grab_focus()

func close() -> void:
	visible = false

func _show_controls() -> void:
	open("controls")

func _show_main() -> void:
	open("main")

func _button(title:String, action:Callable) -> Button:
	var button := Button.new()
	button.text=title
	button.custom_minimum_size=Vector2(184,31)
	Print.button(button,Print.NAVY,Print.CYAN,14)
	button.pressed.connect(action)
	return button

func _text(s:String,x:float,y:float,px:int,c:Color,w:float=-1,align:int=0):
	Print.text(self,s,x,y,px,c,w,align,800 if px>=15 else 620)

func _draw() -> void:
	if hud==null or hud.duel==null:return
	draw_rect(Rect2(0,0,640,360),Color("080b1dcc"))
	if page=="controls":
		_draw_controls()
		return
	Print.skew(self,118,58,456,253,Print.CORAL,-42)
	Print.skew(self,113,52,456,253,INK,-42,PAPER)
	Print.skew(self,113,52,195,253,PAPER,-42)
	Print.tone(self,Vector2(122,61),31,9,Color("482b4e21"))
	Print.tone(self,Vector2(519,64),6,10,Color("cfffea36"))
	Print.skew(self,124,79,143,22,INK,-5)
	var mode := "自由训练" if hud.training else "六境连战" if hud.outcome_owner else "人机对战" if GameInput.solo else "同屏对战"
	_text(mode,120,95,13,Print.CYAN,144,1)
	_text(GameInput.map_name(),105,135,21,INK,157,1)
	var tick:int = hud.duel.tick
	_text("%02d:%02d"%[tick/3600,tick/60%60],103,160,13,Color("8a3753"),156,1)
	for i in 2:
		var p=hud.duel.players[i]
		var x:=110-i*6
		var y:=193+i*41
		var name_text:String = Roster.CHARACTER_NAMES.get(Roster.character_id(p.kind,p.spirit),"P%d"%(i+1))
		_text(name_text,x,y,13,INK,84)
		_text("%d HP"%p.health,x+81,y,11,INK,59,2)
		Print.skew(self,x,y+7,141,6,Color("d1bfb8"),-1)
		Print.skew(self,x,y+7,clampf(p.health*.01,0,1)*141,6,Color("15817b") if i==0 else Color("c3433f"),-1)
	if _touch:
		_text("上推跳跃 · 双下穿台",87,281,11,INK,159,1)
		_text("切换陪练会复位双方" if hud.training else "防御 + 远攻可组合出招",312,294 if hud.training else 289,11,Print.DIM,200,1)
		return
	_text("Esc   /   Start    继续",87,281,11,INK,159,1)
	_text("切换陪练会复位双方" if hud.training else "Tab  查看操作",312,294 if hud.training else 289,11,Print.DIM,200,1)

func _draw_controls() -> void:
	Print.skew(self,54,35,556,241,Print.CYAN,-20)
	Print.skew(self,49,30,556,241,INK,-20,PAPER)
	Print.skew(self,52,22,143,35,PAPER,-9)
	_text("操作一览",46,47,18,INK,144,1)
	_text("按住防御 + 技能    /    满灵力释放大招",215,50,12,Print.GOLD,360,2)
	var x0 := 137
	for j in 8:
		_text(["左移","右移","跳跃","冲刺","普攻","防御","技能","远攻"][j],x0+j*55,83,12,PAPER,44,1)
	var solo:bool = GameInput.solo or hud.training
	var lines := 2 if solo else 4
	for i in lines:
		var y := 94+i*30
		var seat := i/2
		var device := i%2
		var hue:Color = COLORS[seat]
		_text("P%d  %s"%[seat+1,"键鼠" if device==0 else "手柄"],57,y+17,11,hue,66,1)
		for j in 8:
			var action := StringName("p%d_"%(seat+1)+Hud.SUFFIX[j])
			var key := GameInput.device_text(action,device)
			if device==0:
				var mouse := GameInput.device_text(action,2)
				if not mouse.is_empty(): key = mouse if key.is_empty() else key+"/"+mouse
			Print.key(self,key if key!="" else "—",Rect2(x0+j*55,y,44,22),hue)
	if solo:
		var info: String="对手由电脑控制    /    "+GameInput.ai_level_name()
		if hud.training:
			var dummy=hud.duel.players[1]
			info=dummy.NAMES[dummy.drill]+"    /    "+dummy.INFO[dummy.drill]
		_text(info,62,178,13,Print.CYAN,512,1)
		_text("可在主菜单的「按键设置」里更改操作。",62,199,11,Print.DIM,512,1)
	draw_line(Vector2(60,215),Vector2(560,215),Color("415470"))
	_text("F1  判定框      F2  %s      Tab  收起      Esc  继续"%("恢复特效" if hud.reduced else "精简特效"),51,238,12,Print.GOLD,526,1)
	var note := "R  重试本境会消耗一次重试机会" if hud.outcome_owner else "R  复位训练" if hud.training else "R  重新开始"
	_text(note+"      /      手柄 Start  暂停或继续",51,258,11,Print.DIM,526,1)
