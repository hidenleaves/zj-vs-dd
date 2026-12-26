extends Control
const Print=preload("res://scripts/presentation/manga.gd")

const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

const Stage=preload("res://scripts/presentation/skyline.gd")
var loading_selector := false
@onready var packs = get_node_or_null("/root/WebPacks")
const Protocol=preload("res://scripts/net/protocol.gd")
const GOLD=Print.CYAN
const LIGHT=Print.PAPER
const MUTED=Print.DIM
const CORAL=Print.CORAL
const PAPER=Print.PAPER
const INK=Print.INK
var tab:="lobby"
var ip:=LineEdit.new()
var port:=LineEdit.new()
var sip:=LineEdit.new()
var sport:=LineEdit.new()
var home:Button
var join:Button
var back:Button
var share:Button
var selector
var addresses:=PackedStringArray()
var tab_lobby:Button
var tab_direct:Button
var route_main:Button
var route_alt:Button
var route_custom:Button
var route:=""
var route_picker:=false
var connect_btn:Button
var create_btn:Button
var quick_btn:Button
var cpu_btn:Button
var cut_btn:Button
var code_in:LineEdit
var code_join:Button
var copy_btn:Button
var prev_key:=""
var copied:=0
var last_list:=0
var auto_tried:=false
var version=VersionClient
var _update_prompt
var _pending:Callable
var _stage:Node2D
var _local_web:=false
var _desktop_preview:=false
func style(bg:Color,border:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(1)
	return s

func focus_style(border:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color.TRANSPARENT
	s.border_color=border
	s.set_border_width_all(3)
	s.set_corner_radius_all(1)
	s.expand_margin_left=1.0
	s.expand_margin_top=1.0
	s.expand_margin_right=1.0
	s.expand_margin_bottom=1.0
	return s

func place(c:Control,x:int,y:int,w:int,h:int):
	add_child(c)
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	c.add_theme_font_override("font",Print.face(650))
	c.add_theme_font_size_override("font_size",15 if _touch_ui else 13)
	c.add_theme_color_override("font_color",LIGHT)
	c.add_theme_color_override("font_hover_color",Print.INK)
	c.add_theme_color_override("font_focus_color",LIGHT)
	c.add_theme_color_override("font_pressed_color",Print.INK)
	c.add_theme_stylebox_override("normal",style(Color("202431"),Color(LIGHT,0.72)))
	c.add_theme_stylebox_override("hover",style(GOLD,Print.INK))
	c.add_theme_stylebox_override("pressed",style(CORAL,Print.INK))
	c.add_theme_stylebox_override("focus",focus_style(Color("8ffff8")))
	if c is LineEdit:
		for key in ["normal","hover"]:
			var box=style(Color("0c172c"),Color("6894ac" if key=="hover" else "436277"))
			box.content_margin_left=8
			box.content_margin_right=8
			c.add_theme_stylebox_override(key,box)
		c.add_theme_color_override("font_placeholder_color",Color("92a7ba"))
		c.add_theme_color_override("caret_color",Print.CYAN)
	elif c is Button:
		Print.button(c,Color("263854"),Print.CYAN,14 if _touch_ui else 13)

func button(title:String,x:int,y:int,w:int,action:Callable)->Button:
	var b:=Button.new()
	b.text=title
	place(b,x,y,w,33)
	b.pressed.connect(action)
	return b

var _touch_ui:=false
var _back_default:=true
var _editing:LineEdit
var _rest:Rect2
var _editor_bar:ColorRect
var _editor_name:Label

func _ready():
	_touch_ui=MobileDisplay.uses_touch()
	if _touch_ui:
		_back_default=get_tree().quit_on_go_back
		get_tree().quit_on_go_back=false
	_stage=Stage.new()
	_stage.z_index=-2
	add_child(_stage)
	if _touch_ui:
		_stage.add_to_group("wing_source")
		_editor_bar=ColorRect.new()
		_editor_bar.color=Color("0c172c")
		_editor_bar.size=Vector2(640,88)
		_editor_bar.z_index=8
		_editor_bar.hide()
		add_child(_editor_bar)
		Print.theme_for(_editor_bar,680)
		_editor_name=Label.new()
		_editor_name.position=Vector2(22,28)
		_editor_name.add_theme_font_size_override("font_size",14)
		_editor_name.add_theme_color_override("font_color",GOLD)
		_editor_bar.add_child(_editor_name)
		var done:=Button.new()
		done.text="完成"
		done.position=Vector2(515,23)
		done.size=Vector2(95,40)
		Print.button(done,Print.NAVY,Print.GOLD,15)
		done.focus_mode=Control.FOCUS_NONE
		done.pressed.connect(_end_edit)
		_editor_bar.add_child(done)
	for addr in IP.get_local_addresses():
		if "." in addr and not ":" in addr and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			addresses.append(addr)
	if not addresses.size(): addresses.append("127.0.0.1")

	ip.placeholder_text="房主 IPv4 地址"
	ip.text=NetDuel.address
	ip.max_length=45
	place(ip,89,139,322,33)
	port.text=str(NetDuel.port)
	port.max_length=5
	place(port,426,139,124,33)
	home=button("创建房间   /   P1",89,193,223,_enter.bind(true))
	join=button("加入房间   /   P2",327,193,223,_enter.bind(false))
	share=button("复制 IP",430,177,110,_copy)

	sip.placeholder_text="服务器 IP 或主机名"
	_local_web=NetRoom.local_web_preview()
	_desktop_preview=ProjectSettings.get_setting("application/config/duel_preview",false) and not _web_client()
	var saved_fixed:=NetRoom.fixed_port(NetRoom.address)>0
	sip.text="" if saved_fixed else NetRoom.address
	if _desktop_preview and sip.text.is_empty():sip.text="127.0.0.1"
	sip.max_length=64
	place(sip,89,139,322,33)
	sport.text=str(Protocol.PORT if saved_fixed else NetRoom.port)
	sport.max_length=5
	place(sport,426,139,124,33)
	for field in [sip, sport]:
		field.text_submitted.connect(func(_value: String): _connect_server())
	route=NetRoom.default_route()
	route_picker=not _web_client() or NetRoom.fixed_port(route)>0
	if _desktop_preview and NetRoom.address.is_empty():route=""
	route_main=button("互通主线",266,84,95,_choose_route.bind(NetRoom.CROSS_MAIN))
	route_alt=button("互通备线",365,84,95,_choose_route.bind(NetRoom.CROSS_ALT))
	route_custom=button("自定义",464,84,86,_choose_route.bind(""))
	connect_btn=button("连接服务器",89,193,223,_connect_server)
	create_btn=button("创建房间",89,142,108,_create)
	quick_btn=button("随机匹配",201,142,108,_quick)
	cpu_btn=button("人机对战",313,142,108,_cpu)
	cut_btn=button("断开服务器",425,142,130,_disconnect)
	code_in=LineEdit.new()
	code_in.placeholder_text="6 位房间号"
	code_in.max_length=6
	place(code_in,160,189,150,33)
	code_in.text_submitted.connect(func(_value: String): _join_code())
	code_join=button("加入房间",320,189,160,_join_code)
	copy_btn=button("复制房间号",192,236,256,_copy_code)

	tab_lobby=button("大厅",89,84,80,_set_tab.bind("lobby"))
	tab_direct=button("直连",173,84,80,_set_tab.bind("direct"))
	back=button("返回",523,25,76,_back)
	if _touch_ui:
		for field:LineEdit in [ip,sip,port,sport,code_in]:
			field.virtual_keyboard_enabled=true
			field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_URL if field in [ip,sip] else LineEdit.KEYBOARD_TYPE_NUMBER
			field.select_all_on_focus=true
			field.clear_button_enabled=true
		sip.placeholder_text="服务器地址或 ws:// 链接"
	_update_prompt=preload("res://scripts/update/prompt.gd").new()
	_update_prompt.client=version
	_update_prompt.lobby=true
	_update_prompt.visible=NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF
	add_child(_update_prompt)
	version.status_changed.connect(_resume_connection,CONNECT_DEFERRED)
	_update_prompt.dismissed.connect(_resume_connection,CONNECT_DEFERRED)
	for field in [ip,port,sip,sport]:
		field.text_changed.connect(_address_edited)
	_refresh()
	if not auto_tried and NetDuel.phase==NetDuel.OFF and NetRoom.phase==NetRoom.OFF:
		auto_tried=true
		_request_connection(_auto_connect)

func _address_edited(_new_text:String):
	# Editing after pressing Connect invalidates the captured destination.
	_pending=Callable()

func _auto_connect():
	if NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF and tab=="lobby":
		NetRoom.auto_connect()
		_refresh()

func _request_connection(action:Callable):
	_pending=action
	if not version.busy and not version.ready_to_apply:version.check_latest()
	_resume_connection()

func _resume_connection():
	if not is_inside_tree():return
	queue_redraw()
	if not _pending.is_valid() or version.busy:return
	if _update_prompt.opened() and version.can_connect():return
	var action:=_pending
	_pending=Callable()
	if not version.can_connect():
		if _update_prompt.visible:_update_prompt.open()
		return
	action.call()

func _web_client()->bool:
	return OS.has_feature("web")

func _copy():
	DisplayServer.clipboard_set(addresses[0])
	copied=Time.get_ticks_msec()+1600

func _copy_code():
	DisplayServer.clipboard_set(Protocol.code_text(NetRoom.code))
	copied=Time.get_ticks_msec()+1600

func _enter(host:bool):
	_request_connection(_open_direct.bind(host,ip.text.strip_edges(),port.text.to_int()))

func _open_direct(host:bool,address:String,number:int):
	if _web_client():
		return
	if NetRoom.phase!=NetRoom.OFF:
		NetRoom.stop("已切换到直连")
	NetDuel.open(host,address,number)
	_refresh()

func _choose_route(url:String):
	if tab!="lobby" or NetRoom.phase!=NetRoom.OFF or NetDuel.phase!=NetDuel.OFF:return
	if not route_picker or (_web_client() and url.is_empty()):return
	_pending=Callable()
	if _touch_ui and _editing:_end_edit()
	route=url
	_refresh()

func _connect_server():
	if route_picker and NetRoom.fixed_port(route):
		_request_connection(_open_server.bind(route,NetRoom.fixed_port(route)))
	else:
		_request_connection(_open_server.bind(sip.text.strip_edges(),sport.text.to_int()))

func _open_server(address:String,number:int):
	NetRoom.connect_server(address,number)
	_refresh()

func _create():
	if not version.can_connect():return
	NetRoom.create_room()
	_refresh()

func _quick():
	if not version.can_connect():return
	NetRoom.quick_match()
	_refresh()

func _cpu():
	if not version.can_connect():return
	NetRoom.create_cpu_room()
	_refresh()

func _join_code():
	var n:=code_in.text.strip_edges()
	if n.length()!=6 or not n.is_valid_int() or n[0] in ["+","-"]:
		NetRoom.note="请输入 6 位房间号"
		return
	if not version.can_connect():return
	NetRoom.join_room(n.to_int())
	_refresh()

func _disconnect():
	NetRoom.disconnect_server()
	_refresh()

func _set_tab(which:String):
	if _web_client() and which=="direct":
		return
	if NetDuel.phase!=NetDuel.OFF or NetRoom.phase!=NetRoom.OFF:
		return
	if tab != which:
		_pending=Callable()
		MenuSounds.play(self, "tick")
	tab=which
	_refresh()

func _back():
	if _update_prompt.opened():
		_update_prompt.dismiss()
		return
	_pending=Callable()
	MenuSounds.play(self, "back")
	if tab=="direct":
		if NetDuel.phase==NetDuel.OFF: get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		else: NetDuel.leave()
	elif NetRoom.phase==NetRoom.OFF:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	elif NetRoom.phase in [NetRoom.WAITING,NetRoom.ROOM,NetRoom.LOADING,NetRoom.OVER]:
		NetRoom.leave_room()
	else:
		NetRoom.disconnect_server()
	_refresh()

func _unhandled_key_input(event):
	if OS.has_feature("android"):return
	if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if _touch_ui:_mobile_back()
		else:_back()

func _exit_tree():
	if _touch_ui:
		get_tree().quit_on_go_back=_back_default
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):DisplayServer.virtual_keyboard_hide()

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and _touch_ui and is_inside_tree():
		_mobile_back()

func _mobile_back():
	if _update_prompt.opened():
		_update_prompt.dismiss()
		return
	var focus:=get_viewport().gui_get_focus_owner()
	if focus is LineEdit:
		focus.release_focus()
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):DisplayServer.virtual_keyboard_hide()
	elif is_instance_valid(selector):
		selector.back()
	else:
		_back()

