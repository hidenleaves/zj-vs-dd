extends Control

const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

const Stage=preload("res://scripts/presentation/skyline.gd")
const OnlineSelect=preload("res://scripts/menu/online_select.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
const GOLD=Color("25d9d4")
const LIGHT=Color("fff7e9")
const MUTED=Color("aab3c4")
const CORAL=Color("ff765f")
const PAPER=Color("fff7e9")
const INK=Color("171824")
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
var connect_btn:Button
var create_btn:Button
var quick_btn:Button
var cut_btn:Button
var code_in:LineEdit
var code_join:Button
var copy_btn:Button
var prev_key:=""
var copied:=0
var last_list:=0
var auto_tried:=false
var _stage:Node2D
func style(bg:Color,border:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(2)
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
	c.add_theme_font_size_override("font_size",13)
	c.add_theme_color_override("font_color",LIGHT)
	c.add_theme_color_override("font_hover_color",Color("171824"))
	c.add_theme_color_override("font_focus_color",LIGHT)
	c.add_theme_color_override("font_pressed_color",Color("171824"))
	c.add_theme_stylebox_override("normal",style(Color("202431"),Color(LIGHT,0.72)))
	c.add_theme_stylebox_override("hover",style(GOLD,Color("171824")))
	c.add_theme_stylebox_override("pressed",style(CORAL,Color("171824")))
	c.add_theme_stylebox_override("focus",focus_style(Color("8ffff8")))

func button(title:String,x:int,y:int,w:int,action:Callable)->Button:
	var b:=Button.new()
	b.text=title
	place(b,x,y,w,33)
	b.pressed.connect(action)
	return b

func _ready():
	_stage=Stage.new()
	_stage.z_index=-2
	add_child(_stage)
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
	sip.text=NetRoom.address
	sip.max_length=64
	place(sip,89,139,322,33)
	sport.text=str(NetRoom.port)
	sport.max_length=5
	place(sport,426,139,124,33)
	for field in [sip, sport]:
		field.text_submitted.connect(func(_value: String): _connect_server())
	connect_btn=button("连接服务器",89,193,223,_connect_server)
	create_btn=button("创建房间",89,142,160,_create)
	quick_btn=button("随机匹配",259,142,160,_quick)
	cut_btn=button("断开服务器",429,142,126,_disconnect)
	code_in=LineEdit.new()
	code_in.placeholder_text="6 位房间号"
	code_in.max_length=6
	place(code_in,160,196,150,33)
	code_in.text_submitted.connect(func(_value: String): _join_code())
	code_join=button("加入房间",320,196,160,_join_code)
	copy_btn=button("复制房间号",192,236,256,_copy_code)

	tab_lobby=button("大厅",89,84,80,_set_tab.bind("lobby"))
	tab_direct=button("直连",173,84,80,_set_tab.bind("direct"))
	back=button("返回",523,25,76,_back)
	_refresh()
	VersionClient.check_latest()
	if not auto_tried:
		auto_tried=true
		if not NetRoom.auto_connect():
			_refresh()

func _web_client()->bool:
	return OS.has_feature("web")

func _copy():
	DisplayServer.clipboard_set(addresses[0])
	copied=Time.get_ticks_msec()+1600

func _copy_code():
	DisplayServer.clipboard_set(Protocol.code_text(NetRoom.code))
	copied=Time.get_ticks_msec()+1600

func _enter(host:bool):
	if _web_client():
		return
	if NetRoom.phase!=NetRoom.OFF:
		NetRoom.stop("已切换到直连")
	NetDuel.open(host,ip.text.strip_edges(),port.text.to_int())
	_refresh()

func _connect_server():
	NetRoom.connect_server(sip.text.strip_edges(),sport.text.to_int())
	_refresh()

func _create():
	NetRoom.create_room()
	_refresh()

func _quick():
	NetRoom.quick_match()
	_refresh()

func _join_code():
	var n:=code_in.text.strip_edges()
	if not n.is_valid_int():
		NetRoom.note="请输入 6 位房间号"
		return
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
	if tab != which: MenuSounds.play(self, "tick")
	tab=which
	_refresh()

func _pick(i:int):
	if tab=="direct":
		if not NetDuel.votes[NetDuel.seat]:
			MenuSounds.pick_online(self, i)
			NetDuel.choose(i,false)
	else:
		if NetRoom.seat>=0 and not NetRoom.votes[NetRoom.seat]:
			MenuSounds.pick_online(self, i)
			NetRoom.choose(i,false)

func _toggle(id:int):
	if tab=="direct":
		if NetDuel.votes[NetDuel.seat]: MenuSounds.play(self, "back")
		else: MenuSounds.selection(self, "lock")
		NetDuel.choose(id,not NetDuel.votes[NetDuel.seat])
	elif NetRoom.seat>=0:
		if NetRoom.votes[NetRoom.seat]: MenuSounds.play(self, "back")
		else: MenuSounds.selection(self, "lock")
		NetRoom.choose(id,not NetRoom.votes[NetRoom.seat])

func _change_map(direction:int):
	if tab=="direct":
		if NetDuel.phase!=NetDuel.ROOM or NetDuel.seat!=0 or NetDuel.votes[0]: return
		var count:=GameInput.MAP_NAMES.size()
		MenuSounds.play(self, "turn")
		NetDuel.choose_map((NetDuel.map_id+direction+count)%count)
	else:
		if NetRoom.phase!=NetRoom.ROOM or NetRoom.seat!=0 or NetRoom.votes[0]: return
		var count:=GameInput.MAP_NAMES.size()
		MenuSounds.play(self, "turn")
		NetRoom.choose_map((NetRoom.map_id+direction+count)%count)

func _back():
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
	if event.pressed and not event.echo and event.keycode==KEY_ESCAPE: _back()

func _process(_dt):
	if NetRoom.phase==NetRoom.LOBBY and Time.get_ticks_msec()-last_list>2000:
		last_list=Time.get_ticks_msec()
		NetRoom.refresh_lobby()
	_refresh()

func _refresh():
	if _web_client() and tab=="direct": tab="lobby"
	if NetDuel.phase!=NetDuel.OFF: tab="direct"
	elif NetRoom.phase!=NetRoom.OFF: tab="lobby"
	var dp:=NetDuel.phase
	var rp:=NetRoom.phase
	var direct:=tab=="direct"
	var key:="%s:%d" % [tab,(dp if direct else rp)]
	# Hiding a Control cancels focus and any mouse press in progress.
	if key != prev_key:
		for c in [ip,port,home,join,share,sip,sport,connect_btn,create_btn,quick_btn,cut_btn,code_in,code_join,copy_btn]:
			c.visible=false


	tab_lobby.visible=dp==NetDuel.OFF and rp==NetRoom.OFF
	tab_direct.visible=tab_lobby.visible and not _web_client()
	tab_lobby.modulate=GOLD if tab=="lobby" else Color.WHITE
	tab_direct.modulate=GOLD if tab=="direct" else Color.WHITE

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
			if not _web_client():
				sip.visible=true
				sport.visible=true
		elif rp==NetRoom.CONNECTING:
			back.text="取消"
		elif rp==NetRoom.LOBBY:
			back.text="断开"
			for c in [create_btn,quick_btn,cut_btn,code_in,code_join]: c.visible=true
		elif rp==NetRoom.WAITING:
			back.text="离开房间"
			copy_btn.visible=true
			copy_btn.text="已复制" if copied>Time.get_ticks_msec() else "复制房间号"
		else:
			back.text="离开房间"

	back.visible=not _room_active()
	_stage.visible=back.visible
	if _room_active():
		if selector==null:
			selector=OnlineSelect.new()
			selector.lobby=self
			selector.net=NetDuel if direct else NetRoom
			add_child(selector)
			selector.fight_button.grab_focus()
		selector.sync_room()
		prev_key=key
		queue_redraw()
		return
	if selector!=null:
		remove_child(selector)
		selector.queue_free()
		selector=null
	if key!=prev_key:
		prev_key=key
		if direct:
			if dp==NetDuel.OFF: home.grab_focus()
			else: back.grab_focus()
		else:
			if rp==NetRoom.OFF: connect_btn.grab_focus()
			elif rp==NetRoom.LOBBY: create_btn.grab_focus()
			elif rp==NetRoom.WAITING: copy_btn.grab_focus()
			else: back.grab_focus()
	queue_redraw()

func _room_active()->bool:
	return (tab=="direct" and NetDuel.phase==NetDuel.ROOM) or (tab=="lobby" and NetRoom.phase in [NetRoom.ROOM,NetRoom.OVER])

func label(text:String,x:int,y:int,px:int,color:Color=LIGHT,w:int=-1,align:int=-1):
	var alignment:=align if align>=0 else (HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT)
	draw_string(ThemeDB.fallback_font,Vector2(x,y),text,alignment,w,px,color)

func _draw():
	if _room_active():
		return
	draw_rect(Rect2(0,0,640,360),Color("171824b8"))
	draw_colored_polygon(PackedVector2Array([Vector2(54,82),Vector2(591,77),Vector2(586,299),Vector2(47,294)]),Color(CORAL,0.92))
	draw_colored_polygon(PackedVector2Array([Vector2(49,77),Vector2(590,72),Vector2(585,294),Vector2(44,289)]),GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(49,77),Vector2(584,74),Vector2(580,290),Vector2(45,286)]),Color("171824fa"))
	draw_rect(Rect2(49,77,542,2),GOLD)
	draw_line(Vector2(19,18),Vector2(625,18),Color(LIGHT,0.28),1)
	draw_line(Vector2(19,343),Vector2(625,343),Color(GOLD,0.48),1)
	label("联网对战",48,52,26)
	if tab=="direct":
		label("01   /   DIRECT VS",185,50,12,GOLD)
		_draw_direct()
	else:
		label("02   /   SERVER LOBBY",185,50,12,GOLD)
		_draw_lobby()
	var version_color := MUTED
	match VersionClient.status_level:
		"ok": version_color=Color("78e7ac")
		"gold": version_color=GOLD
		"error": version_color=Color("ff8f86")
	label(VersionClient.status_text,0,310,10,version_color,640)
	label("双方使用各自的 P1 键位     /     Esc 返回或离开",0,330,13,LIGHT,640)

