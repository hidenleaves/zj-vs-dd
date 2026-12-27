extends Control
## Event positions are logical viewport coordinates. Each contact keeps its
## owner until release or cancellation, even when another finger crosses it.
signal pause_requested
enum Mode { FLOATING, FIXED, CROSS }
const Art = preload("res://scripts/presentation/manga.gd")
const STICK_CENTER := Vector2(84,285)
const STICK_RADIUS := 46.0
const MOUSE_ID := -2
const BUTTONS := {
	"attack": Vector2(570,302), "guard": Vector2(505,314), "burst": Vector2(448,314),
	"skill": Vector2(538,242), "ranged": Vector2(483,259), "ultimate": Vector2(594,223),
	"dash_toggle": Vector2(216,290), "mode": Vector2(168,331), "vibration": Vector2(216,331), "pause": Vector2(42,101)
}
const RADII := {"attack":31., "guard":23., "burst":22., "skill":23., "ranged":22.,
	"ultimate":24., "dash_toggle":15., "mode":21., "vibration":15., "pause":16.}
const LABELS := {"attack":"攻","guard":"守","burst":"闪","skill":"技","ranged":"远","ultimate":"奥义"}
const MODE_LABELS := ["浮动","固定","十字"]
var settings_path := "user://mobile_pad.cfg"
const PadLayout = preload("res://scripts/mobile/pad_layout.gd")
var _layout:PadLayout
var layout:PadLayout:
	get:
		if _layout==null:
			_layout=PadLayout.new() if settings_path=="user://mobile_pad.cfg" else PadLayout.new(settings_path+".layout")
			_layout.changed.connect(_apply_layout)
		return _layout
	set(value):
		if _layout!=null and _layout.changed.is_connected(_apply_layout):
			_layout.changed.disconnect(_apply_layout)
		_layout=value
		if _layout!=null and not _layout.changed.is_connected(_apply_layout):
			_layout.changed.connect(_apply_layout)
		if is_node_ready():_apply_layout()
var _switches:Dictionary={}
var _art:Dictionary={}
var mode := Mode.FLOATING
var skin:int=0
const SKIN_NAMES:=["青金锋线","墨玉朱印","琉璃光环","星轨机枢"]
const SKINS:=SKIN_NAMES
var vibration := false
var double_tap_dash := false
var _contacts := {}
var _edges := {}
var _flash := {}
var _anchor := STICK_CENTER
var _vector := Vector2.ZERO
var _axis := 0
var _vertical := 0
var _last_down := -1000
var _last_side := 0
var _last_horizontal := -1000
var _preview_mouse := false
var _stick_art:Control

func _stick_display_center() -> Vector2:
	var edge:=Vector2.ONE*48.*layout.scale_for("stick")
	return _anchor.clamp(edge,PadLayout.SIZE-edge)

func _stick_redraw() -> void:
	if _stick_art:
		_stick_art.position=_stick_display_center()
		_stick_art.queue_redraw()

func _draw_stick() -> void:
	if mode==Mode.CROSS:
		_draw_cross()
	else:
		SkinArt.stick(_stick_art,skin,Vector2.ZERO,_vector,_pressed("stick"))

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stick_art = Control.new()
	_stick_art.mouse_filter = MOUSE_FILTER_IGNORE
	_stick_art.show_behind_parent = true
	_stick_art.draw.connect(_draw_stick)
	add_child(_stick_art)
	for key:String in LABELS:
		var art:=Control.new()
		art.mouse_filter=MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_action.bind(key))
		add_child(art)
		_art[key]=art
	_apply_layout()
	_preview_mouse = OS.has_feature("editor") and "--mobile-preview" in OS.get_cmdline_user_args()
	visibility_changed.connect(_visibility_changed)
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		var saved = config.get_value("pad","mode",0)
		if saved is int and saved >= 0 and saved < Mode.size():
			mode = saved
		var style = config.get_value("pad","skin",0)
		if style is int:set_skin(style,false)
		vibration = config.get_value("pad","vibration",false) == true
		double_tap_dash = config.get_value("pad","double_tap_dash",false) == true
	set_process(false)

