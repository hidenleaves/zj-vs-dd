extends Control
## Fixed arcade board. Both cursors use the same roster order.
const Print=preload("res://scripts/presentation/manga.gd")
const Card=preload("res://scripts/select/scroll_card.gd")
const Roster=preload("res://scripts/characters/roster.gd")
const ORDER=Roster.ORDER
const TILE_STEP:=mini(58,464/Roster.COUNT)
const TILE_WIDTH:=TILE_STEP-2
const PORTRAIT_CENTERS:={"zj":.49,"boxer":.51,"xuanling":.54,"naruto":.60,"yanqiu":.47,"qingya":.49}
const EMBLEM=preload("res://assets/ui/select_fx/versus.png")
const TINT=[Color("50fff1"),Color("ff856d")]
const GOLD=Color("ffcf80")
const DARK=Color("201735")
var scrolls:=[Card.new(),Card.new()]
var blank:=[false,false]
var hovering:=-1
var ui
var last_mode:=-1
var last_session:=-1
var last_rows:=[[],[]]
var cues:Array[AudioStreamPlayer]=[]

func attach(editor):
	ui=editor
	name="RelayStage"
	size=Vector2(640,360)
	mouse_filter=MOUSE_FILTER_IGNORE
	for i in 2:
		var player:=AudioStreamPlayer.new()
		player.bus=&"SFX"
		player.stream=preload("res://assets/audio/menu/confirm.wav")
		player.volume_db=-10
		add_child(player)
		cues.append(player)
		add_child(scrolls[i])
		scrolls[i].configure(i)

func sync():
	var team:bool=ui.team_mode
	visible=team
	var reset:bool=last_mode!=int(team) or last_session!=ui.state.session
	if reset:
		last_mode=int(team)
		last_session=ui.state.session
		hovering=-1
		blank=[false,false]
		ui.vs_mark.visible=not team
		ui._sky.modulate=Color.WHITE if team else Color(.62,.67,.80)
		ui._map_backdrop.modulate=Color.WHITE if team else Color(.66,.70,.82)
		ui.get_node("BackdropColorGrade").visible=not team
		ui.get_node("BottomReadabilityShade").modulate.a=.26 if team else 1.
		ui.get_node("SelectionKeys").visible=not team
		ui.get_node("SelectTitle").visible=not team
		ui.get_node("ModeInfo").visible=not team
		ui.mode_button.position=Vector2(275,36) if team else Vector2(281,267)
		ui.mode_button.size=Vector2(90,24) if team else Vector2(77,34)
		ui.fight_button.position=Vector2(204,192) if team else Vector2(168,307)
		ui.fight_button.compact(team)
		ui.map_button.position=Vector2(216,323) if team else Vector2(408,307)
		ui.map_button.compact(team)
	for i in 2:
		ui.hero_cards[i].visible=not team
		ui.cards[i].visible=not team
		ui._roster_rows[i].visible=not team
		var tag=ui.get_node("RosterTagP%d"%(i+1))
		tag.position=Vector2(6 if i==0 else 589,45) if team else Vector2(18,175) if i==0 else Vector2(564,221)
		tag.scale=Vector2.ONE*.77 if team else Vector2.ONE
		tag.visible=true
		if not team:
			scrolls[i].hide()
			continue
		var row:Array=ui.squads[i]
		if not reset and row.size()==last_rows[i].size()+1 and not ui.state.cpu[i]:
			blank[i]=true
			cues[i].play()
		elif row!=last_rows[i]:
			blank[i]=false
		if ui.locks[i] or ui._starting_fight:blank[i]=false
		last_rows[i]=row.duplicate()
		scrolls[i].visible=not blank[i]
		if not blank[i]:
			scrolls[i].preview(ui.selected(i),ui.HEADSHOTS[ui.selected(i)])
		for j in 5:
			var b=ui.draft_buttons[i][j]
			b.position=Vector2((54 if i==0 else 384)+68*j,36) if j<3 else Vector2(10 if i==0 else 559,266+(j-3)*30)
			b.size=Vector2(65,46) if j<3 else Vector2(71,27)
			b.queue_redraw()
	ui.get_node("SelectSubtitle").visible=not team or not ui._message.is_empty() or ui._seat()>=0
	ui.get_node("SelectSubtitle").position=Vector2(88,7) if team else Vector2(192,10)
	ui.get_node("SelectSubtitle").size.x=148 if team else 228
	sync_lineup(team)
	queue_redraw()

