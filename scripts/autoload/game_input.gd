extends Node

signal bindings_changed
signal prompt_device_changed
# 0 = keys, 1 = pad, 2 = mouse. Each local seat can use a different device.
var prompt_devices := [0,0]

const CONFIG_PATH := "user://input_bindings.cfg"
var bindings_path:=CONFIG_PATH
var window_initialized:=false
const RESERVED_KEYS:=[KEY_R,KEY_TAB,KEY_ESCAPE,KEY_F1,KEY_F2]
const REBINDABLE_ACTIONS: Array[StringName] = [
	&"p1_left",
	&"p1_right",
	&"p1_jump",
	&"p1_attack",
	&"p1_guard",
	&"p1_dash",
	&"p1_skill",
	&"p1_ranged",
	&"p2_left",
	&"p2_right",
	&"p2_jump",
	&"p2_attack",
	&"p2_guard",
	&"p2_dash",
	&"p2_skill",
	&"p2_ranged",
]

const ACTION_LABELS := {
	&"p1_left": "P1 左移",
	&"p1_right": "P1 右移",
	&"p1_jump": "P1 跳跃",
	&"p1_attack": "P1 攻击",
	&"p1_guard": "P1 防御",
	&"p1_dash": "P1 冲刺",
	&"p1_skill": "P1 技能",
	&"p1_ranged": "P1 远攻",
	&"p2_left": "P2 左移",
	&"p2_right": "P2 右移",
	&"p2_jump": "P2 跳跃",
	&"p2_attack": "P2 攻击",
	&"p2_guard": "P2 防御",
	&"p2_dash": "P2 冲刺",
	&"p2_skill": "P2 技能",
	&"p2_ranged": "P2 远攻",
}


func _ready() -> void:
	_install_defaults()
	_load_bindings()
	Input.joy_connection_changed.connect(_pad_changed)


func action_label(action: StringName) -> String:
	return String(ACTION_LABELS.get(action, String(action)))


func _pad_changed(device:int,connected:bool):
	if connected or device not in [0,1] or prompt_devices[device]!=1:return
	prompt_devices[device]=0
	prompt_device_changed.emit()

func _input(event:InputEvent) -> void:
	if not _is_bindable(event): return
	var device := 0 if event is InputEventKey else 2 if event is InputEventMouseButton else 1
	if prompt_devices[0] == device and prompt_devices[1] == device: return
	for action in REBINDABLE_ACTIONS:
		var seat := _target_device(action)
		if prompt_devices[seat] == device or (device==1 and event.device != seat): continue
		if InputMap.event_is_action(event,action,true) or (event is InputEventKey and not event.physical_keycode and _has_key(action,event.keycode)):
			prompt_devices[seat]=device
			prompt_device_changed.emit()
			return


func device_text(action:StringName, device:int) -> String:
	var bindings := InputMap.action_get_events(action)
	for i in range(bindings.size()-1,-1,-1):
		var e:InputEvent = bindings[i]
		if device==1 and (e is InputEventJoypadButton or e is InputEventJoypadMotion):
			return _event_text(e).trim_prefix("手柄 ").trim_prefix("左摇杆")
		if device==2 and e is InputEventMouseButton:
			return _event_text(e)
		if device==0 and e is InputEventKey:
			return _key_label(e.physical_keycode if e.physical_keycode else e.keycode)
	return ""


func prompt_text(action: StringName) -> String:
	var label := device_text(action,prompt_devices[_target_device(action)])
	if label.is_empty(): label=binding_text(action)
	var short := {"BACKSPACE":"BS","DELETE":"DEL","CAPSLOCK":"CAP","PAGEUP":"Pg↑","PAGEDOWN":"Pg↓","SHIFT":"⇧","RIGHT SHIFT":"⇧","RIGHT CTRL":"CT"}
	return short.get(label,label)


func binding_summary(action:StringName) -> String:
	var labels := PackedStringArray()
	for family in [0,2,1]:
		var name_text:=device_text(action,family)
		if name_text!="": labels.append(("手柄 " if family==1 else "")+name_text)
	return "    ·    ".join(labels) if not labels.is_empty() else "未绑定"


