extends Control
const ComicPalette = preload("res://scripts/presentation/manga.gd")
signal selection_changed(index: int)
signal mode_activated(index: int)

const INK := ComicPalette.INK
const PAPER := ComicPalette.PAPER
var modes: Array[Dictionary] = []
var selected_index := 0
var font: Font
var accent := ComicPalette.CYAN
var elapsed := 0.0
var hover := 0.0
var shift := Vector2.ZERO
var previous := 0
var travel := 1.0
var confirming := false
var press := 0.0
var stick_ready := true
var down_zone := -2
var _press_at:=Vector2.ZERO

func _ready() -> void:
	focus_mode=FOCUS_ALL
	mouse_default_cursor_shape=CURSOR_POINTING_HAND

func set_modes(value:Array) -> void:
	modes.assign(value)
	accent=modes[selected_index].color

func select_index(index:int, notify:=true) -> void:
	var target := posmod(index,modes.size())
	if target==selected_index or confirming: return
	previous=selected_index
	shift=Vector2(signi(index-selected_index),0)
	selected_index=target
	travel=0 if notify else 1
	if not notify: accent=modes[target].color
	else: selection_changed.emit(target)
	queue_redraw()

func select_relative(direction:int, vertical:=false) -> void:
	select_index(selected_index+direction)
	if vertical: shift=Vector2(0,direction)

func activate_selected() -> void:
	if confirming: return
	confirming=true
	press=1
	await get_tree().create_timer(0.14).timeout
	if not is_inside_tree(): return
	confirming=false
	mode_activated.emit(selected_index)

func navigate(event:InputEvent) -> bool:
	var v := Vector2.ZERO
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return false
		var stick := Vector2(Input.get_joy_axis(event.device,JOY_AXIS_LEFT_X),Input.get_joy_axis(event.device,JOY_AXIS_LEFT_Y))
		if stick.length()<0.34: stick_ready=true
		if not stick_ready or absf(event.axis_value)<0.65: return true
		stick_ready=false
		v[event.axis]=signf(event.axis_value)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: v.y=-1
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: v.y=1
	elif event is InputEventKey or event is InputEventJoypadButton:
		if not event.is_pressed() or event.is_echo(): return false
		var key:int=event.keycode if event is InputEventKey else 0
		if event.is_action_pressed("ui_left") or key==KEY_A: v.x=-1
		elif event.is_action_pressed("ui_right") or key==KEY_D: v.x=1
		elif event.is_action_pressed("ui_up") or key==KEY_W: v.y=-1
		elif event.is_action_pressed("ui_down") or key==KEY_S: v.y=1
		elif event.is_action_pressed("ui_accept"):
			activate_selected()
			return true
	if v==Vector2.ZERO: return false
	select_relative(int(v.x+v.y),v.y!=0)
	return true

func _zone(pos:Vector2=get_local_mouse_position()) -> int:
	if not Rect2(Vector2.ZERO,size).has_point(pos): return -2
	var x:=pos.x-size.x/2
	return 0 if absf(x)<111 else signi(int(x))

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		grab_focus()
		var z:=_zone(event.position)
		if event.pressed:
			down_zone=z
			_press_at=event.position
		else:
			var drag:Vector2=event.position-_press_at
			if MobileDisplay.uses_touch() and down_zone!=-2 and absf(drag.x)>=32 and absf(drag.x)>absf(drag.y):
				select_relative(-signi(int(drag.x)))
			elif z==down_zone and z!=-2 and (not MobileDisplay.uses_touch() or drag.length()<22):
				if z==0: activate_selected()
				else: select_relative(z)
			down_zone=-2
		accept_event()

func _process(delta:float) -> void:
	elapsed+=delta
	travel=minf(1,travel+delta*5.5)
	hover=move_toward(hover,1 if _zone()==0 and mouse_filter!=MOUSE_FILTER_IGNORE else 0,delta*8)
	press=move_toward(press,1 if down_zone==0 else 0,delta*6)
	accent=accent.lerp(modes[selected_index].color,1-exp(-delta*14))
	queue_redraw()

