extends HBoxContainer
## A rematch request in a network room must never restart the local duel alone.
const Art=preload("res://scripts/presentation/manga.gd")
var arena
var net
var again:Button
var asking:=false
var wait_label:Label

func setup(game, network) -> void:
	arena=game
	net=network
	if net:
		wait_label=Label.new()
		wait_label.text="正在等待双方加载完成…"
		wait_label.position=Vector2(200,308)
		wait_label.size=Vector2(240,28)
		wait_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		wait_label.add_theme_font_size_override("font_size",13)
		wait_label.add_theme_constant_override("outline_size",6)
		wait_label.mouse_filter=MOUSE_FILTER_IGNORE
		wait_label.hide()
		get_parent().add_child(wait_label)
	mouse_filter=MOUSE_FILTER_IGNORE
	alignment=BoxContainer.ALIGNMENT_CENTER
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	offset_top=293
	offset_bottom=-21
	add_theme_constant_override("separation",11)
	again=_add("再战",_restart)
	if not net:
		_add("重新选角",func():get_tree().change_scene_to_file("res://scenes/select.tscn"))
	_add("离开房间" if net else "主菜单",_leave)
	hide()

func _add(title:String, action:Callable) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(110,36)
	b.focus_mode=Control.FOCUS_NONE
	Art.button(b,Art.NAVY,Art.CYAN,15)
	b.pressed.connect(action)
	add_child(b)
	return b

func update_state(done:bool) -> void:
	if wait_label:
		wait_label.visible=net.phase==net.LOADING and not asking and not done
	if done:
		asking=false
		if net and net.seat in [0,1]:
			again.disabled=net.votes[net.seat]
			again.text="等待对手" if again.disabled else "同意再战" if net.votes[1-net.seat] else "再战"
		else:
			again.text="再战"
		if not arena.duel.series.is_empty() and not arena.duel.series_complete():
			again.text="等待对手" if again.disabled else "下一局"
	visible=done or asking

func request_exit() -> void:
	asking=not asking
	again.text="继续对战"
	again.disabled=false
	visible=asking

func _restart() -> void:
	if asking:
		request_exit()
	elif net:
		net.rematch()
	else:
		hide()
		arena._restart()

func _leave() -> void:
	if net==NetRoom:NetRoom.leave_room()
	elif net==NetDuel:NetDuel.leave()
	else:get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