func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("pad","skin",skin)
	config.set_value("pad","mode",int(mode))
	config.set_value("pad","vibration",vibration)
	config.set_value("pad","double_tap_dash",double_tap_dash)
	if config.save(settings_path) != OK:
		push_warning("无法保存触屏偏好")

func set_mode(value:int, persist:=true) -> void:
	if value<0 or value>=Mode.size():return
	clear_input()
	mode = value as Mode
	_stick_redraw()
	if persist:_save()

func set_skin(value:int,persist:=true) -> void:
	if value<0 or value>=SKIN_NAMES.size():return
	if skin!=value:
		skin=value
		_stick_redraw()
		queue_redraw()
	if persist:_save()

func button_center(action:String) -> Vector2:
	if PadLayout.DEFAULTS.has(action):return layout.center(action)
	return _switches.get(action,BUTTONS.get(action,Vector2(-1,-1)))

func _radius(key:String) -> float:
	return float(PadLayout.RADII.get(key,RADII.get(key,0.)))*layout.scale_for(key)

func _apply_layout() -> void:
	_coverage.clear()
	_last_mode=-1
	_switches.clear()
	clear_input()
	if not _stick_art:return
	_stick_art.scale=Vector2.ONE*layout.scale_for("stick")
	_stick_art.visible=not layout.hidden("stick")
	_stick_art.self_modulate.a=layout.opacity("stick")
	for key:String in _art:
		var art:Control=_art[key]
		art.position=layout.center(key)
		art.scale=Vector2.ONE*layout.scale_for(key)
		art.self_modulate.a=layout.opacity(key)
		art.visible=not layout.hidden(key)
	# Place the utility buttons once per edit, never during a gesture.
	for key in ["pause","mode","vibration","dash_toggle"]:
		var home:Vector2=BUTTONS[key]
		if _right_stick():home.x=640.-home.x
		_switches[key]=_free_switch(key,home)

func _free_switch(key:String,home:Vector2) -> Vector2:
	var nearest:=INF
	var best:=home
	for y in range(0,260,20):
		for x in range(0,640,20):
			if x*x+y*y>=nearest:break
			for sx in [-1,1]:
				for sy in [-1,1]:
					var at:=home+Vector2(x*sx,y*sy)
					if at.x<26 or at.x>614 or at.y<96 or at.y>337:continue
					if not _fits_switch(key,at):continue
					if x==0 and y==0:return home
					nearest=x*x+y*y
					best=at
	return best

func _fits_switch(key:String,at:Vector2) -> bool:
	for action:String in PadLayout.DEFAULTS:
		if layout.hidden(action):continue
		if at.distance_to(layout.center(action))<_radius(action)+RADII[key]+6.:return false
	for action:String in _switches:
		if at.distance_to(_switches[action])<RADII[action]+RADII[key]+6.:return false
	return true

func _right_stick() -> bool:
	return layout.center("stick").x>320.

func _stick_zone(pos:Vector2,dragging:bool) -> bool:
	var center:=layout.center("stick")
	var inward:=center.x-pos.x if _right_stick() else pos.x-center.x
	var edge:=absf(center.x-320.)
	if dragging:
		return inward<=maxf(edge,108.*layout.scale_for("stick"))
	return inward<=maxf(edge-64.,80.*layout.scale_for("stick")) and pos.y>=minf(150.,center.y-_radius("stick"))

func _visibility_changed() -> void:
	if not is_visible_in_tree():clear_input()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		clear_input()

func clear_input() -> void:
	_contacts.clear()
	_edges.clear()
	_flash.clear()
	_anchor = layout.center("stick")
	_vector = Vector2.ZERO
	_axis = 0
	_vertical = 0
	_reset_taps()
	set_process(false)
	_stick_redraw()
	queue_redraw()

func _reset_taps() -> void:
	_last_down = -1000
	_last_side = 0
	_last_horizontal = -1000

func _pressed(action:String) -> bool:
	return _contacts.values().has(action)

func _pulse(action:String) -> void:
	_flash[action] = .105
	set_process(true)
	if vibration and OS.has_feature("android"):Input.vibrate_handheld(16,.35)
	queue_redraw()

