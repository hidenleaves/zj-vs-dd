extends Control
## Independent illustrated pages overlay the scene only between rounds.
signal decision(id:String)
const Print=preload("res://scripts/presentation/manga.gd")
const Route=preload("res://scripts/challenge/route.gd")
const SKY=preload("res://assets/ui/duel/summit.webp")
const MEDAL=preload("res://assets/ui/duel/trophy.webp")
const PORTRAITS={
	0:preload("res://assets/ui/headshots/zj.png"),
	1:preload("res://assets/ui/headshots/boxer.png"),
	2:preload("res://assets/ui/headshots/xuanling.png"),
	4:preload("res://assets/ui/headshots/yanqiu.png"),
	5:preload("res://assets/ui/headshots/xuanyi.png"),
	6:preload("res://assets/ui/headshots/qingya.png"),
}
const INK=Print.INK
const PAPER=Print.PAPER
const GOLD=Print.GOLD
const CYAN=Print.CYAN
const CORAL=Print.CORAL
const DIM=Print.DIM
var host
var route
var state:="choose"
var buttons:Dictionary={}
var primary:=""
var secondary:=""
var clock:=0.
var flip:=0.
var previous_best:Dictionary={}

func _ready():
	size=Vector2(640,360)
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_STOP
	route=host.route

func _action(id:String,title:String,x:int,y:int,w:int,h:int,normal:=Print.NAVY,focus:=CYAN,px:=13):
	var btn:=Button.new()
	btn.name=id
	btn.text=title
	btn.accessibility_name=title if id not in ["prev","next"] else "上一个角色" if id=="prev" else "下一个角色"
	btn.position=Vector2(x,y)
	btn.size=Vector2(w,h)
	Print.button(btn,normal,focus,px)
	btn.focus_mode=FOCUS_ALL if id in [primary,secondary] else FOCUS_NONE
	btn.pressed.connect(_act.bind(id))
	add_child(btn)
	buttons[id]=btn

func _act(id:String):
	if visible and not host.loading:decision.emit(id)

func render_page(page:String):
	state=page
	clock=0.
	for b in buttons.values():
		b.hide()
		b.queue_free()
	buttons.clear()
	primary=""
	secondary=""
	if page in ["fight","finish"]:return
	show()
	match page:
		"choose":
			primary="play"
			previous_best=host.best()
			_action("prev","‹",15,114,27,43,INK,CYAN,24)
			_action("next","›",270,114,27,43,INK,CYAN,24)
			_action("easy","踏云   ·   常规",330,183,128,29,GOLD if route.difficulty==0 else INK,CYAN,12)
			_action("hard","登峰   ·   极限",470,183,128,29,CORAL if route.difficulty==1 else INK,CYAN,12)
			_action("back","返回",27,309,70,34)
			_action("play","开始连战    ›",438,306,175,40,CORAL,CYAN,17)
		"rest":
			primary="heal" if route.hp<100 else "charge"
			secondary="charge" if primary=="heal" else "heal"
			_action("heal","调息    /    %d 血  ·  50 气"%mini(100,route.hp+Route.SUPPLY),28,307,220,37)
			_action("charge","蓄势    /    %d 血  ·  100 气"%route.hp,260,307,220,37)
			_action("back","结束挑战",494,307,119,37,Print.NAVY,CORAL)
		"lost","end","clear":
			primary="retry" if page=="lost" else "again"
			secondary="back"
			_action(primary,"重试本境    /    满血" if page=="lost" else "重选角色",158,307,158,37)
			_action("back","结束挑战" if page=="lost" else "返回主菜单",328,307,155,37,Print.NAVY,CORAL)
		"retry","empty","leave","stop":
			primary="back"
			secondary=page if page=="retry" else "leave" if page!="empty" else ""
			if page=="empty":_action("back","继续对局",244,214,152,35)
			else:
				_action("back","取消",165,214,147,35)
				_action(secondary,"确认重试" if page=="retry" else "确认结束",328,214,147,35,Print.NAVY,CORAL)
	if buttons.has(primary):buttons[primary].grab_focus()
	queue_redraw()

func change_hero():
	flip=0.16
	previous_best=host.best()
	queue_redraw()

