extends Control
## A draft is private to this editor until Save succeeds. All coordinates are
## the combat viewport's logical pixels, including desktop preview events.
signal closed
const Layout=preload("res://scripts/mobile/pad_layout.gd")
const SkinArt=preload("res://scripts/mobile/pad_skin.gd")
const Art=preload("res://scripts/presentation/manga.gd")
const KEYS:=["stick","attack","guard","burst","ranged","skill","ultimate"]
const NAMES:=["摇杆","普攻","防御","冲刺","远攻","技能","奥义"]
const SHORT:=["","攻","守","闪","远","技","奥义"]
const RADII:=[46.,31.,23.,22.,22.,23.,24.]
const TOOLS:={
	"slot0":Rect2(101,6,46,31),"slot1":Rect2(149,6,46,31),"slot2":Rect2(197,6,46,31),
	"mirror":Rect2(261,6,66,31),"reset":Rect2(331,6,67,31),
	"dock":Rect2(405,6,65,31),"cancel":Rect2(477,6,68,31),"save":Rect2(550,6,76,31),
	"next":Rect2(12,44,83,33),"scale":Rect2(140,44,119,33),
	"opacity":Rect2(331,44,119,33),"swap":Rect2(476,44,69,33),"hidden":Rect2(550,44,76,33)
}
const FREE:=-9
const MOUSE:=-2
var layout:Layout
var selected:="attack"
var skin:=-1
var swapping:=false
var _docked_low:=false
var _pointer:=FREE
var _drag:=""
var _grab:=Vector2.ZERO
var _start:=Vector2.ZERO
var _before:=0.
var _closing:=false
var _notice:=""
var _glyphs:Dictionary={}

class Glyph extends Control:
	var key:=""
	var label:=""
	var radius:=0.
	var style:=0
	var marked:=false
	var suppressed:=false
	func _draw() -> void:
		if key=="stick":
			SkinArt.stick(self,style,Vector2.ZERO,Vector2.ZERO,false)
		else:
			SkinArt.button(self,style,key,label,Vector2.ZERO,radius,true,false,0.,1.)
		if suppressed:
			var d:=Vector2(radius*.69,radius*.69)
			draw_line(-d,d,Art.INK,4.,true)
			draw_line(-d,d,Art.CORAL,2.,true)
		if marked:
			for i in 4:
				var a:=i*PI*.5
				draw_arc(Vector2.ZERO,radius+5.,a-.32,a+.32,12,Art.CYAN,2.5,true)

class Backdrop extends Control:
	func _draw() -> void:
		draw_rect(Rect2(0,0,640,360),Color("07122880"))
		for i in 15:
			var x:=i*48.
			draw_line(Vector2(x,0),Vector2(x-110.,360),Color("84eee510"),.8)

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade:=Backdrop.new()
	shade.mouse_filter=MOUSE_FILTER_IGNORE
	shade.show_behind_parent=true
	add_child(shade)
	if not layout:layout=Layout.new()
	if skin<0:
		var cfg:=ConfigFile.new()
		skin=0
		if cfg.load("user://mobile_pad.cfg")==OK:
			var id=cfg.get_value("pad","skin",0)
			if id is int:skin=clampi(id,0,3)
	for i in KEYS.size():
		var glyph:=Glyph.new()
		glyph.mouse_filter=MOUSE_FILTER_IGNORE
		glyph.key=KEYS[i]
		glyph.label=SHORT[i]
		glyph.radius=RADII[i]
		glyph.style=skin
		_glyphs[glyph.key]=glyph
		add_child(glyph)
	resized.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if not layout:return
	for key:String in _glyphs:
		var glyph:Glyph=_glyphs[key]
		glyph.position=layout.center(key)
		glyph.scale=Vector2.ONE*layout.scale_for(key)
		glyph.marked=key==selected
		glyph.show_behind_parent=true
		if glyph.marked:glyph.move_to_front()
		glyph.suppressed=layout.hidden(key)
		glyph.modulate.a=.42 if glyph.suppressed else layout.opacity(key)
		glyph.queue_redraw()
	queue_redraw()