func binding_text(action: StringName) -> String:
	# A rebound keyboard event can follow the gamepad event in InputMap.
	var bindings := InputMap.action_get_events(action)
	for event in bindings:
		if event is InputEventKey:
			return _key_label(event.physical_keycode if event.physical_keycode else event.keycode)
	for event in bindings:
		if event is InputEventMouseButton:return _event_text(event)
	for event in bindings:
		if event is InputEventJoypadButton:
			return _joy_button_label((event as InputEventJoypadButton).button_index)
		if event is InputEventJoypadMotion:
			return _joy_axis_label(event as InputEventJoypadMotion)
	return "未绑定"


func _has_key(action:StringName,code:Key)->bool:
	for current in InputMap.action_get_events(action):
		if current is InputEventKey and _code(current)==code:return true
	return false

func _code(key:InputEventKey)->Key:
	return key.physical_keycode if key.physical_keycode!=KEY_NONE else key.keycode

func _pad(event:InputEvent)->bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion

func _same_input(a:InputEvent,b:InputEvent)->bool:
	if a.get_class()!=b.get_class():return false
	if _pad(a) and a.device!=b.device:return false
	if a is InputEventKey:return _code(a)==_code(b)
	if a is InputEventJoypadMotion:return a.axis==b.axis and signf(a.axis_value)==signf(b.axis_value)
	return a.is_match(b,true)

func rebind(action: StringName, captured: InputEvent) -> Dictionary:
	if captured is InputEventJoypadButton and captured.button_index in [JOY_BUTTON_START,JOY_BUTTON_BACK]:
		return {"ok":false,"message":"Start 和 Back 用于菜单与联机操作"}
	if captured is InputEventKey and (captured.physical_keycode in RESERVED_KEYS or captured.keycode in RESERVED_KEYS):
		return {"ok":false,"message":"该键已用于对局菜单或调试"}
	if action not in REBINDABLE_ACTIONS:
		return {"ok": false, "message": "该动作不可重绑定"}
	if not _is_bindable(captured):
		return {"ok": false, "message": "请按下键盘、鼠标或手柄按钮"}

	var event := _to_binding(captured, _target_device(action))
	for other: StringName in REBINDABLE_ACTIONS:
		if other == action:
			continue
		for current: InputEvent in InputMap.action_get_events(other):
			if _same_input(current,event):
				return {
					"ok": false,
					"message": "%s 已占用该输入" % action_label(other),
					"conflict": other,
				}

	_remove_same_device_family(action, event)
	InputMap.action_add_event(action, event)
	var saved:=_save_bindings()
	bindings_changed.emit()
	if saved!=OK:return {"ok":true,"message":"本次已生效，键位文件未能保存。"}
	return {"ok": true, "message": "已绑定为 %s" % _event_text(event)}


func reset_defaults() -> void:
	for action in REBINDABLE_ACTIONS:
		InputMap.action_erase_events(action)
	_install_default_bindings()
	if FileAccess.file_exists(bindings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bindings_path))
	bindings_changed.emit()


func _install_defaults() -> void:
	for action in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
	_install_default_bindings()


func _install_default_bindings() -> void:
	for action: StringName in REBINDABLE_ACTIONS:
		if not InputMap.action_get_events(action).is_empty():
			continue
		var keycode: Key = _default_key(action)
		if keycode != KEY_NONE:
			var key := InputEventKey.new()
			key.physical_keycode = keycode
			InputMap.action_add_event(action, key)
		var gamepad := _default_gamepad_event(action)
		if gamepad != null:
			InputMap.action_add_event(action, gamepad)


func _default_key(action: StringName) -> Key:
	match action:
		&"p1_left":
			return KEY_A
		&"p1_right":
			return KEY_D
		&"p1_jump":
			return KEY_W
		&"p1_attack":
			return KEY_J
		&"p1_guard":
			return KEY_K
		&"p1_dash":
			return KEY_F
		&"p1_ranged":
			return KEY_U
		&"p1_skill":
			return KEY_L
		&"p2_left":
			return KEY_LEFT
		&"p2_right":
			return KEY_RIGHT
		&"p2_jump":
			return KEY_UP
		&"p2_attack":
			return KEY_COMMA
		&"p2_guard":
			return KEY_PERIOD
		&"p2_dash":
			return KEY_SLASH
		&"p2_ranged":
			return KEY_APOSTROPHE
		&"p2_skill":
			return KEY_SEMICOLON
		_:
			return KEY_NONE