func _end_edit():
	if is_instance_valid(_editing):
		_editing.release_focus()
		_editing.position=_rest.position
		_editing.size=_rest.size
		_editing.z_index=0
		_editing=null
	_editor_bar.hide()
	DisplayServer.virtual_keyboard_hide()

func _avoid_keyboard():
	# Some Android keyboards report a zero height even when covering most
	# of the window. Keep the original LineEdit and IME composition intact.
	var focus:=get_viewport().gui_get_focus_owner()
	if focus==_editing:return
	if _editing:
		_editing.position=_rest.position
		_editing.size=_rest.size
		_editing.z_index=0
		_editing=null
		_editor_bar.hide()
	if focus is LineEdit and focus.get_parent()==self:
		_editing=focus
		_rest=Rect2(focus.position,focus.size)
		_editor_name.text="端口" if focus in [port,sport] else "房间号" if focus==code_in else "服务器地址"
		move_child(_editor_bar,-1)
		move_child(focus,-1)
		_editor_bar.show()
		focus.z_index=9
		focus.position=Vector2(115,23)
		focus.size=Vector2(380,40)

func _process(_dt):
	if _touch_ui and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):_avoid_keyboard()
	if NetRoom.phase==NetRoom.LOBBY and Time.get_ticks_msec()-last_list>2000:
		last_list=Time.get_ticks_msec()
		NetRoom.refresh_lobby()
	_refresh()