func _process(dt:float):
	if not visible:return
	clock+=dt
	flip=maxf(0,flip-dt)
	if GameInput.flash or clock<.6:queue_redraw()

func _input(event:InputEvent):
	if not visible or host.loading:return
	var code:Key=KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:code=event.keycode
	elif event is InputEventJoypadButton and event.pressed:
		code={JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
			JOY_BUTTON_LEFT_SHOULDER:KEY_A,JOY_BUTTON_RIGHT_SHOULDER:KEY_D,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_Y:KEY_TAB,
			JOY_BUTTON_BACK:KEY_ESCAPE,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_START:KEY_ENTER}.get(event.button_index,KEY_NONE)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		code=KEY_LEFT if event.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_RIGHT
	if code==KEY_NONE:return
	var action:=""
	if code==KEY_ESCAPE:action="back"
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
		if state=="choose":action="prev" if code in [KEY_LEFT,KEY_A] else "next"
		elif buttons.has(secondary):
			var new_key:String=primary if buttons[secondary].has_focus() else secondary
			buttons[new_key].grab_focus()
		else:return
	elif state=="choose" and code in [KEY_UP,KEY_DOWN,KEY_TAB,KEY_W,KEY_S]:action="style"
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		action=secondary if buttons.has(secondary) and buttons[secondary].has_focus() else primary
	elif state=="lost" and code==KEY_R:action="retry"
	else:return
	get_viewport().set_input_as_handled()
	if action!="":_act(action)

func _text(s:String,x:float,y:float,px:int,col:Color=PAPER,width:float=-1,align:int=0):
	var weight:=880 if px>18 else 750 if px>11 else 620
	Print.text(self,s,x,y,px,col,width,align,weight)

func _print_title(s:String,x:float,y:float,px:int,col:Color=PAPER):
	_text(s,x+3,y+3,px,INK)
	_text(s,x+1,y+2,px,Color("624056"))
	_text(s,x,y,px,col)

func _draw():
	if not is_instance_valid(host) or not visible:return
	if state in ["retry","empty","leave","stop"]:
		if state=="stop":
			draw_texture_rect(SKY,Rect2(0,0,640,360),false)
			_rest()
			_route_strip()
		_dialog()
		return
	if state in ["fight","finish"]:return
	draw_texture_rect(SKY,Rect2(0,0,640,360),false)
	if GameInput.flash:_wind()
	if state=="choose":_lobby()
	elif state=="clear":_clear()
	else:_rest()
	_route_strip()
	if state=="choose":
		_text("A / D  换人     ↑ / ↓  难度     回车  开战",115,331,12,PAPER,305,1)
	if host.notice!="" or host.records.message!="":
		Print.skew(self,130,251,390,32,INK,-10,CORAL)
		_text(host.notice if host.notice!="" else host.records.message,128,272,12,CORAL,384,1)

func _wind():
	for i in 15:
		var t:=clock*(13+i%6)+i*291.43
		var pt:=Vector2(fposmod(t,700.)-28,12+fposmod(i*46+clock*8.4,186)+sin(t*.068)*5)
		var scale_px:=1.6+i%3*.85
		var hand:=Vector2(scale_px,scale_px*.4).rotated(sin(t*.07))
		var k:Color=[Color("fa5147ee"),Color("fff9c4cb"),Color("ffb33abe")][i%3]
		draw_colored_polygon(PackedVector2Array([pt+hand*1.3,pt+hand.orthogonal()*.45,pt-hand,pt-hand.orthogonal()*.26]),k)
	if state=="clear":
		for i in 22:
			var n:=Vector2.from_angle(TAU*i/22.+clock*.04)
			var t:=fposmod(clock*.46+i*.23,1.)
			var pos:=Vector2(141,116)+n*(60+93*t)
			draw_line(pos,pos+n*8,Color(GOLD,(1-t)*.7),1.5,true)

