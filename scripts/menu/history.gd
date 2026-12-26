extends Control
## Local match summaries. Open a recorded timeline without simulating the duel.
const MENU_SCENE := "res://scenes/main_menu.tscn"
const Print=preload("res://scripts/presentation/manga.gd")
const Reader=preload("res://scripts/menu/match_reader.gd")
const SKY=preload("res://assets/ui/duel/duel_sky.webp")
const Sounds=preload("res://scripts/presentation/menu_sounds.gd")
const INK=Print.INK
const PAPER=Print.PAPER
const MUTED=Print.DIM
const CYAN=Print.CYAN
const CORAL=Print.CORAL
const GOLD=Print.GOLD
const PANEL=Color("121b31f4")
const ROW=Color("1c2d47")
const BORDER=Color("3f5470")
const CHARACTER_ORDER := ["xuanling", "zj", "boxer", "naruto", "yanqiu", "xuanyi", "qingya", "yanchi", "shenbaiye", "moqianji"]

var _player_picker:OptionButton
var _mode_picker:OptionButton
var _back_button:Button
var _summary_values:Dictionary={}
var _character_box:VBoxContainer
var _history_list:VBoxContainer
var _history_scroll:ScrollContainer
var _range_label:Label
var _player_ids:Array[String]=[]
var _mode_ids:Array[String]=[]
var _updating_filters:=false
var _records:Array[Dictionary]=[]
var _reader:Reader
var _body:MarginContainer
var _last:Control
var _focus_buttons:Array[Button]=[]
const PAGE_SIZE=48
var _results:Array=[]
var _page:=0
var _more:Button
var _prev:Button

func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	Print.theme_for(self)
	_build_ui()
	_records=MatchLog.get_records()
	_populate_filters()
	_refresh_view()
	var target:Control=_back_button if _player_picker.disabled else _player_picker
	_focus.call_deferred(target)

func _focus(target:Control):
	if is_instance_valid(target) and target.is_visible_in_tree() and not target.is_queued_for_deletion():
		target.grab_focus()

func _unhandled_input(event:InputEvent):
	if is_instance_valid(_reader):return
	var key:=event as InputEventKey
	if event.is_action_pressed("ui_cancel") or (key and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE,KEY_F9]):
		get_viewport().set_input_as_handled()
		_go_back()
	elif key and key.pressed and key.keycode in [KEY_PAGEUP,KEY_PAGEDOWN] and not _results.is_empty():
		get_viewport().set_input_as_handled()
		_page_by(1 if key.keycode==KEY_PAGEDOWN else -1)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_texture_rect(SKY,Rect2(0,0,size.x,size.y),false,Color(1,1,1,.26))
	draw_rect(Rect2(0,0,size.x,size.y),Color("0b142b7d"))
	Print.skew(self,0,0,152,44,Color("243553"),-19.)
	Print.skew(self,0,0,13,44,CYAN,-8.)
	Print.tone(self,Vector2(150,6),18,7,Color(CYAN,.18))
	Print.skew(self,0,size.y-21,size.x+12,22,INK)
	Print.skew(self,12,size.y-21,100,1,CYAN,0.)
	Print.skew(self,size.x-112,size.y-21,100,1,CORAL,0.)

func _label(parent:Node,s:String,px:int,col:Color,weight:=620)->Label:
	var l:=Label.new()
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.text=s
	l.add_theme_font_override("font",Print.face(weight))
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",col)
	l.add_theme_constant_override("line_spacing",0)
	parent.add_child(l)
	return l

func _theme_box(color:Color,accent:Color,space:=4,tilt:=0.)->StyleBoxFlat:
	var bg:=StyleBoxFlat.new()
	bg.bg_color=color
	bg.set_content_margin_all(space)
	bg.skew=Vector2(tilt,0)
	bg.border_color=accent
	bg.border_width_left=2
	bg.border_width_bottom=1
	return bg

func _panel(parent:Node,id:String,width:int)->VBoxContainer:
	var panel:=PanelContainer.new()
	panel.name=id
	panel.custom_minimum_size.x=width
	if not width:panel.size_flags_horizontal=SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_theme_box(PANEL,BORDER,7))
	parent.add_child(panel)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	panel.add_child(stack)
	return stack

func _filter(where:Control,id:String,width:int)->OptionButton:
	var o:=OptionButton.new()
	o.name=id
	o.custom_minimum_size=Vector2(width,26)
	o.size_flags_vertical=SIZE_SHRINK_CENTER
	o.fit_to_longest_item=false
	o.clip_text=true
	o.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","focus","hover","pressed","disabled"]:
		var on:bool=state not in ["normal","disabled"]
		o.add_theme_stylebox_override(state,_theme_box(Color("22405d") if on else ROW,CYAN if on else BORDER,5,-.06))
		o.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",MUTED if state=="disabled" else PAPER)
	o.add_theme_font_size_override("font_size",11)
	Print.popup(o.get_popup())
	o.item_selected.connect(_on_filter_changed)
	where.add_child(o)
	return o