func _draw_direct():
	var dp:=NetDuel.phase
	if dp==NetDuel.OFF:
		label("加入时填写房主 IP",90,132,14)
		label("UDP 端口",427,132,14,GOLD)
		label(NetDuel.note,55,263,13,MUTED,530)
	elif dp==NetDuel.WAITING:
		label("房间已创建   /   等待 P2",90,132,19,GOLD)
		label("将以下地址和端口发给同一网络的对手",90,153,13,MUTED)
		label(addresses[0]+"    ·    "+str(NetDuel.port),90,201,20)
		if addresses.size()>1: label("其他网卡    "+"   ".join(addresses.slice(1,4)),90,249,12,MUTED)
	else:
		label("双方就绪，正在载入…" if dp==NetDuel.LOADING else NetDuel.note,60,188,18,GOLD,520)

func _draw_lobby():
	var rp:=NetRoom.phase
	if rp==NetRoom.WAITING:
		label("房间已创建   /   等待对手",0,116,19,GOLD,640)
		label("房间号",0,152,12,MUTED,640)
		label(Protocol.code_text(NetRoom.code),0,202,36,GOLD,640)
		label("让对手打开同一网址并进入大厅，输入房间号" if _web_client() else "服务器 %s    ·    让对手在大厅输入房间号"%NetRoom.address,0,226,12,MUTED,640)
	elif rp==NetRoom.LOBBY:
		label("网页版房间服务器" if _web_client() else "服务器  %s:%d" % [NetRoom.address,NetRoom.port],90,112,13)
		label("在线 %d 人   ·   开放房间 %d" % [NetRoom.online_players,NetRoom.open_rooms],90,131,12,MUTED)
		label("房间码",90,190,12,GOLD)
		label(NetRoom.note,55,258,12,MUTED,530)
	elif rp==NetRoom.CONNECTING:
		label("正在连接服务器…",60,168,18,GOLD,520)
		label(NetRoom.note,55,198,12,MUTED,530)
		label("WebSocket" if _web_client() else "UDP "+str(NetRoom.port),55,228,11,MUTED,530)
	elif rp==NetRoom.LOADING:
		label("双方就绪，正在载入…",60,188,18,GOLD,520)
	else:
		if _web_client():
			label("网页版自动连接房间服务器",90,132,14)
		else:
			label("服务器地址",90,132,14)
			label("端口",427,132,14,GOLD)
		label(NetRoom.note,55,263,13,MUTED,530)