func _portrait(slot:int,x:float,y:float,w:float,h:float,dx:float,border:Color,fade:=1.,mirrored:=false):
	var tex:Texture2D=PORTRAITS[slot]
	var points:=PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w+dx,y+h),Vector2(x+dx,y+h)])
	draw_colored_polygon(points,Color("102339"))
	var size_px:=tex.get_size()
	var span:=Vector2(w,h)/maxf(w/size_px.x,h/size_px.y)
	var anchors:Dictionary={0:Vector2(.5,.35),1:Vector2(.55,.22),2:Vector2(.65,.35),4:Vector2(.52,.3),5:Vector2(.48,.01),6:Vector2(.51,.03)}
	var src:Vector2=(size_px-span)*anchors[slot]
	var uvs:=PackedVector2Array()
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		if mirrored!=(slot==0):uv.x=1.-uv.x
		uvs.append((src+uv*span)/size_px)
	draw_colored_polygon(points,Color(1,1,1,fade),uvs,tex)
	points.append(points[0])
	draw_polyline(points,border,1.5 if w>100 else 1.,true)

func _lobby():
	Print.skew(self,0,0,313,219,Color("0e162ede"),-39)
	Print.skew(self,311,0,5,209,CORAL,-34)
	Print.skew(self,320,0,2,168,PAPER,-28)
	Print.tone(self,Vector2(235,7),13,9,Color(CYAN,.18))
	Print.skew(self,12,15,50,31,CORAL,-5)
	_text("挑战",9,36,15,INK,50,1)
	_print_title("六境连战",75,45,32)
	var slip:=roundi(15*flip/.16) if GameInput.flash else 0
	_portrait(route.hero(),47-slip,58,224,128,-11,CYAN,1.-flip)
	Print.skew(self,30,172,243,37,PAPER,-8)
	_text(Route.fighter(route.hero()),29,198,20,INK,97,1)
	_text(Route.TRAITS[route.hero()],126,196,11,INK,137,1)
	Print.skew(self,322,112,306,104,Color("0e172aed"),-18,COLOR_EDGE)
	Print.skew(self,319,112,7,104,Print.CYAN,-18)
	_text("胜后选回血或下场满气    /    共 2 次重试",338,137,13,PAPER,274)
	_text("首战  "+Route.fighter(route.opponent())+"    ›    终战  青崖剑使",335,157,12,Print.CYAN,276)
	_text("简单至专家" if route.difficulty==0 else "普通至地狱",331,175,11,GOLD,122)
	var line:="尚无纪录" if previous_best.is_empty() else "最佳 %d 境    %s"%[previous_best.wins,Route.time_text(previous_best.ticks)]
	_text(line,443,175,11,GOLD,158,2)

const COLOR_EDGE=Color("61737d")

func _route_strip():
	draw_rect(Rect2(0,222,640,138),Color("0a1327f9"))
	draw_rect(Rect2(0,222,640,2),Color("061124"))
	for i in Route.RIVALS.size():
		var slot:int=Route.RIVALS[i]
		var here:bool=i==route.wins
		var past:bool=i<route.wins
		var hue:Color=CYAN if past else GOLD if here else Color("7892a8")
		var x:=21+i*102
		Print.skew(self,x,222,98,4,hue,-2)
		_portrait(slot,x+3,230,91,39,-6,hue,.5 if past else 1.)
		Print.skew(self,x+1,230,20,16,hue,-3)
		_text("%02d"%(i+1),x,242,9,INK,19,1)
		if past:
			Print.skew(self,x+23,244,50,18,CYAN,-4)
			_text("已胜",x+20,257,11,INK,49,1)
		else:
			Print.skew(self,x+28,254,67,16,Color("081424ea"),-3)
			_text(Route.fighter(slot),x+24,266,10,PAPER,70,1)
		_text(GameInput.map_name(i),x-7,288,12,hue if here or past else DIM,99,1)
	draw_line(Vector2(14,298),Vector2(620,298),Color("415875"),1)