func _load_selector():
	loading_selector=true
	var ok:bool=await packs.prepare(["select"])
	loading_selector=false
	if not ok and _room_active():
		NetRoom.leave_room("选角资源加载失败，请重新加入")

func _refresh():
	if _web_client() and tab=="direct": tab="lobby"
	if NetDuel.phase!=NetDuel.OFF: tab="direct"
	elif NetRoom.phase!=NetRoom.OFF: tab="lobby"
	var dp:=NetDuel.phase
	var rp:=NetRoom.phase
	var direct:=tab=="direct"
	_update_prompt.visible=dp==NetDuel.OFF and rp==NetRoom.OFF
	var blocked:bool=not version.busy and not version.can_connect()
	for b in [connect_btn,home,join,create_btn,cpu_btn,quick_btn,code_join]:
		b.disabled=blocked
	var key:="%s:%d:%s" % [tab,(dp if direct else rp),route]
	# Hiding a Control cancels focus and any mouse press in progress.
	if key != prev_key:
		for c in [ip,port,home,join,share,sip,sport,route_main,route_alt,route_custom,connect_btn,create_btn,quick_btn,cpu_btn,cut_btn,code_in,code_join,copy_btn]:
			c.visible=false


	tab_lobby.visible=dp==NetDuel.OFF and rp==NetRoom.OFF
	tab_direct.visible=tab_lobby.visible and not _web_client()
	if key!=prev_key:
		Print.button(tab_lobby,Print.CYAN if tab=="lobby" else Print.NAVY,Print.GOLD,13)
		Print.button(tab_direct,Print.CYAN if tab=="direct" else Print.NAVY,Print.GOLD,13)

	if direct:
		back.text="返回" if dp==NetDuel.OFF else "离开"
		if dp==NetDuel.OFF:
			for c in [ip,port,home,join]: c.visible=true

		elif dp==NetDuel.WAITING:
			share.visible=true
			share.text="已复制" if copied>Time.get_ticks_msec() else "复制 IP"

	else:
		if rp==NetRoom.OFF:
			back.text="返回"
			connect_btn.visible=true
			if route_picker:
				route_main.visible=true
				route_alt.visible=true
				route_custom.visible=not _web_client()
				if key!=prev_key:
					var port_id:=NetRoom.fixed_port(route)
					for item in [[route_main,8443],[route_alt,80],[route_custom,0]]:
						Print.button(item[0],Print.CYAN if item[1]==port_id else Print.NAVY,Print.GOLD,13)
					connect_btn.text="进入互通大厅" if port_id else "连接服务器"
			if not _web_client() and route.is_empty():
				sip.visible=true
				sport.visible=true
		elif rp==NetRoom.CONNECTING:
			back.text="取消"
		elif rp==NetRoom.LOBBY:
			back.text="断开"
			cut_btn.text="切换线路" if route_picker else "断开服务器"
			for c in [create_btn,quick_btn,cpu_btn,cut_btn,code_in,code_join]: c.visible=true
		elif rp==NetRoom.WAITING:
			back.text="离开房间"
			copy_btn.visible=true
			copy_btn.text="已复制" if copied>Time.get_ticks_msec() else "复制房间号"
		else:
			back.text="离开房间"

	back.visible=not _room_active()
	_stage.visible=back.visible
	if packs!=null and rp==NetRoom.WAITING and key!=prev_key:
		packs.require_pack("select")
	if _room_active():
		if selector==null:
			if packs!=null and not packs.mounted.has("select"):
				if not loading_selector and not packs.busy: _load_selector()
				return
			selector=load("res://scripts/menu/online_select.gd").new()
			selector.lobby=self
			selector.net=NetDuel if direct else NetRoom
			add_child(selector)
		selector.sync_room()
		if prev_key!=key:
			prev_key=key
			queue_redraw()
		return
	if selector!=null:
		remove_child(selector)
		selector.queue_free()
		selector=null
	if key!=prev_key:
		prev_key=key
		if _update_prompt.opened():_update_prompt.later.grab_focus()
		elif direct:
			if dp==NetDuel.OFF: home.grab_focus()
			else: back.grab_focus()
		else:
			if rp==NetRoom.OFF: connect_btn.grab_focus()
			elif rp==NetRoom.LOBBY: create_btn.grab_focus()
			elif rp==NetRoom.WAITING: copy_btn.grab_focus()
			else: back.grab_focus()
	queue_redraw()