func _default_gamepad_event(action: StringName) -> InputEvent:
	var player := 1 if String(action).begins_with("p1_") else 2
	var device := 0 if player == 1 else 1
	var action_text := String(action)
	if action_text.ends_with("_left") or action_text.ends_with("_right"):
		var axis := InputEventJoypadMotion.new()
		axis.device = device
		axis.axis = JOY_AXIS_LEFT_X
		axis.axis_value = -1.0 if action_text.ends_with("_left") else 1.0
		return axis

	var button_index := JOY_BUTTON_A
	match action:
		&"p1_attack", &"p2_attack":
			button_index = JOY_BUTTON_X
		&"p1_guard", &"p2_guard":
			button_index = JOY_BUTTON_LEFT_SHOULDER
		&"p1_dash", &"p2_dash":
			button_index = JOY_BUTTON_B
		&"p1_skill", &"p2_skill":
			button_index = JOY_BUTTON_RIGHT_SHOULDER
		&"p1_ranged", &"p2_ranged":
			button_index = JOY_BUTTON_Y
	if button_index < 0:
		return null
	var button := InputEventJoypadButton.new()
	button.device = device
	button.button_index = button_index
	return button


func _is_bindable(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and _code(event) not in [KEY_ESCAPE,KEY_NONE]
	if event is InputEventJoypadButton:
		return event.pressed and event.button_index>=0
	if event is InputEventMouseButton:
		return event.pressed and event.button_index!=MOUSE_BUTTON_NONE
	if event is InputEventJoypadMotion:
		return event.axis>=0 and absf(event.axis_value) > 0.65
	return false


func _to_binding(event: InputEvent, device: int) -> InputEvent:
	if event is InputEventKey:
		var key := InputEventKey.new()
		key.physical_keycode = _code(event)
		return key
	if event is InputEventJoypadButton:
		var button := InputEventJoypadButton.new()
		button.button_index = (event as InputEventJoypadButton).button_index
		button.device = device
		return button
	if event is InputEventJoypadMotion:
		var axis := InputEventJoypadMotion.new()
		axis.axis = (event as InputEventJoypadMotion).axis
		axis.axis_value = signf((event as InputEventJoypadMotion).axis_value)
		axis.device = device
		return axis
	var mouse := InputEventMouseButton.new()
	mouse.button_index = (event as InputEventMouseButton).button_index
	return mouse


func _remove_same_device_family(action: StringName, replacement: InputEvent) -> void:
	for current: InputEvent in InputMap.action_get_events(action):
		if _pad(replacement):
			if not _pad(current) or current.device!=replacement.device:continue
		elif current.get_class()!=replacement.get_class():continue
		InputMap.action_erase_event(action, current)


func _target_device(action: StringName) -> int:
	return 0 if String(action).begins_with("p1_") else 1


func _save_bindings() -> Error:
	var config := ConfigFile.new()
	for action in REBINDABLE_ACTIONS:
		var serialized: Array[Dictionary] = []
		for event in InputMap.action_get_events(action):
			serialized.append(_serialize_event(event))
		config.set_value("bindings", String(action), serialized)
	return config.save(bindings_path)


func _load_bindings() -> void:
	var config := ConfigFile.new()
	if config.load(bindings_path) != OK:
		return
	for action in REBINDABLE_ACTIONS:
		var values: Variant = config.get_value("bindings", String(action), [])
		if not values is Array:
			continue
		var restored: Array[InputEvent] = []
		for item: Variant in values:
			if not item is Dictionary:
				continue
			var event := _deserialize_event(item)
			if event==null:continue
			if event is InputEventKey and (_code(event)==KEY_NONE or _code(event) in RESERVED_KEYS):continue
			if event is InputEventJoypadButton and (event.button_index<0 or event.button_index in [JOY_BUTTON_START,JOY_BUTTON_BACK]):continue
			if event is InputEventJoypadMotion and (event.axis<0 or is_zero_approx(event.axis_value)):continue
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_NONE:continue
			if _pad(event):event.device=_target_device(action)
			restored.append(event)
		if restored.is_empty():
			continue
		# Retain the default if an older or damaged save lacks a whole family.
		for event in restored:
			_remove_same_device_family(action,event)
			InputMap.action_add_event(action, event)
	bindings_changed.emit()


func _serialize_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {
			"type": "key",
			"code": int(_code(event)),
		}
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		return {
			"type": "joy_button",
			"button": int(button.button_index),
			"device": button.device,
		}
	if event is InputEventJoypadMotion:
		var axis := event as InputEventJoypadMotion
		return {
			"type": "joy_axis",
			"axis": int(axis.axis),
			"axis_value": signf(axis.axis_value),
			"device": axis.device,
		}
	if event is InputEventMouseButton:
		return {
			"type": "mouse",
			"button": int((event as InputEventMouseButton).button_index),
		}
	return {"type": "unknown"}


func _deserialize_event(data: Dictionary) -> InputEvent:
	match String(data.get("type", "")):
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = int(data.get("code", 0))
			return key
		"joy_button":
			var button := InputEventJoypadButton.new()
			button.button_index = int(data.get("button", JOY_BUTTON_A))
			button.device = int(data.get("device", -1))
			return button
		"joy_axis":
			var axis := InputEventJoypadMotion.new()
			axis.axis = int(data.get("axis", JOY_AXIS_LEFT_X))
			axis.axis_value = signf(float(data.get("axis_value", 1.0)))
			axis.device = int(data.get("device", -1))
			return axis
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(data.get("button", MOUSE_BUTTON_LEFT))
			return mouse
	return null


func _event_text(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return {MOUSE_BUTTON_LEFT:"鼠左",MOUSE_BUTTON_RIGHT:"鼠右",MOUSE_BUTTON_MIDDLE:"鼠中",
			MOUSE_BUTTON_WHEEL_UP:"滚↑",MOUSE_BUTTON_WHEEL_DOWN:"滚↓"}.get(event.button_index,"鼠%d"%event.button_index)
	if event is InputEventKey:
		var key := event as InputEventKey
		return _key_label(_code(key))
	if event is InputEventJoypadButton:
		return _joy_button_label((event as InputEventJoypadButton).button_index)
	if event is InputEventJoypadMotion:
		return _joy_axis_label(event as InputEventJoypadMotion)
	return event.as_text()


func _joy_button_label(button: JoyButton) -> String:
	match button:
		JOY_BUTTON_A:
			return "手柄 A"
		JOY_BUTTON_B:
			return "手柄 B"
		JOY_BUTTON_X:
			return "手柄 X"
		JOY_BUTTON_Y:
			return "手柄 Y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "手柄 LB"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "手柄 RB"
		JOY_BUTTON_DPAD_LEFT:return "手柄 ←"
		JOY_BUTTON_DPAD_RIGHT:return "手柄 →"
		JOY_BUTTON_DPAD_UP:return "手柄 ↑"
		JOY_BUTTON_DPAD_DOWN:return "手柄 ↓"
		JOY_BUTTON_LEFT_STICK:return "手柄 LS"
		JOY_BUTTON_RIGHT_STICK:return "手柄 RS"
		_:
			return "手柄 %d" % int(button)


func _joy_axis_label(event: InputEventJoypadMotion) -> String:
	if event.axis == JOY_AXIS_LEFT_X:
		return "左摇杆←" if event.axis_value < 0.0 else "左摇杆→"
	if event.axis == JOY_AXIS_LEFT_Y:
		return "左摇杆↑" if event.axis_value < 0.0 else "左摇杆↓"
	if event.axis==JOY_AXIS_TRIGGER_LEFT:return "手柄 LT"
	if event.axis==JOY_AXIS_TRIGGER_RIGHT:return "手柄 RT"
	if event.axis==JOY_AXIS_RIGHT_X:return "R←" if event.axis_value<0 else "R→"
	if event.axis==JOY_AXIS_RIGHT_Y:return "R↑" if event.axis_value<0 else "R↓"
	return "轴%d%s" % [int(event.axis),"+" if event.axis_value>0 else "-"]


func _key_label(keycode: Key) -> String:
	var short := {KEY_LEFT:"←",KEY_RIGHT:"→",KEY_UP:"↑",KEY_DOWN:"↓",KEY_COMMA:",",KEY_PERIOD:".",KEY_SLASH:"/",KEY_APOSTROPHE:"'",KEY_SEMICOLON:";",KEY_SPACE:"SP",KEY_SHIFT:"⇧",KEY_CTRL:"CT",KEY_ENTER:"↵"}
	if short.has(keycode):
		return short[keycode]
	if DisplayServer.get_name() == "headless" or OS.has_feature("android"):
		return OS.get_keycode_string(keycode).to_upper()
	var localized := DisplayServer.keyboard_get_label_from_physical(keycode)
	return OS.get_keycode_string(localized).to_upper()


var solo := false
var training := false
const Match = preload("res://scripts/combat/match_config.gd")
# One session book per local route. Training, CPU, couch play and network
# do not overwrite each other's choices. Only the active format is committed.
var _books:Dictionary={"solo":{},"local":{},"training":{}}
var selection_book:Dictionary:
	get:
		return _books["training" if training else "solo" if solo else "local"]
	set(value):
		_books["training" if training else "solo" if solo else "local"]=value
var _queued_match:Dictionary={}
# One-shot transfer from a settled local game to its intermission editor.
# Never serialized to disk or mixed into the previous picks of another mode.
var intermission:Dictionary={}


func has_queued_match() -> bool:
	return not _queued_match.is_empty()


func submit_match(config:Dictionary,resources:Dictionary,online:bool) -> bool:
	if has_queued_match() or not Match.valid(config) or online!=(config.session>0):
		return false
	if not online and training and config.mode!=Match.Relay.SINGLE:
		return false
	config=Match.from_ticket(config.ticket)
	var pair:Array=config.teams
	if online:
		solo=false
		training=false
	else:
		selection_book.mode=config.mode
		if config.mode==Match.Relay.TEAM:
			selection_book.teams=pair.duplicate(true)
		else:
			selection_book.singles=[pair[0][0],pair[1][0]]
	map_id=config.map_id
	for i in 2:
		var id:int=pair[i][0]
		roster[i]=Match.Roster.KINDS[id]
		xuanling[i]=id==Match.Roster.SPIRIT_SLOT
	_queued_match={config=config,resources=resources}
	return true


func take_match() -> Dictionary:
	var payload:=_queued_match
	_queued_match={}
	return payload


func save_local_match() -> Array:
	return [solo,roster.duplicate(),xuanling.duplicate(),map_id,training]


func restore_local_match(saved:Array) -> void:
	if saved.size()!=5:
		return
	_queued_match={}
	solo=saved[0]
	roster=saved[1]
	xuanling=saved[2]
	map_id=saved[3]
	training=saved[4]


var roster := [0,1]
# Session-only appearance. The fighter profile and damage table are unchanged.
var xuanling := [false,false]
var shake := true
var flash := true
var ai_level := 1
var map_id := 0

const MAP_NAMES := preload("res://scripts/combat/stage_platforms.gd").MAP_NAMES

const AI_LEVEL_NAMES := ["简单", "普通", "困难", "专家", "大师", "地狱"]
const AI_LEVEL_CODES := ["SIMPLE", "NORMAL", "HARD", "EXPERT", "MASTER", "HELL"]
const AI_LEVEL_DESCRIPTIONS := [
	"观察较慢，防御和连招经常漏掉。",
	"会用基础连招和角色技能，适合练习抓住对手收招的时机。",
	"更快读招，能抓收招并完成主要连段。",
	"主动管理距离、能量、投射物和角色战术。",
	"最短反应，会针对习惯诱导防御并惩罚空招。",
	"极限反应与决策。拳术师启用第 6 帧防御、完美防御和起身压制的高压策略。",
]

func ai_level_name(level: int = -1) -> String:
	return AI_LEVEL_NAMES[clampi(ai_level if level < 0 else level, 0, AI_LEVEL_NAMES.size() - 1)]

func map_name(id: int = -1) -> String:
	return MAP_NAMES[clampi(map_id if id < 0 else id, 0, MAP_NAMES.size() - 1)]