func _rest():
	var won:=state in ["rest","stop"]
	var next_rival:int=route.opponent()
	var accent:=CYAN if won else CORAL
	var index:int=route.wins+1
	Print.skew(self,0,0,322,222,Color("0b182cf5"),-34)
	Print.skew(self,319,0,6,222,accent,-34)
	Print.skew(self,22,15,195,24,accent,-5)
	_text("六境连战   /   "+Route.STYLES[route.difficulty]+"   /   "+Route.fighter(route.hero()),19,32,12,INK,194,1)
	var title:="第 %d 境告捷"%route.wins if won else "再试一次" if state=="lost" else "挑战结束"
	_print_title(title,18,82,30)
	_text("已胜  %d  /  6     剩余重试  %d 次"%[route.wins,route.retries],22,108,13,accent,243)
	_text("用时  %s    最高连击  %d"%[Route.time_text(route.ticks),route.best_chain],22,132,12,PAPER,242)
	draw_line(Vector2(21,143),Vector2(256,143),COLOR_EDGE,1)
	if won:
		_text("剩余血量   %d    /    100"%route.hp,22,166,13,GOLD,241)
		_text("调息恢复 35 血，蓄势保留当前血量。",22,188,12,PAPER,258)
		_text("选择一项补给后进入下一境",22,207,11,DIM,251)
	elif state=="lost":
		_text("本境落败" if route.last.result!="DRAW" else "本境平局",22,167,14,GOLD)
		_text("消耗 1 次重试，恢复 100 血、50 气。",22,191,12,PAPER,250)
	else:
		_text("本轮最佳已更新" if route.has_record else "下次可以换个角色再试。",22,175,13,GOLD,238)
		_text("胜场纪录按角色与难度区分",22,198,11,DIM,240)
	if state!="end":
		Print.skew(self,335,108,296,99,Color("0b162ef1"),-15,PAPER)
		_portrait(next_rival,337,111,123,82,-12,accent)
		_text("第 %02d 境   /   %s"%[index,GameInput.ai_level_name(route.level())],468,134,12,accent,137)
		_text(Route.fighter(next_rival),465,158,18,PAPER,141)
		_text(GameInput.map_name(route.wins),462,179,12,GOLD,141)
		Print.skew(self,320,189,301,26,INK,-5)
		_text(Route.ADVICE[next_rival],326,207,11,PAPER,280,1)
	else:
		_portrait(route.hero(),336,91,254,119,-10,CORAL)

func _clear():
	draw_rect(Rect2(0,0,640,222),Color("0b1b3670"))
	Print.skew(self,267,18,348,188,Color("0b162ef2"),-32,GOLD)
	Print.tone(self,Vector2(544,34),10,11,Color(GOLD,.19))
	if GameInput.flash:_wind_reward()
	var h:=211.0+12.0*exp(-clock*11.)*sin(clock*22.) if GameInput.flash else 211.
	draw_texture_rect(MEDAL,Rect2(139-h*.5,111-h*.5,h,h),false)
	_text("六 境 全 胜   /   "+Route.STYLES[route.difficulty],285,50,14,CYAN,260,1)
	_print_title("登顶镇灵塔",320,97,35,GOLD)
	_text(Route.fighter(route.hero())+"    ·    "+("个人新纪录" if route.has_record else "挑战完成"),267,125,14,PAPER,299,1)
	_text("用时  %s     最高连击  %d"%[Route.time_text(route.ticks),route.best_chain],254,153,13,PAPER,320,1)
	_text("剩余血量  %d   /   重试 %d 次"%( [route.hp,Route.MAX_RETRIES-route.retries] ),252,180,12,GOLD,312,1)

func _wind_reward():
	for i in 24:
		var v:=Vector2.from_angle(TAU*i/24)
		var k:=fposmod(clock*.8+i*.136,1.)
		var c:=Vector2(139,111)+v*(68.+60*k)
		draw_line(c,c+v*13,Color(GOLD,(1.-k)*.86),1.5,true)

func _dialog():
	draw_rect(Rect2(0,0,640,360),Color("071020b0"))
	Print.skew(self,156,101,358,177,CORAL,-20)
	Print.skew(self,152,96,358,176,INK,-20,PAPER)
	var retry:=state in ["retry","empty"]
	var title:="重试次数已用完" if state=="empty" else "重试当前一境？" if retry else "结束本轮挑战？"
	_text(title,136,146,21,PAPER,368,1)
	var line:="可以继续本场战斗。" if state=="empty" else "将消耗 1 次重试，恢复 100 血、50 气。" if retry else "已获胜场保留在个人纪录中，本轮进度结束。"
	_text(line,155,178,12,GOLD,330,1)
	_text(host.notice if host.notice!="" else "剩余重试  %d 次"%route.retries,157,198,11,Print.DIM,326,1)