func _room_active()->bool:
	return (tab=="direct" and NetDuel.phase in [NetDuel.ROOM,NetDuel.LOADING]) or (tab=="lobby" and NetRoom.phase in [NetRoom.ROOM,NetRoom.LOADING,NetRoom.OVER])

func label(text:String,x:int,y:int,px:int,color:Color=LIGHT,w:int=-1,align:int=-1):
	var alignment:=align if align>=0 else (HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT)
	Print.text(self,text,x,y,px,color,w,alignment,800 if px>=16 else 620)

func _draw():
	if _room_active():
		return
	draw_rect(Rect2(0,0,640,360),Color("0d122697"))
	draw_colored_polygon(PackedVector2Array([Vector2(54,82),Vector2(591,77),Vector2(586,299),Vector2(47,294)]),Color(CORAL,0.92))
	draw_colored_polygon(PackedVector2Array([Vector2(49,77),Vector2(590,72),Vector2(585,294),Vector2(44,289)]),GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(49,77),Vector2(584,74),Vector2(580,290),Vector2(45,286)]),Color("171824fa"))
	draw_rect(Rect2(49,77,542,2),GOLD)
	Print.tone(self,Vector2(52,223),6,13,Color("d4fff62e"))
	Print.tone(self,Vector2(550,88),5,9,Color("d4fff62e"))
	Print.skew(self,24,28,9,30,Print.CYAN)
	Print.skew(self,36,28,4,30,Print.CORAL)
	draw_line(Vector2(19,18),Vector2(625,18),Color(LIGHT,0.28),1)
	draw_line(Vector2(19,343),Vector2(625,343),Color(GOLD,0.48),1)
	label("联网对战",48,53,26)
	if tab=="direct":
		label("02   /   局域网直连",175,50,12,GOLD)
		_draw_direct()
	else:
		label("01   /   对战大厅",175,50,12,GOLD)
		_draw_lobby()
	var version_color:=MUTED if version.busy else GOLD if version.can_connect() else CORAL
	var wire:="大厅 %d"%Protocol.VERSION if _web_client() else "大厅 %d  /  直连 %d"%[Protocol.VERSION,NetDuel.VERSION]
	label(version.status_text+"    ·    "+wire,20,313,10,version_color,600)
	label("直连请填写房主地址和端口" if _touch_ui and tab=="direct" else "双方需连接同一台服务器，使用房间号加入" if _touch_ui else "双方各用自己的 P1 键位     /     Esc 返回或离开",16,334,12,LIGHT,608)

