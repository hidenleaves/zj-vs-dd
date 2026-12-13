extends Control

const Stage=preload("res://scripts/presentation/skyline.gd")
const HUD=preload("res://scripts/presentation/duel_hud.gd")
const GOLD=Color("ffda91")
const LIGHT=Color("f5eee6")
const MUTED=Color("adbed2")
var ip:=LineEdit.new()
var port:=LineEdit.new()
var home:Button
var join:Button
var back:Button
var share:Button
var lock:Button
var cards:Array[Button]=[]
var addresses:=PackedStringArray()
var prev:=-1
var copied:=0

func style(bg:Color,border:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	return s

func place(c:Control,x:int,y:int,w:int,h:int):
	add_child(c)
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	c.add_theme_font_size_override("font_size",13)
	c.add_theme_color_override("font_color",LIGHT)
	c.add_theme_stylebox_override("normal",style(Color("161d32"),Color("45526d")))
	c.add_theme_stylebox_override("hover",style(Color("273553"),GOLD))
	c.add_theme_stylebox_override("focus",style(Color("00000000"),GOLD))

func button(title:String,x:int,y:int,w:int,action:Callable)->Button:
	var b:=Button.new()
	b.text=title
	place(b,x,y,w,33)
	b.pressed.connect(action)
	return b

func _ready():
	var stage:=Stage.new()
	stage.z_index=-2
	add_child(stage)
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
	back=button("返回",523,25,76,_back)
	share=button("复制 IP",430,177,110,_copy)
	for i in 3:
		cards.append(button(NetDuel.NAMES[i],110+142*i,186,136,_pick.bind(i)))
	lock=button("准备",192,242,256,_toggle)
	_refresh()

func _copy():
	DisplayServer.clipboard_set(addresses[0])
	copied=Time.get_ticks_msec()+1600

func _enter(host:bool):
	NetDuel.open(host,ip.text.strip_edges(),port.text.to_int())
	_refresh()

func _pick(i:int):
	if not NetDuel.votes[NetDuel.seat]: NetDuel.choose(i,false)

func _toggle():
	NetDuel.choose(NetDuel.choices[NetDuel.seat],not NetDuel.votes[NetDuel.seat])

func _back():
	if NetDuel.phase==NetDuel.OFF: get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else: NetDuel.leave()
	_refresh()

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.keycode==KEY_ESCAPE: _back()

func _process(_dt):
	_refresh()

func _refresh():
	var phase:=NetDuel.phase
	var idle:=phase==NetDuel.OFF
	var room:=phase==NetDuel.ROOM
	for c in [ip,port,home,join]: c.visible=idle
	back.text="返回" if idle else "离开"
	share.visible=phase==NetDuel.WAITING
	share.text="已复制" if copied>Time.get_ticks_msec() else "复制 IP"
	lock.visible=room
	var ready_now:bool=NetDuel.votes[NetDuel.seat]
	lock.text="取消准备" if ready_now else "确认角色   /   准备"
	for i in 3:
		cards[i].visible=room
		cards[i].disabled=ready_now
		cards[i].modulate=GOLD if NetDuel.choices[NetDuel.seat]==i else Color.WHITE
	if phase!=prev:
		prev=phase
		if idle: home.grab_focus()
		elif room: lock.grab_focus()
		else: back.grab_focus()
	queue_redraw()

func label(text:String,x:int,y:int,px:int,color:Color=LIGHT,w:int=-1):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,px,color)

func _draw():
	draw_rect(Rect2(0,0,640,360),Color("090e20b0"))
	draw_rect(Rect2(49,77,542,217),Color("0e1529f5"))
	draw_rect(Rect2(49,77,542,2),GOLD)
	label("联网对战",48,52,26)
	label("01   /   DIRECT VS",185,50,12,GOLD)
	var phase:=NetDuel.phase
	if phase==NetDuel.ROOM:
		for i in 2:
			var x:=76+253*i
			var hue:Color=HUD.COLORS[i]
			draw_rect(Rect2(x,95,231,73),Color("212942"))
			draw_rect(Rect2(x,95,3,73),hue)
			var id:int=NetDuel.choices[i]
			if id==0:
				draw_texture_rect_region(HUD.HERO_PORTRAITS[i],Rect2(x+10,102,62,59),Rect2(130 if i==0 else 114,31,76,72))
			else:
				draw_texture_rect_region(HUD.BOT,Rect2(x+10,102,62,59),Rect2(397,195,32,31),HUD.COLORS[id-1])
			label("P%d   %s"%[i+1,"我方" if NetDuel.seat==i else "对手"],x+82,120,13,hue)
			label(NetDuel.NAMES[id],x+82,150,19)
			label("已准备" if NetDuel.votes[i] else "选角中",x+166,145,12,GOLD if NetDuel.votes[i] else MUTED)
		label("%d ms"%NetDuel.latency,442,47,12,HUD.COLORS[0])
	elif phase==NetDuel.OFF:
		label("加入时填写房主 IP",90,126,14)
		label("UDP 端口",427,126,14,GOLD)
		label(NetDuel.note,55,263,13,MUTED,530)
	elif phase==NetDuel.WAITING:
		label("房间已创建   /   等待 P2",90,126,19,GOLD)
		label("将以下地址和端口发给同一网络的对手",90,153,13,MUTED)
		label(addresses[0]+"    ·    "+str(NetDuel.port),90,201,20)
		if addresses.size()>1: label("其他网卡    "+"   ".join(addresses.slice(1,4)),90,249,12,MUTED)
	else:
		label("双方就绪，正在载入…" if phase==NetDuel.LOADING else NetDuel.note,60,188,18,GOLD,520)
	label("双方使用各自的 P1 键位     /     Esc 返回或离开",0,330,13,LIGHT,640)