func reveal(i:int):
	blank[i]=false
	scrolls[i].show()
	queue_redraw()

func tile(j:int)->Rect2:
	return Rect2(floori((640-ORDER.size()*TILE_STEP)*.5)+j*TILE_STEP,267,TILE_WIDTH,55)

func hit(pos:Vector2)->int:
	for j in ORDER.size():
		if tile(j).has_point(pos):return ORDER[j]
	return -1

func pointer(event:InputEvent)->bool:
	if not visible or not event is InputEventMouse:return false
	var pos:Vector2=event.position
	if showdown:
		if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:return false
		var side:=int(pos.x>=320.)
		if phase[side]<1.:return false
		for j in 3:
			var size:=Vector2([105,89,76][j],[212,180,153][j])
			if Rect2(slot_center(side,j)-size*.5,size).has_point(pos):
				# Tap a reserve to promote it, or the starter to swap reserves.
				ui.shift_lineup(side,[0,-1,1][j])
				return true
		return false
	var id:=hit(pos)
	if id!=hovering:
		hovering=id
		queue_redraw()
	if not event is InputEventMouseButton or not event.pressed:return false
	for i in 2:
		if Rect2(6 if i==0 else 589,45,45,28).has_point(pos) and ui.editable(i):
			ui.pick_next(i)
			queue_redraw()
			return true
	if id<0 or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return false
	var side:int=ui._seat() if ui._seat()>=0 else 0 if ui.state.cpu[1] or event.button_index==MOUSE_BUTTON_LEFT else 1

	if ui.editable(side):ui.pick(side,id)
	return true

func plaque(r:Rect2,border:Color):
	draw_rect(r.grow(2),DARK)
	draw_rect(r,border)
	draw_rect(r.grow(-1.5),DARK)

func _draw():
	if not visible:return
	if showdown:
		draw_lineup()
		return
	draw_rect(Rect2(0,0,640,84),Color("22124644"))
	draw_rect(Rect2(0,258,640,102),Color("23103977"))
	Print.text(self,"角色选择",230,27,24,DARK,180,1,940)
	Print.text(self,"角色选择",230,25,24,Print.PAPER,180,1,940)
	draw_texture_rect(EMBLEM,Rect2(276,101,88,60),false)
	if ui._seat()<0 and not ui.state.cpu[1]:
		Print.text(self,"左键  P1",0,343,10,Print.PAPER,90,1,750)
		Print.text(self,"右键  P2",550,343,10,Print.PAPER,90,1,750)
	for j in ORDER.size():
		var id:int=ORDER[j]
		var r:=tile(j)
		var tex:Texture2D=ui.HEADSHOTS[id]
		var src:Rect2=ui._crop_region(tex,(TILE_WIDTH-4)/38.,Roster.HEADSHOT_ANCHORS[id])
		plaque(r,Color.WHITE if hovering==id else GOLD)
		draw_texture_rect_region(tex,Rect2(r.position+Vector2(2,2),Vector2(TILE_WIDTH-4,38)),src)
		Print.text(self,"机甲" if id==0 else ui.NAMES[id],r.position.x,r.end.y-4,11,Print.PAPER,TILE_WIDTH,1,840)
		for i in 2:
			if blank[i] or ui.selected(i)!=id:continue
			var edge:=r.grow(1-i*2)
			draw_rect(edge,TINT[i],false,2)
			var w:=TILE_WIDTH*.5
			var x:=r.position.x+i*w
			draw_rect(Rect2(x,249,w,16),DARK)
			draw_rect(Rect2(x+1,250,w-2,14),TINT[i])
			Print.text(self,"P%d"%(i+1),x,261,10,DARK,w,1,920)
			var mid:=x+w*.5
			draw_colored_polygon(PackedVector2Array([Vector2(mid-5,264),Vector2(mid+5,264),Vector2(mid,270)]),TINT[i])