func _process(delta:float) -> void:
	for action in _flash.keys():
		_flash[action] -= delta
		if _flash[action]<=0.:_flash.erase(action)
	if _flash.is_empty():set_process(false)
	queue_redraw()

func _edge(action:String,index:int) -> void:
	_edges[action] = index

func read_intent(opening:=false) -> Dictionary:
	if opening:
		# A finger held across the cut counts once. An old down/up pair,
		# double-tap gesture or buffered edge cannot leak into play.
		_edges.clear()
		_reset_taps()
		var fire:=_pressed("skill") or _pressed("ultimate")
		var brace:=_pressed("guard")
		return {axis=_axis,jump=_vertical<0,burst=_pressed("burst"),
			attack=_pressed("attack"),guard=brace and not fire,skill=fire,
			ranged=_pressed("ranged"),ultimate=_pressed("ultimate") or (fire and brace),drop=false}
	var skill := _edges.has("skill") or _edges.has("ultimate")
	var guard := _pressed("guard") or _edges.has("guard")
	var intent := {
		axis=_axis, jump=_edges.has("jump"), burst=_edges.has("burst"),
		attack=_edges.has("attack"), guard=guard and not skill, skill=skill,
		ranged=_edges.has("ranged"), ultimate=_edges.has("ultimate") or (skill and guard),
		drop=_edges.has("drop")
	}
	_edges.clear()
	return intent

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree():return
	var used := false
	var now := Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			used = _release(event.index,event.canceled)
		else:
			used = _press(event.index,event.position,now)
	elif event is InputEventScreenDrag:
		used = _drag(event.index,event.position,now)
	elif _preview_mouse and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		used = _press(MOUSE_ID,event.position,now) if event.pressed else _release(MOUSE_ID,event.canceled)
	elif _preview_mouse and event is InputEventMouseMotion and _contacts.has(MOUSE_ID):
		used = _drag(MOUSE_ID,event.position,now) if event.button_mask & MOUSE_BUTTON_MASK_LEFT else _release(MOUSE_ID,true)
	if used:get_viewport().set_input_as_handled()

func _press(index:int, pos:Vector2, now:int) -> bool:
	if _contacts.has(index):return true
	var nearest:=""
	var distance:=INF
	for key:String in BUTTONS:
		if layout.hidden(key):continue
		var d:=pos.distance_to(button_center(key))
		if d<=_radius(key)+3. and d<distance:
			nearest=key
			distance=d
	if nearest!="":
		var action:=nearest
		match action:
			"pause":
				clear_input()
				pause_requested.emit()
				return true
			"mode":
				set_mode((mode+1)%Mode.size())
			"dash_toggle":
				double_tap_dash = not double_tap_dash
				_last_side = 0
				_save()
			"vibration":
				vibration = not vibration
				_save()
			_:
				if not _pressed(action):_edge(action,index)
		_contacts[index] = action
		_pulse(action)
		return true
	if layout.hidden("stick"):return false
	if mode==Mode.CROSS:
		if pos.distance_to(layout.center("stick"))>100.*layout.scale_for("stick"):return false
		_contacts[index] = _cross_action(pos)
		_update_cross(index,now)
		return true
	if _pressed("stick"):return false
	if mode==Mode.FLOATING:
		if not _stick_zone(pos,false):return false
		_anchor = pos
	elif pos.distance_to(layout.center("stick"))>108.*layout.scale_for("stick"):
		return false
	_contacts[index] = "stick"
	_set_vector((pos-_anchor)/(STICK_RADIUS*layout.scale_for("stick")),index,now)
	return true

func _drag(index:int,pos:Vector2,now:int) -> bool:
	if not _contacts.has(index):return false
	var action:String = _contacts[index]
	if action=="stick":
		# Letterbox touches have negative logical X. Keep the original finger until
		# release/cancel or an intentional slide into the opposite control zone.
		if not _stick_zone(pos,true):
			return _release(index,true)
		_set_vector((pos-_anchor)/(STICK_RADIUS*layout.scale_for("stick")),index,now)
	elif action.begins_with("dir_"):
		if not _stick_zone(pos,true):return _release(index,true)
		_contacts[index] = _cross_action(pos)
		_update_cross(index,now)
	elif pos.distance_to(button_center(action))>_radius(action)+7.:
		return _release(index,true)
	return true

