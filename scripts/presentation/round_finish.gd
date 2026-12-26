extends RefCounted
## Both effects follow the combat clock. They never delay a rematch or emit
## gameplay events and they remain still when the simulation is paused.
const Print=preload("res://scripts/presentation/manga.gd")
const Panels=preload("res://scripts/presentation/duel_panels.gd")
const INK=preload("res://assets/ui/duel/knockout.webp")
const EDGES=preload("res://assets/vfx/painted/closing_ink.png")

static func edge_ink(h):
	# Ink recedes into the corners during the existing knockdown. No
	# unscaled wall clock, no extra hit stop and no new input locks.
	var age:int=h.duel.ko_slow_clock
	if h.duel.pending_result=="" or age>37:return
	var t:=smoothstep(0.,35.,float(age))
	var stretch:=1.+.17*t
	var size:=Vector2(640,360)*stretch
	h.draw_texture_rect(EDGES,Rect2(Vector2(320,180)-size*.5,size),false,Color(1.,1.,1.,.93*(1.-t)))

static func dock(feet:Array,height:float,marked:bool)->Rect2:
	# Prefer the centre above the action. For an airborne finish, use the
	# widest free interval left after protecting both silhouettes.
	var top:=88. if marked else 72.
	var y:=top+37.
	var near:=minf(feet[0].y,feet[1].y)-height
	var gap:=Vector2(14.,626.)
	if near<y+54.:
		var used:Array[float]=[]
		for p in feet:
			if p.y>=y-51. and p.y-height<y+54.:used.append(p.x)
		used.sort()
		var low:=14.
		var best:=0.
		for stop in used+[699.]:
			if stop-73.-low>best:
				best=stop-73.-low
				gap=Vector2(low,stop-73.)
			low=stop+73.
	var mid:=(gap.x+gap.y)*.5
	var width:=minf(197.,gap.y-gap.x)
	var dimensions:=Vector2(width,width*.364)
	return Rect2(Vector2(roundf(mid),y)-dimensions*.5,dimensions)

static func mark(h):
	var age:int=h.duel.ko_slow_clock
	var quiet:bool=h.reduced or not GameInput.flash
	var r:Rect2=h.end_slot
	if not r.has_area():r=dock(h.projected,h.projected_height,h.round_mark!="")
	var middle:=r.get_center()
	var t:=1. if quiet else smoothstep(-1.,5.,float(age))
	if not quiet and age<12:
		var punch:=1.-smoothstep(0.,12.,age)
		var span:=r.size*Vector2(1.+.1*punch,1.-.18*punch)
		r=Rect2(middle-span*.5,span)
	if h.duel.pending_result=="DRAW":
		var w:=minf(r.size.x,132.)
		h.bar(middle.x-w*.5+6,middle.y-22,w,44,-12,Color(Print.INK,t))
		Print.text(h,"平 局",middle.x-w*.5,middle.y+11,27,Color(Print.GOLD,t),w,1,900)
		return
	h.draw_texture_rect(INK,r,false,Color(1,1,1,t))

static func plaque(h,winner:int,hue:Color,caption:String,tag:String,hint:String):
	h.draw_rect(Rect2(0,0,640,360),Color("080d218f"))
	var id:=Panels.slot(h.duel.players[winner]) if winner>=0 else -1
	var cx:=423 if id>=0 else 320
	var width:=574 if id>=0 else 355
	h.Paint.stamp(h,h.BANNERS,Vector2i(1,3),2,Rect2(320-width*.5,37,width,248))
	if id>=0:
		if Panels.art(id):
			var q:=PackedVector2Array([Vector2(97,91),Vector2(288,91),Vector2(258,232),Vector2(67,232)])
			Panels._paint(h,id,q,Vector2(178,160),192.,1.)
			h.draw_line(q[1],q[2],hue,2.,true)
			h.draw_line(q[1]+Vector2(5,0),q[2]+Vector2(5,0),Print.GOLD,1.,true)
		else:h._roster_card(id,79,92,195,139,hue)
	h.label(tag+"     ·     %02d:%02d"%[h.duel.tick/3600,h.duel.tick/60%60],cx-110,106,13,hue,220)
	h._brushed(caption,cx-124,142,248,30,Print.PAPER)
	h.bar(cx-113,152,226,1,-1,Color(Print.GOLD,.55))
	for column in 3:
		var x:=cx-62+61*column
		h.label(["最高连击","防御","完防"][column],x,171,11,Print.GOLD,60)
		var values:Array=[h.best,h.blocks,h.perfect][column]
		for side in 2:
			Print.text(h,str(values[side]),x,195+23*side,16,Print.PAPER,60,1,900)
	for side in 2:h.label(h._side_name(side),cx-113,194+23*side,13,h.COLORS[side],48)
	if hint!="":
		h.Paint.stamp(h,h.BANNERS,Vector2i(1,3),1,Rect2(123,268,394,57))
		h.label(hint,153,301,12,Print.PAPER,334)