func _build_ui():
	_body=MarginContainer.new()
	_body.name="Margin"
	add_child(_body)
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		_body.add_theme_constant_override("margin_"+side,14 if side in ["left","right"] else 7)
	var layout:=VBoxContainer.new()
	layout.name="Content"
	layout.add_theme_constant_override("separation",6)
	_body.add_child(layout)
	var header:=HBoxContainer.new()
	header.name="Header"
	header.custom_minimum_size.y=32
	header.add_theme_constant_override("separation",9)
	layout.add_child(header)
	_label(header," 历史战绩",21,PAPER,900).custom_minimum_size.x=136
	_label(header,"本机记录",11,MUTED).size_flags_horizontal=SIZE_EXPAND_FILL
	_player_picker=_filter(header,"PlayerFilter",120)
	_mode_picker=_filter(header,"ModeFilter",107)
	_back_button=Button.new()
	_back_button.name="BackButton"
	_back_button.text="返回主菜单"
	_back_button.custom_minimum_size=Vector2(82,26)
	_back_button.size_flags_vertical=SIZE_SHRINK_CENTER
	Print.button(_back_button,ROW,GOLD,11)
	_back_button.pressed.connect(_go_back)
	header.add_child(_back_button)
	var summary:=HBoxContainer.new()
	summary.name="Summary"
	summary.add_theme_constant_override("separation",6)
	layout.add_child(summary)
	for spec in [["matches","对局",PAPER],["wins","胜场",CYAN],["losses","负场",CORAL],
			["win_rate","胜率",GOLD],["damage_average","场均伤害",PAPER],["perfect_blocks","完美防御",PAPER]]:
		var box:=PanelContainer.new()
		box.size_flags_horizontal=SIZE_EXPAND_FILL
		box.custom_minimum_size.y=48
		box.add_theme_stylebox_override("panel",_theme_box(Color("192840ee"),spec[2],1,-.104))
		summary.add_child(box)
		var col:=VBoxContainer.new()
		col.add_theme_constant_override("separation",-3)
		col.alignment=BoxContainer.ALIGNMENT_CENTER
		box.add_child(col)
		var v:=_label(col,"0",19,spec[2],870)
		v.name="Value_"+spec[0]
		v.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_summary_values[spec[0]]=v
		_label(col,spec[1],10,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var body:=HBoxContainer.new()
	body.name="Body"
	body.size_flags_vertical=SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	layout.add_child(body)
	var left:=_panel(body,"CharacterPanel",216)
	var bar:=HBoxContainer.new()
	left.add_child(bar)
	_label(bar,"角色表现",13,CYAN,820).size_flags_horizontal=SIZE_EXPAND_FILL
	_label(bar,"胜 / 场    胜率    均伤",10,MUTED)
	# Keep the ninth fighter reachable on the 360p layout and on touch displays.
	var character_scroll:=ScrollContainer.new()
	character_scroll.name="CharacterScroll"
	character_scroll.size_flags_vertical=SIZE_EXPAND_FILL
	character_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(character_scroll)
	_character_box=VBoxContainer.new()
	_character_box.name="CharacterRows"
	_character_box.size_flags_horizontal=SIZE_EXPAND_FILL
	_character_box.add_theme_constant_override("separation",3)
	character_scroll.add_child(_character_box)
	var right:=_panel(body,"HistoryPanel",0)
	var line:=HBoxContainer.new()
	right.add_child(line)
	_label(line,"最近对局",13,CYAN,820).size_flags_horizontal=SIZE_EXPAND_FILL
	_range_label=_label(line,"",10,MUTED)
	for step in [-1,1]:
		var b:=Button.new()
		b.text="上页" if step<0 else "下页"
		b.custom_minimum_size=Vector2(37,18)
		Print.button(b,ROW,CYAN,10)
		line.add_child(b)
		b.pressed.connect(_page_by.bind(step))
		if step==1:_more=b
		else:_prev=b
	_history_scroll=ScrollContainer.new()
	_history_scroll.name="HistoryScroll"
	_history_scroll.size_flags_vertical=SIZE_EXPAND_FILL
	_history_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_history_scroll.follow_focus=true
	right.add_child(_history_scroll)
	_history_list=VBoxContainer.new()
	_history_list.name="HistoryRows"
	_history_list.size_flags_horizontal=SIZE_EXPAND_FILL
	_history_list.add_theme_constant_override("separation",4)
	_history_scroll.add_child(_history_list)
	var footer:=HBoxContainer.new()
	layout.add_child(footer)
	_label(footer,"选中对局查看详情  ·  有逐帧记录时可复盘",10,MUTED).size_flags_horizontal=SIZE_EXPAND_FILL
	_label(footer,"F9 / Esc  返回",10,GOLD,730)

func _populate_filters() -> void:
	_updating_filters = true
	var records := _records
	var players := MatchLog.list_players(records)
	_player_picker.clear()
	_player_ids.clear()
	for player: Dictionary in players:
		_player_ids.append(String(player["id"]))
		_player_picker.add_item(String(player["label"]))
	var preferred := _player_ids.find("local_p1")
	if preferred < 0 and not _player_ids.is_empty():
		preferred = 0
	if preferred >= 0:
		_player_picker.select(preferred)
	_player_picker.disabled = _player_ids.is_empty()
	if _player_ids.is_empty():_player_picker.add_item("暂无玩家")

	_mode_picker.clear()
	_mode_ids = [""]
	_mode_picker.add_item("全部模式")
	for mode: String in MatchLog.MODE_LABELS:
		for record: Dictionary in records:
			if String(record.get("mode", "")) == mode:
				_mode_ids.append(mode)
				_mode_picker.add_item(String(MatchLog.MODE_LABELS[mode]))
				break
	_mode_picker.select(0)
	_updating_filters = false


func _on_filter_changed(_index: int) -> void:
	if not _updating_filters:
		Sounds.play(self,"tick")
		_refresh_view()


func _refresh_view() -> void:
	var records := _records
	var player_id := ""
	if not _player_ids.is_empty() and _player_picker.selected >= 0:
		player_id = _player_ids[_player_picker.selected]
	var mode_filter := ""
	if not _mode_ids.is_empty() and _mode_picker.selected >= 0:
		mode_filter = _mode_ids[_mode_picker.selected]
	var summary := MatchLog.summarize_player(player_id, mode_filter, records)
	_set_summary(summary)
	_rebuild_characters(summary)
	_rebuild_history(records, player_id, mode_filter)


func _set_summary(summary: Dictionary) -> void:
	(_summary_values["matches"] as Label).text = str(int(summary["matches"]))
	(_summary_values["wins"] as Label).text = str(int(summary["wins"]))
	(_summary_values["losses"] as Label).text = str(int(summary["losses"]))
	(_summary_values["win_rate"] as Label).text = "%d%%" % roundi(float(summary["win_rate"]) * 100.0)
	(_summary_values["damage_average"] as Label).text = "%.1f" % float(summary["damage_average"])
	(_summary_values["perfect_blocks"] as Label).text = str(int(summary["perfect_blocks"]))


func _rebuild_characters(summary: Dictionary) -> void:
	_clear_children(_character_box)
	var characters: Dictionary = summary["characters"]
	var shown := 0
	for character_id: String in CHARACTER_ORDER:
		if not characters.has(character_id):
			continue
		var entry: Dictionary = characters[character_id]
		_character_box.add_child(_character_row(entry))
		shown += 1
	if shown == 0:
		_character_box.add_child(_empty_label("完成对局后，这里会显示各角色数据。"))


func _character_row(entry:Dictionary)->Control:
	var row:=Control.new()
	row.custom_minimum_size.y=22
	row.draw.connect(_draw_character.bind(row,entry))
	return row

func _draw_character(row:Control,entry:Dictionary):
	var total:=maxi(1,int(entry["matches"]))
	var wins:=int(entry["wins"])
	var k:=float(wins)/total
	var avg:=float(entry["damage_total"])/total
	Print.skew(row,2,0,row.size.x-2,21,ROW,-2.)
	Print.skew(row,2,20,(row.size.x-2)*k,1,CYAN,-.2)
	Print.text(row,str(entry.name),6,15,11,PAPER,53,0,730)
	Print.text(row,"%d / %d"%[wins,total],59,15,10,MUTED,58,2)
	Print.text(row,"%d%%"%roundi(100*k),119,15,11,GOLD,39,2,740)
	Print.text(row,"%.1f"%avg,159,15,10,PAPER,38,2)

func _rebuild_history(records:Array[Dictionary],player_id:String,mode_filter:String):
	_results.clear()
	_page=0
	for k in range(records.size()-1,-1,-1):
		var record:=records[k]
		if mode_filter!="" and record.get("mode","")!=mode_filter:continue
		var pair:Array=record.get("participants",[])
		if pair.size()!=2:continue
		for i in 2:
			if pair[i].get("player_id","")==player_id:
				_results.append([record,pair[i],pair[1-i]])
				break
	_page_view()

func _page_by(step:int):
	var wanted:=clampi(_page+step,0,maxi(0,(_results.size()-1)/PAGE_SIZE))
	if wanted==_page:return
	_page=wanted
	Sounds.play(self,"tick")
	_page_view()
	if not _focus_buttons.is_empty():_focus.call_deferred(_focus_buttons[0])

func _page_view():
	_clear_children(_history_list)
	_focus_buttons.clear()
	_history_scroll.scroll_vertical=0
	var count:=_results.size()
	var start:=_page*PAGE_SIZE
	var stop:=mini(count,start+PAGE_SIZE)
	for index in range(start,stop):
		var row:Array=_results[index]
		_history_list.add_child(_history_row(row[0],row[1],row[2]))
	_range_label.text="%d – %d  /  %d 场 "%[start+1,stop,count] if count>PAGE_SIZE else "共 %d 场 "%count
	_prev.visible=count>PAGE_SIZE
	_more.visible=count>PAGE_SIZE
	_prev.disabled=start==0
	_more.disabled=stop==count
	if count==0:
		_history_list.add_child(_empty_label("没有符合条件的对局。\n完成一局对战后，战绩会自动保存在这里。"))

func _history_row(record:Dictionary,selected:Dictionary,opponent:Dictionary)->Button:
	var win:String=selected.get("outcome","draw")
	var outcome:="胜" if win=="win" else "负" if win=="loss" else "平"
	var ink:Color=CYAN if win=="win" else CORAL if win=="loss" else GOLD
	var row:=Button.new()
	row.name="Match_"+str(record.get("id",0))
	row.custom_minimum_size.y=50
	row.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","focus","pressed"]:
		var active:bool=state!="normal"
		row.add_theme_stylebox_override(state,_theme_box(Color("2d4762") if active else ROW,ink,3))
	row.pressed.connect(_open_reader.bind(row,record))
	_focus_buttons.append(row)
	var content:=HBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left=5
	content.offset_right=-7
	content.mouse_filter=MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",5)
	row.add_child(content)
	var badge:=_label(content,outcome,16,ink,860)
	badge.custom_minimum_size.x=21
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var detail:=VBoxContainer.new()
	detail.size_flags_horizontal=SIZE_EXPAND_FILL
	detail.mouse_filter=MOUSE_FILTER_IGNORE
	detail.alignment=BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation",0)
	content.add_child(detail)
	var lead:=HBoxContainer.new()
	lead.mouse_filter=MOUSE_FILTER_IGNORE
	detail.add_child(lead)
	var title:=_label(lead,"%s  对  %s   ·   %s"%[selected.get("character_name","未知"),opponent.get("character_name","未知"),
		MatchLog.MODE_LABELS.get(record.get("mode",""),"对局")],11,PAPER,730)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	title.clip_text=true
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(lead,_format_time(int(record.get("timestamp_unix",0))).substr(5),10,MUTED)
	var sub:=HBoxContainer.new()
	sub.mouse_filter=MOUSE_FILTER_IGNORE
	detail.add_child(sub)
	var stats:=_label(sub,"%s  ·  %.1f 秒  ·  伤害 %d  ·  命中 %d  ·  完防 %d"%[
		record.get("map_name","未知场地"),float(record.get("duration_seconds",0)),
		int(selected.get("damage_dealt",0)),int(selected.get("hits",0)),int(selected.get("perfect_blocks",0))],10,MUTED)
	stats.size_flags_horizontal=SIZE_EXPAND_FILL
	stats.clip_text=true
	stats.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var recorded:=int(record.get("frame_count",0))>0 and String(record.get("frame_file",""))!=""
	_label(sub,"复盘 ›" if recorded else "详情 ›",10,ink,730)
	row.tooltip_text=title.text+"   "+_format_time(int(record.get("timestamp_unix",0)))
	return row

func _open_reader(button:Button,record:Dictionary):
	if is_instance_valid(_reader):return
	_last=button
	_body.hide()
	Sounds.play(self,"confirm")
	_reader=Reader.new()
	add_child(_reader)
	_reader.closed.connect(_close_reader)
	_reader.inspect_record(record,_format_time(int(record.get("timestamp_unix",0))))

func _close_reader():
	if not is_instance_valid(_reader):return
	_reader.queue_free()
	_reader=null
	_body.show()
	Sounds.play(self,"back")
	if is_instance_valid(_last):_focus.call_deferred(_last)

func _format_time(unix_time: int) -> String:
	var zone: Dictionary = Time.get_time_zone_from_system()
	var offset := int(zone.get("bias", 0)) * 60
	var stamp := Time.get_datetime_dict_from_unix_time(unix_time + offset)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(stamp["year"]), int(stamp["month"]), int(stamp["day"]),
		int(stamp["hour"]), int(stamp["minute"]),
	]


func _empty_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 11)
	label.custom_minimum_size.y=120
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", MUTED)
	return label


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _go_back() -> void:
	Sounds.play(self,"back")
	get_tree().change_scene_to_file(MENU_SCENE)