func action_rect(key:String) -> Rect2:
	var r:Rect2=TOOLS.get(key,Rect2())
	if _docked_low:r.position.y+=278
	return r

func cancel_edit() -> void:
	_finish(false)

func _finish(save:bool) -> void:
	if _closing:return
	if save and layout.save()!=OK:
		_notice="保存失败，请检查存储空间"
		queue_redraw()
		return
	_closing=true
	hide()
	closed.emit()
	queue_free()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_release(true)

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or _closing:return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:_press(event.index,make_canvas_position_local(event.position))
		elif _pointer==event.index:_release(event.canceled,make_canvas_position_local(event.position))
	elif event is InputEventScreenDrag:
		if _pointer==event.index:_move(make_canvas_position_local(event.position))
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
			if event.pressed:_press(MOUSE,make_canvas_position_local(event.position))
			elif _pointer==MOUSE:_release(event.canceled,make_canvas_position_local(event.position))
	elif event is InputEventMouseMotion:
		if _pointer==MOUSE:_move(make_canvas_position_local(event.position))
	elif event is InputEventKey:
		if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:_finish(false)
	else:return
	get_viewport().set_input_as_handled()

func _press(index:int,at:Vector2) -> void:
	if _pointer!=FREE:return
	_notice=""
	for key:String in TOOLS:
		if not action_rect(key).has_point(at):continue
		_pointer=index
		_drag=key
		if key in ["scale","opacity"]:
			_start=layout.center(selected)
			_before=layout.scale_for(selected) if key=="scale" else layout.opacity(selected)
			_move(at)
		queue_redraw()
		return
	var best:=""
	var distance:=INF
	for i in KEYS.size():
		var key:String=KEYS[i]
		var d:=layout.center(key).distance_to(at)
		if d<=RADII[i]*layout.scale_for(key)+4. and (d<distance or (is_equal_approx(d,distance) and key==selected)):
			distance=d
			best=key
	if best.is_empty():
		swapping=false
	elif swapping:
		if best!="stick" and best!=selected:
			layout.swap(selected,best)
			swapping=false
		else:_notice="请点另一枚战斗按键"
	else:
		selected=best
		_pointer=index
		_drag="position"
		_start=layout.center(best)
		_grab=at-_start
	_refresh()

func _move(at:Vector2) -> void:
	match _drag:
		"position":
			layout.move(selected,at-_grab)
			var y:=layout.center(selected).y
			if y<100:_docked_low=true
			elif y>260:_docked_low=false
		"scale","opacity":
			var rect:=action_rect(_drag)
			var ratio:=clampf((at.x-rect.position.x-6.)/(rect.size.x-12.),0.,1.)
			if _drag=="scale":layout.set_scale_for(selected,snappedf(lerpf(.75,1.4,ratio),.01))
			else:layout.set_opacity(selected,snappedf(lerpf(.2,1.,ratio),.01))
		_:return
	_refresh()

func _release(canceled:bool,at:=Vector2.ZERO) -> void:
	if _pointer==FREE:return
	var key:=_drag
	_pointer=FREE
	_drag=""
	if canceled:
		match key:
			"position":layout.move(selected,_start)
			"scale":
				layout.set_scale_for(selected,_before)
				layout.move(selected,_start)
			"opacity":layout.set_opacity(selected,_before)
	elif action_rect(key).has_point(at):
		swapping=key=="swap" and selected!="stick" and not swapping
		match key:
			"slot0","slot1","slot2":
				layout.select_slot(int(key.right(1)))
				_docked_low=false
			"next":selected=KEYS[(KEYS.find(selected)+1)%KEYS.size()]
			"dock":_docked_low=not _docked_low
			"mirror":layout.mirror()
			"reset":
				layout.reset_slot()
				_docked_low=false
			"hidden":layout.set_hidden(selected,not layout.hidden(selected))
			"save","cancel":
				_finish(key=="save")
				return
	_refresh()