func _draw_direct():
	var dp:=NetDuel.phase
	if dp==NetDuel.OFF:
		label("加入时填写房主 IP",90,134,12)
		label("UDP 端口",427,134,12,GOLD)
		label(NetDuel.note,55,263,13,MUTED,530)
	elif dp==NetDuel.WAITING:
		label("房间已创建   /   等待 P2",90,132,19,GOLD)
		label("将以下地址和端口发给同一网络的对手",90,153,13,MUTED)
		label(addresses[0]+"    ·    "+str(NetDuel.port),90,201,20,LIGHT,320,0)
		if addresses.size()>1: label("其他网卡    "+"   ".join(addresses.slice(1,4)),90,249,12,MUTED,450,0)
	else:
		label("双方就绪，正在载入…" if dp==NetDuel.LOADING else NetDuel.note,60,188,18,GOLD,520)

func _draw_lobby():
	var rp:=NetRoom.phase
	if rp==NetRoom.WAITING:
		label("房间已创建   /   等待对手",0,116,19,GOLD,640)
		label("房间号",0,152,12,MUTED,640)
		label(Protocol.code_text(NetRoom.code),0,202,36,GOLD,640)
		var hint:=NetRoom.lobby_title()+"  ·  输入房间号加入"
		if NetRoom.fixed_port(NetRoom.address):hint="手机网页互通  ·  主线和备线均可加入"
		elif _web_client():hint="让对手打开同一网址并进入大厅，输入房间号"
		label(hint,63,226,12,MUTED,515)
	elif rp==NetRoom.LOBBY:
		label(NetRoom.lobby_title(),90,112,13,LIGHT,458,0)
		label("在线 %d 人   ·   开放房间 %d" % [NetRoom.online_players,NetRoom.open_rooms],90,131,12,MUTED)
		label("房间码",90,211,13,GOLD)
		label("人机难度   /   %s    ·    可在主菜单调整" % GameInput.ai_level_name(),90,243,11,MUTED)
		label(NetRoom.note,55,270,12,MUTED,530)
	elif rp==NetRoom.CONNECTING:
		label("正在连接服务器…",60,168,18,GOLD,520)
		label(NetRoom.note,55,198,12,MUTED,530)
		label(NetRoom.connection_text(),55,228,11,MUTED,530)
	elif rp==NetRoom.LOADING:
		label("双方就绪，正在载入…",60,188,18,GOLD,520)
	else:
		var fixed:=NetRoom.fixed_port(route) if route_picker else 0
		if fixed:
			label("京东云  ·  手机网页互通",90,145,17,LIGHT)
			label(route,90,169,12,Print.CYAN,450,0)
		elif _web_client():
			label("网页版自动连接房间服务器",90,132,14)
			if _local_web:label("本机试玩请先在桌面包里启动「房间服-网页」，再点连接。",90,163,12,Print.GOLD,460,0)
		else:
			label("服务器地址",90,134,12)
			label("端口",427,134,12,GOLD)
			if _desktop_preview and not _touch_ui and sip.text=="127.0.0.1":label("本机试玩先启动「房间服-桌面」",90,186,10,Print.GOLD)
		label("主线、备线共用房间号" if fixed else "连接后可创建房间、匹配",338,207,12,Print.CYAN,217,0)
		label("连接慢时可切换线路" if fixed else "或使用六位房间号加入对战",338,224,11,MUTED,221,0)
		var note:=NetRoom.note
		var welcome:=note.begins_with("输入服务器") or note=="已断开服务器"
		if fixed and welcome:
			note="与网页玩家对战，请双方进入互通大厅"
		elif welcome and not fixed and not _web_client() and sip.text.strip_edges()==NetRoom.JD_HOST:
			note="只填 IP 会进入客户端大厅，与网页对战请选互通主线"
		label(note,55,263,13,MUTED,530)