var showdown:=false
var lineup_art:={}
const Stages=preload("res://scripts/select/selection_state.gd").Stages

func sync_lineup(team:bool):
	showdown=team and ui.lineup_ready()
	ui.map_button.visible=not showdown
	ui.mode_button.visible=not showdown and not ui.state.training
	if not team:return
	ui.fight_button.position=Vector2(204,298 if showdown else 192)
	for i in 2:
		ui.get_node("RosterTagP%d"%(i+1)).visible=not showdown
		if not showdown:continue
		scrolls[i].hide()
		for b in ui.draft_buttons[i]:b.hide()
		for id in ui.squads[i]:
			if not lineup_art.has(id):
				lineup_art[id]=ui.HEADSHOTS[id] if id==3 else load("res://assets/ui/select_fx/cards/"+Roster.IDS[id]+".webp")
	if showdown:ui.get_node("SelectSubtitle").visible=not ui._message.is_empty()

func label(s,x,y,w,px,col):
	Print.text(self,s,x+1,y+1,px,Color("100d1be0"),w,1,880)
	Print.text(self,s,x,y,px,col,w,1,880)
func portrait(i,r,zoom,right):
	var t=lineup_art[i]
	var flip=right!=(i in [0,1,6])
	var u:float=PORTRAIT_CENTERS.get(Roster.IDS[i],.5)
	var src_w=1./zoom
	var src_h=src_w*t.get_size().aspect()*r.size.y/r.size.x
	if src_h>1.:
		src_w/=src_h
		src_h=1.
	var sx=clamp(u-src_w*.5,0.,1.-src_w)
	var pts=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
	var uv=PackedVector2Array()
	for pt in pts:
		var xy=(pt-r.position)/r.size
		uv.append(Vector2(sx+(1-xy.x if flip else xy.x)*src_w,.0+xy.y*src_h))
	draw_polygon(pts,PackedColorArray([Color.WHITE]),uv,t)

func _concealed(team:int)->bool:
	var seat:int=ui._seat()
	return seat in [0,1] and seat!=team and ui.net.draft.hidden()

func draw_lineup():
	draw_rect(Rect2(0,0,640,360),Color("170d264f"))
	for k in 2:
		var col=Print.CYAN if k==0 else Print.CORAL
		var x=142 if k==0 else 498
		var hidden:=_concealed(k)
		var pad:=57 if hidden else 27
		for d in [-1,1]:
			draw_line(Vector2(x+d*pad,29),Vector2(x+d*65,29),Color(col,.7),1)
			draw_circle(Vector2(x+d*pad,29),2,col)
		if hidden:label("对方 · 顺序未揭晓",x-56,34,112,12,col)
		else:label("P"+str(k+1),x-24,35,48,17,col)
	if ui.state.has_ballot():
		label("异图各半" if ui.state.ballot(0)!=ui.state.ballot(1) else "同图直入",276,58,88,9,Print.PAPER)

	var order:=[0,5,1,4,2,3]
	for team in 2:
		if phase[team]<1.:
			var behind:=0 if shifts[team]>0 else 2
			var n:=2-behind if team==0 else 3+behind
			order.erase(n)
			order.push_front(n)
	for n in order:
		var left=n<3
		var j=2-n if left else n-3
		var i=ui.squads[0 if left else 1][j]

		var accent=TINT[0 if left else 1]
		var ink=Card.INK[0 if left else 1]
		var hidden:=_concealed(0 if left else 1)
		var lead:bool=j==0 and not hidden
		var w=81. if hidden else float([105,89,76][j])
		var h=181. if hidden else float([212,180,153][j])
		if hidden:draw_set_transform(Vector2(320+(-1 if left else 1)*(84+88*j),169))
		else:pose(0 if left else 1,j)
		var r=Rect2(-w/2,-h/2,w,h)
		draw_rect(Rect2(r.position+Vector2(1,4),r.size).grow(2),Color("050619b8"))
		draw_rect(r.grow(1),GOLD if lead else Color("ad956c"))
		draw_rect(r,ink)
		draw_texture_rect(Card.SILK,r.grow(-2),false,Color.WHITE if lead or hidden else Color("c4bdba"))
		portrait(i,r.grow(-2),1.25,not left)
		draw_rect(Rect2(-w/2+2,h/2-25,w-4,23),DARK)
		label("机甲" if i==0 else ui.NAMES[i],-w/2,h/2-9,w,15 if lead else 12,GOLD if lead else Print.PAPER)
		draw_line(Vector2(-w/2,h/2),Vector2(w/2,h/2),accent,2)
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect(EMBLEM,Rect2(280,133,80,60),false)
# Interpolate between slots. The returning card travels behind its teammates.
var slide_style:=0
var phase:=[1.0,1.0]
var shifts:=[0,0]
var slides:=[null,null]