func _release(index:int,canceled:bool) -> bool:
	if not _contacts.has(index):return false
	var action:String = _contacts[index]
	_contacts.erase(index)
	if canceled:
		for key in _edges.keys():
			if _edges[key]==index:_edges.erase(key)
	if action=="stick" or action.begins_with("dir_"):
		if canceled:
			_last_down=-1000
			_last_side=0
		if action=="stick":
			_anchor = layout.center("stick")
			_set_vector(Vector2.ZERO,index,0)
		else:
			_update_cross(index,Time.get_ticks_msec())
	queue_redraw()
	return true

func _cross_action(pos:Vector2) -> String:
	var v:=(pos-layout.center("stick"))/layout.scale_for("stick")
	if v.length()<10.:return "dir_center"
	if absf(v.x)>absf(v.y):return "dir_left" if v.x<0 else "dir_right"
	return "dir_up" if v.y<0 else "dir_down"

func _update_cross(index:int,now:int) -> void:
	var x:=int(_pressed("dir_right"))-int(_pressed("dir_left"))
	var y:=int(_pressed("dir_down"))-int(_pressed("dir_up"))
	_set_vector(Vector2(x,y),index,now)

func _set_vector(value:Vector2,index:int,now:int) -> void:
	# Deadzone is physical travel; gain applies only after clearing it.
	if mode==Mode.CROSS:
		_vector=value.limit_length(1.)
	else:
		_vector=Vector2.ZERO if value.length()<layout.deadzone else (value*layout.sensitivity).limit_length(1.)
	var direction:=value if mode==Mode.CROSS else _vector
	var next_axis:=int(signf(direction.x)) if absf(direction.x)>=layout.horizontal else 0
	if next_axis!=_axis and next_axis!=0:
		if double_tap_dash and _last_side==next_axis and now-_last_horizontal<=250:
			_edge("burst",index)
			_last_side=0
		else:
			_last_side=next_axis
			_last_horizontal=now
	_axis=next_axis
	if direction.y*_vertical<=minf(.35,layout.vertical*.65):_vertical=0
	if _vertical==0 and absf(direction.y)>=layout.vertical:
		_vertical=int(signf(_vector.y))
		if _vertical<0:
			_edge("jump",index)
			_last_down=-1000
		elif now-_last_down<=300:
			_edge("drop",index)
			_last_down=-1000
		else:
			_last_down=now
	_stick_redraw()

const SkinArt = preload("res://scripts/mobile/pad_skin.gd")
var _available := {"ranged":true,"skill":true,"ultimate":true,"attack":true,"guard":true,"burst":true}
var _break_ready:=false

func show_break(value:bool) -> void:
	if _break_ready==value:return
	_break_ready=value
	queue_redraw()

func set_availability(ranged:bool, skill:bool, ultimate:bool, repairing:=false) -> void:
	if ranged==_available.ranged and skill==_available.skill and ultimate==_available.ultimate and _available.attack==(not repairing):return
	_available = {"ranged":ranged,"skill":skill,"ultimate":ultimate,"attack":not repairing,"guard":not repairing,"burst":not repairing}
	queue_redraw()

var _coverage:Dictionary = {}
var _last_feet:Array=[]
var _last_height:=-1.
var _last_center:=Vector2.ZERO
var _last_mode:=-1

# The HUD already knows each foot's projection, including camera zoom.
# Only redraw on a meaningful opacity change. Interactive regions never move.
func set_fighters(feet:Array,height:float) -> void:
	var center:=_stick_display_center()
	if _last_mode==mode and height==_last_height and center==_last_center and feet==_last_feet:
		return
	# The HUD mutates its projections in place. Snapshot the values, not the array reference.
	_last_feet.assign(feet)
	_last_height=height
	_last_center=center
	_last_mode=mode
	for key:String in BUTTONS:
		if layout.hidden(key):continue
		var fade:=_clearance(button_center(key),_radius(key),feet,height)
		if not is_equal_approx(_coverage.get(key,1.),fade):
			_coverage[key]=fade
			queue_redraw()
	if _stick_art:
		var fade:=_clearance(center,(55. if mode==Mode.CROSS else 47.)*layout.scale_for("stick"),feet,height)
		_stick_art.self_modulate.a=layout.opacity("stick")*lerpf(.18,1.,fade)