func _plate(w:float,h:float,offset:Vector2,color:Color) -> void:
	var pts:=PackedVector2Array([Vector2(-w+9,-h),Vector2(w,-h),Vector2(w-9,h),Vector2(-w,h)])
	for i in 4: pts[i]+=offset
	draw_colored_polygon(pts,color)

func _title(index:int,at:Vector2,a:float) -> void:
	var label:String=modes[index].title
	draw_string(font,at+Vector2(-75,7),label,HORIZONTAL_ALIGNMENT_CENTER,150,20,Color(INK,a))

func _draw() -> void:
	var mid:=size*0.5
	if confirming:
		var expansion:=1.0-press
		draw_set_transform(mid)
		_plate(108+expansion*30,20+expansion*11,Vector2.ZERO,Color(accent,press*0.68))
		for s in [-1,1]:
			for j in 4:
				var pos:=Vector2(s*(80+j*8+expansion*68),j*7-12)
				draw_line(pos,pos+Vector2(s*30,-2),Color(PAPER,press),1.3,true)
	var pulse:=0.5+0.5*sin(elapsed*3.1)
	var k:=1.0+hover*0.041-press*0.065+(0.067*sin(PI*press) if confirming else 0.0)
	draw_set_transform(mid+Vector2(0,press*2),0,Vector2.ONE*k)
	_plate(111,22,Vector2(0,1),Color(accent,0.12+0.12*pulse))
	_plate(107,20,Vector2(2,3),Color("ff6557"))
	_plate(108,20,Vector2.ZERO,INK)
	_plate(105,18,Vector2.ZERO,PAPER)
	_plate(104,17,Vector2.ZERO,INK)
	_plate(101,15.5,Vector2.ZERO,accent.lightened(hover*0.22))
	for s in [-1,1]:
		for i in 3:
			var x:float=s*(76+i*6)
			draw_line(Vector2(x+3,-11),Vector2(x-3,11),Color(INK,0.16+i*0.21),2.5,true)
		for i in 6:
			for j in 5-i/2:
				draw_circle(Vector2(s*(68-i*3),s*(12-j*3)),0.62,Color(INK,0.18))
	var x:=fmod(elapsed*94,338)-169
	if absf(x)<86: _plate(14,15,Vector2(x,0),Color(1,1,1,0.16*(1-absf(x)/86)))
	var delta:=shift*Vector2(34,12)
	if travel<1: _title(previous,-delta*travel,1-travel)
	_title(selected_index,delta*pow(1-travel,2),travel)
	draw_set_transform(mid)
	for s in [-1,1]:
		var on:bool=_zone()==s
		var q:=Vector2(s*(129+2*pulse),0)
		for i in 2:
			var v:=q-Vector2(s*i*6,0)
			var line:=PackedVector2Array([v+Vector2(-s*6,-8),v+Vector2(s*1,0),v+Vector2(-s*6,8)])
			draw_polyline(line,INK,5,true)
			draw_polyline(line,accent if on or i==1 else PAPER,2.4,true)
	for i in modes.size():
		var q:=Vector2((i-(modes.size()-1)*0.5)*16,32)
		var r:=4.0 if i==selected_index else 2.5
		if i<modes.size()-1: draw_line(q,q+Vector2(16,0),Color(PAPER,0.4),0.7)
		var d:=PackedVector2Array([q+Vector2.UP*r,q+Vector2.RIGHT*r,q+Vector2.DOWN*r,q+Vector2.LEFT*r])
		draw_colored_polygon(d,accent if i==selected_index else Color("8ba3b0"))
		if i==selected_index: draw_circle(q,1.3,INK)
	draw_set_transform(Vector2.ZERO)