func slide(team:int,shift:int):
	if slides[team] and slides[team].is_valid():slides[team].kill()
	shifts[team]=shift
	phase[team]=0.0
	slides[team]=create_tween()
	slides[team].tween_method(set_progress.bind(team),0.0,1.0,.32)

func set_progress(value:float,team:int):
	phase[team]=value
	queue_redraw()

func slot_center(team:int,j:int)->Vector2:
	return Vector2(320+(-1 if team==0 else 1)*[86,180,262][j],168+j*4)

func pose(team:int,j:int):
	var t:float=phase[team]
	var dest:=slot_center(team,j)
	# Zero denotes a reserve swap. Keep the starter still.
	var old:=posmod(j-shifts[team],3)
	if shifts[team]==0:
		if j==0:
			draw_set_transform(dest)
			return
		old=3-j
	var start:=slot_center(team,old)
	var wrap:bool=absi(j-old)==2 or (shifts[team]==0 and j==2)
	var p:=smoothstep(0.,1.,t)
	var wave:=sin(PI*p)
	var angle:=0.
	var scale_xy:=Vector2.ONE
	var center:=start.lerp(dest,p)
	var direction:=signf(dest.x-start.x)
	match slide_style:
		0:
			center.x+=(dest.x-start.x)*.045*sin(PI*smoothstep(.60,1.,t))
			center.y+=wave*(26 if wrap else -9)
			scale_xy*=1.+wave*(-.23 if wrap else .035)
		1:
			var fold:=smoothstep(.08,.49,t) if t<.5 else 1.-smoothstep(.51,.95,t)
			center=center.lerp(Vector2(148 if team==0 else 492,171),fold)
			center.y-=fold*13
			angle=fold*(lerpf(old,j,p)-1.)*.34
			scale_xy*=1.-.14*fold
		2:
			center.y+=wave*(38 if wrap else -14)
			scale_xy.x=1.-.91*wave
			angle=direction*.12*wave
		3:
			p=1.-pow(1.-t,3.)*cos(t*5.)
			center=start.lerp(dest,p)
			angle=direction*.155*sin(TAU*t)*(1.-t)
			scale_xy*=1.+sin(PI*t)*(-.24 if wrap else .065)
		4:
			p=smoothstep(.15,.85,t)
			center=start.lerp(dest,p)
			center.y+=sin(PI*t)*(52 if wrap else -19)
			angle=sin(PI*t)*direction*.20
			scale_xy*=1.-sin(PI*t)*(.32 if wrap else .04)
	var heights=[212.,180.,153.]
	scale_xy*=lerpf(heights[old],heights[j],p)/heights[j]
	draw_set_transform(center,angle,scale_xy)