func _clearance(center:Vector2,radius:float,feet:Array,height:float) -> float:
	var alpha:=1.
	for foot:Vector2 in feet:
		var offset:=center-foot
		var dx:=maxf(0.,absf(offset.x)-height*.32)
		var dy:=maxf(0.,maxf(offset.y,-offset.y-height))
		var margin:=Vector2(dx,dy).length()-radius
		alpha=minf(alpha,.20+.80*smoothstep(-4.,16.,margin))
	return roundf(alpha*20.)*.05

func _draw_action(action:String) -> void:
	var release:bool=action=="burst" and _break_ready
	SkinArt.button(_art[action],skin,action,"爆" if release else LABELS[action],Vector2.ZERO,RADII[action],
				release or _available.get(action,true),_pressed(action),float(_flash.get(action,0.))/.105,
				_coverage.get(action,1.))

func _draw() -> void:
	for art:Control in _art.values():art.queue_redraw()
	_draw_switches()

func _arrow(at:Vector2, angle:float, selected:bool) -> void:
	var a:=Vector2.from_angle(angle)
	var b:=a.orthogonal()
	_stick_art.draw_polyline(PackedVector2Array([at-a*2.5+b*5.,at+a*2.5,at-a*2.5-b*5.]), SkinArt.tone(skin,"guard") if selected else Color(Art.PAPER,.82),2.,true)

func _draw_cross() -> void:
	var accent:=SkinArt.tone(skin,"guard")
	for i in 4:
		var angle:=i*PI*.5
		var a:=Vector2.from_angle(angle)
		var b:=a.orthogonal()
		var c:=Vector2.ZERO
		var pressed:=_vector.dot(a)>.35
		var points:=PackedVector2Array([c+a*6.,c+a*18.-b*15.,c+a*49.-b*15.,c+a*55.,c+a*49.+b*15.,c+a*18.+b*15.])
		_stick_art.draw_colored_polygon(points,Color(accent,.55) if pressed else Color(Art.INK,.65))
		points.append(points[0])
		_stick_art.draw_polyline(points,Color(accent,.92 if pressed else .55),1.2,true)
		_arrow(c+a*36.,angle,pressed)

func _draw_switches() -> void:
	var pause:=button_center("pause")
	var alpha:=lerpf(.30,1.,_coverage.get("pause",1.))
	Art.skew(self,pause.x-12.,pause.y-12.,29.,24.,Color(Art.INK,.81*alpha),-5.,Color(Art.PAPER,.75*alpha))
	for dx in [-4.,4.]:
		draw_line(pause+Vector2(dx,-5),pause+Vector2(dx,5),Color(Art.PAPER,alpha),3.,true)
	for key in ["mode","vibration","dash_toggle"]:
		var c:=button_center(key)
		var enabled:bool=key=="mode" or (vibration if key=="vibration" else double_tap_dash)
		var tint:=SkinArt.tone(skin,"guard") if enabled else Art.DIM
		alpha=lerpf(.2,1.,_coverage.get(key,1.))
		tint.a*=alpha
		var width:=45. if key=="mode" else 35.
		Art.skew(self,c.x-width*.5+2.,c.y-11.,width,22.,Color(Art.INK,.83*alpha),-4.,Color(tint,.73*alpha))
		var label:String=MODE_LABELS[mode] if key=="mode" else ("振" if key=="vibration" else "双闪")
		Art.text(self,label,c.x-width*.5,c.y+4.,11,tint,width,HORIZONTAL_ALIGNMENT_CENTER,720)
		if key!="mode":
			draw_circle(c+Vector2(width*.5-2.,-10.),2.5,Color(Art.GOLD if enabled else Art.INK,alpha),true,-1,true)
		if _flash.has(key):draw_line(c+Vector2(-12.,11.),c+Vector2(12.,11.),Art.PAPER,2.)