func _tab(key:String,label:String,active:=false,hue:=Art.CYAN,disabled:=false) -> void:
	var rect:Rect2=TOOLS[key].grow(-2.)
	var lit:=active or _drag==key
	var fill:=hue if lit else Color("21344b")
	var edge:=hue if lit else Color("456076")
	var text:=Art.INK if lit else Art.PAPER
	if disabled:
		fill=Color("152333")
		edge=Color("213547")
		text=Color("708091")
	Art.skew(self,rect.position.x+2.,rect.position.y,rect.size.x-1.,rect.size.y,fill,-4.,edge,1.)
	Art.text(self,label,rect.position.x,rect.get_center().y+4.,12,text,rect.size.x,1,850)

func _slider(key:String,caption:String,value:float,minimum:float,maximum:float) -> void:
	var r:Rect2=TOOLS[key]
	var ratio:=inverse_lerp(minimum,maximum,value)
	var start:=Vector2(r.position.x+6.,r.get_center().y)
	var end:=Vector2(r.end.x-6.,start.y)
	var thumb:=start.lerp(end,ratio)
	var col:=Art.GOLD if _drag==key else Art.CYAN
	Art.text(self,caption,r.position.x-39.,r.position.y+12.,10,Art.DIM,38.,1)
	Art.text(self,"%d%%"%roundi(value*100),r.position.x-39.,r.position.y+26.,11,Art.PAPER,38.,1,850)
	draw_line(start,end,Color("385069"),4.)
	draw_line(start,thumb,col,4.)
	draw_circle(thumb,6.5,Art.INK,true,-1,true)
	draw_circle(thumb,5.,col,true,-1,true)

func _draw() -> void:
	if not layout:return
	draw_set_transform(Vector2(0,278 if _docked_low else 0))
	draw_rect(Rect2(0,0,640,82),Color("0c192bf9"))
	Art.tone(self,Vector2(2,1),19,7,Color("52e4ce32"))
	Art.skew(self,3,10,4,22,Art.CYAN,-3.)
	Art.text(self,"按键布局",14,28,17,Art.PAPER,82,0,900)
	draw_line(Vector2(12,40),Vector2(628,40),Color("314157"),.9)
	draw_line(Vector2(0,82),Vector2(640,82),Color("52e4ceab"),1.4)
	for i in 3:_tab("slot"+str(i),["一","二","三"][i],layout.slot==i)
	_tab("mirror","镜像")
	_tab("reset","重置")
	_tab("dock","工具栏 ↑" if _docked_low else "工具栏 ↓")
	_tab("cancel","取消")
	_tab("save","保存",true,Art.GOLD)
	_tab("next",NAMES[KEYS.find(selected)]+"  ›",true)
	_slider("scale","大小",layout.scale_for(selected),.75,1.4)
	_slider("opacity","透明度",layout.opacity(selected),.2,1.)
	_tab("swap","互换",swapping,Art.GOLD,selected=="stick")
	_tab("hidden","显示" if layout.hidden(selected) else "隐藏",layout.hidden(selected),Art.CORAL)
	draw_set_transform(Vector2.ZERO)
	if _drag=="position":return
	var tip:="拖动按键调整位置，点键名切换"
	var warning:=_collision()
	if not warning.is_empty():tip=warning
	if swapping:tip="请选择另一枚按键互换功能"
	if not _notice.is_empty():tip=_notice
	var width:=maxf(150.,Art.face().get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+24.)
	var y:=247. if _docked_low else 91.
	Art.skew(self,323.-width*.5,y,width,22.,Color("0c192bce"))
	Art.text(self,tip,320.-width*.5,y+15.,11,Art.GOLD if swapping or not warning.is_empty() else Art.PAPER,width,1,700)

func _collision() -> String:
	if layout.hidden(selected):return ""
	var pos:=layout.center(selected)
	var radius:=float(Layout.RADII[selected])*layout.scale_for(selected)
	for key:String in KEYS:
		if key==selected or layout.hidden(key):continue
		var reach:=radius+float(Layout.RADII[key])*layout.scale_for(key)
		if pos.distance_to(layout.center(key))<reach-1.:
			return "%s与%s重叠，建议拉开距离"%[NAMES[KEYS.find(selected)],NAMES[KEYS.find(key)]]
	return ""
