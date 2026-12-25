extends RefCounted
## The illustrated roster portraits also appear at HUD size and during
## casts. Their focus and orientation are chosen in the original image space.
const Roster=preload("res://scripts/characters/roster.gd")
const Print=preload("res://scripts/presentation/manga.gd")
const TEX=[
	preload("res://assets/ui/headshots/zj.png"),preload("res://assets/ui/headshots/boxer.png"),
	preload("res://assets/ui/headshots/xuanling.png"),null,preload("res://assets/ui/headshots/yanqiu.png"),
	preload("res://assets/ui/headshots/xuanyi.png"),preload("res://assets/ui/headshots/qingya.png"),
	preload("res://assets/ui/headshots/yanchi.png")]
const CROP=[Vector2(.43,.5),Vector2(.60,.5),Vector2(.645,.5),Vector2.ZERO,
		Vector2(.61,.48),Vector2(.58,.47),Vector2(.63,.48),Vector2(.70,.43)]
const SCALE=[.91,.91,.90,0.,.88,.89,.89,.90]
const TITLES=preload("res://scripts/presentation/move_labels.gd").ULTIMATES

static func slot(p)->int:return Roster.slot_for(p.kind,p.spirit)

# Four corners, clockwise from top left. Clip directly in UV space, keeping
# aspect ratio and the local eyebrow/weapon detail.
static func _paint(h,id:int,quad:PackedVector2Array,center:Vector2,height:float,alpha:float):
	var tex:Texture2D=TEX[id]
	if tex==null:return
	var uv:=PackedVector2Array()
	var size:=Vector2(height*tex.get_width()/tex.get_height(),height)
	var focus:Vector2=CROP[id]
	if id==0:size.x*=-1.
	for corner in quad:uv.append(focus+(corner-center)/size)
	h.draw_polygon(quad,PackedColorArray([Color(1,1,1,alpha)]),uv,tex)

static func badge(h,id:int):
	var shape:=PackedVector2Array([Vector2(19,17),Vector2(57,17),Vector2(49,51),Vector2(11,51)])
	_paint(h,id,shape,Vector2(34,34),34./SCALE[id],1.)

static func strip_rect(h,side:int)->Rect2:
	var ticks:int=h.portrait_ticks[side]
	var below:bool=h.portrait_bottom[side]
	var joint:bool=h.portrait_compact[side] or below
	var right:bool=h.portrait_right[side]
	var height:=68. if joint else 98.
	var w:=184. if joint else 232.
	var y:=208. if below else 81. if joint else 91.
	var drift:=0. if h.reduced else 51.*smoothstep(27,36,ticks)
	return Rect2(640.+drift-w if right else -drift,y,w,height)

static func obscures_tag(h,at:Vector2)->bool:
	var badge_rect:=Rect2(at-Vector2(17,1),Vector2(34,18))
	for side in 2:
		if h.portrait_ticks[side]<=0:continue
		var id:=slot(h.duel.players[side])
		if id<0 or TEX[id]==null:continue
		var cut:=strip_rect(h,side)
		if badge_rect.intersects(cut.grow_individual(5,8,5,18)):return true
	return false

static func strip(h,side:int):
	var ticks:int=h.portrait_ticks[side]
	var id:=slot(h.duel.players[side])
	if ticks<1 or id<0 or TEX[id]==null:return
	var hue:Color=h.COLORS[side]
	var right:bool=h.portrait_right[side]
	var rect:=strip_rect(h,side)
	var height:=rect.size.y
	var w:=rect.size.x
	var y:=rect.position.y
	var a:=smoothstep(0,7,ticks)*smoothstep(0,5,37-ticks)
	var clear:float=h.panel_clearance(int(right),w,height+y+18.,y-7.)
	a*=lerpf(.12,1.,clear)
	var here:=Vector2(rect.end.x if right else rect.position.x,y)
	# All the art looks into the arena, following the active player's accent.
	h.draw_set_transform(here,0,Vector2(-1 if right else 1,1))
	var q:=PackedVector2Array([Vector2(0,6),Vector2(w,-7),Vector2(w-27,height-9),Vector2(0,height)])
	h.draw_colored_polygon(q,Color(Print.INK,a*.94))
	for j in range(7):
		var xx:=25.*j
		h.bar(xx,6.-xx*.05,10.,height-14,-27,Color(hue,.095*a))
	var cy:=height*.46
	var art_h:=height*(1.93 if id in [1,2,5,6] else 1.72)
	var anchor:=Vector2(w*.49,cy)
	_paint(h,id,q,anchor,art_h,a)
	h.draw_line(q[0],q[1],Color(hue,a),2.)
	h.draw_line(q[1],q[2],Color(hue,a),3.)
	h.draw_line(q[2],q[3],Color(Print.PAPER,a),2.)
	h.draw_line(q[1]+Vector2(6,1),q[2]+Vector2(6,1),Color(hue,.72*a),1.)
	h.bar(0,height-9,w-33,24,-8,Color(Print.INK,a))
	h.bar(0,height-9,47,24,-7,Color(hue,a))
	h.bar(0,height+15,w-41,2,-1,Color(hue,a))
	h.draw_set_transform(Vector2.ZERO)
	var left:=here.x-(w-33) if right else here.x
	Print.text(h,"奥义",here.x-46 if right else here.x,y+height+8,12,Color(Print.INK,a),43,1,830)
	Print.text(h,TITLES[id],left+(2 if right else 45),y+height+9,16,Color(Print.PAPER,a),int(w)-84,1,880)
