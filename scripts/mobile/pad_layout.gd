extends RefCounted
## Positions are fractions of the game's safe logical viewport.
signal changed
const SIZE := Vector2(640,360)
const DEFAULTS := {
	"attack": Vector2(570,302), "guard": Vector2(505,314), "burst": Vector2(448,314),
	"skill": Vector2(538,242), "ranged": Vector2(483,259), "ultimate": Vector2(594,223),
	"stick": Vector2(84,285)
}
const RADII := {"attack":31., "guard":23., "burst":22., "skill":23., "ranged":22., "ultimate":24., "stick":55.}
const WIDE := {
	"attack": Vector2(564,297), "guard": Vector2(477,319), "burst": Vector2(407,316),
	"skill": Vector2(514,216), "ranged": Vector2(438,243), "ultimate": Vector2(600,189),
	"stick": Vector2(104,262)
}
var slot := 0:
	set(value):
		if value in range(3) and value!=slot:
			slot=value
			changed.emit()
var sensitivity := 1.0:
	set(value):
		sensitivity=_number(value,1.0,.5,2.)
var deadzone := 0.15:
	set(value):
		deadzone=_number(value,0.15,0.,.4)
var horizontal := 0.25:
	set(value):
		horizontal=_number(value,0.25,.1,.8)
var vertical := 0.65:
	set(value):
		vertical=_number(value,0.65,.3,.95)
var _slots := [{},{},{}]
var _path:String

func _init(path := "user://mobile_layout.cfg") -> void:
	_path = path
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:return
	sensitivity = _number(cfg.get_value("input","sensitivity",1.),1.,.5,2.)
	deadzone = _number(cfg.get_value("input","deadzone",.15),.15,0.,.4)
	horizontal = _number(cfg.get_value("input","horizontal",.25),.25,.1,.8)
	vertical = _number(cfg.get_value("input","vertical",.65),.65,.3,.95)
	for i in 3:
		slot = i
		for key:String in DEFAULTS:
			var data = cfg.get_value(str(i),key,{})
			if not data is Dictionary or data.is_empty():continue
			var pos = data.get("pos")
			set_scale_for(key,_number(data.get("size"),1.,.75,1.4))
			set_opacity(key,_number(data.get("alpha"),1.,.2,1.))
			set_hidden(key,data.get("hidden") is bool and data.hidden)
			if pos is Vector2 and pos.is_finite():move(key,pos*SIZE)
	var index = cfg.get_value("input","slot",0)
	slot = index if index is int and index>=0 and index<3 else 0

func _number(value:Variant,fallback:float,low:float,high:float) -> float:
	return clampf(value,low,high) if (value is float or value is int) and is_finite(value) else fallback

func save() -> Error:
	var cfg := ConfigFile.new()
	for name in ["slot","sensitivity","deadzone","horizontal","vertical"]:
		cfg.set_value("input",name,get(name))
	for i in 3:
		for key in _slots[i]:
			cfg.set_value(str(i),key,_slots[i][key])
	return cfg.save(_path)

func select_slot(i:int) -> void:
	slot=i

func reset_slot() -> void:
	_slots[slot]={}
	changed.emit()

func _entry(key:String) -> Dictionary:
	if not DEFAULTS.has(key):return {}
	return _slots[slot].get_or_add(key,{})

func center(key:String) -> Vector2:
	if not DEFAULTS.has(key):return Vector2(-1,-1)
	var row:Dictionary = _slots[slot].get(key,{})
	if row.has("pos"):return (row.pos*SIZE*1000.).round()/1000.
	if slot==2:return WIDE[key]
	var base:Vector2=DEFAULTS[key]
	return Vector2(SIZE.x-base.x,base.y) if slot==1 else base

func _place(key:String,pos:Vector2) -> void:
	if not DEFAULTS.has(key) or not pos.is_finite():return
	var edge:=Vector2.ONE*(float(RADII[key])*scale_for(key)+3.)
	_entry(key).pos = pos.clamp(edge,SIZE-edge)/SIZE

func move(key:String,pos:Vector2) -> void:
	_place(key,pos)
	changed.emit()

func mirror() -> void:
	for key:String in DEFAULTS:
		var p:=center(key)
		_place(key,Vector2(SIZE.x-p.x,p.y))
	changed.emit()

func swap(a:String,b:String) -> void:
	if not DEFAULTS.has(a) or not DEFAULTS.has(b):return
	var pos:=center(a)
	_place(a,center(b))
	_place(b,pos)
	changed.emit()

func scale_for(key:String) -> float:
	return _slots[slot].get(key,{}).get("size",1.)

func opacity(key:String) -> float:
	return _slots[slot].get(key,{}).get("alpha",1.)

func hidden(key:String) -> bool:
	return _slots[slot].get(key,{}).get("hidden",false)

func set_scale_for(key:String,v:float) -> void:
	_entry(key).size = _number(v,1.,.75,1.4)
	move(key,center(key))

func set_opacity(key:String,v:float) -> void:
	_entry(key).alpha = _number(v,1.,.2,1.)
	changed.emit()

func set_hidden(key:String,v:bool) -> void:
	_entry(key).hidden = v
	changed.emit()
