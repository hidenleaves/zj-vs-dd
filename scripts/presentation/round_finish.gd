extends RefCounted
## Both effects follow the combat clock. They never delay a rematch or emit
## gameplay events and they remain still when the simulation is paused.
const Print=preload("res://scripts/presentation/manga.gd")
const Panels=preload("res://scripts/presentation/duel_panels.gd")
const INK=preload("res://assets/ui/duel/knockout.webp")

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
	if not quiet and age<26:
		var fade:=t*(1.-smoothstep(5.,26.,age))
		var d:=Vector2(1.,-.097)
		for i in 2:
			var s:=1.-2.*i
			for j in 4:
				var lead:=middle+Vector2(0,11.*j-16.)+d*s*(r.size.x*(.16+.07*j)+age*1.25)
				var length:=(24.+fposmod(13*j,41.))*fade
				h.draw_line(lead,lead+d*s*length,Color(Print.GOLD if j==1 else Print.PAPER,fade*.73),2. if j==1 else 1.)
	if h.duel.pending_result=="DRAW":
		var w:=minf(r.size.x,132.)
		h.bar(middle.x-w*.5+6,middle.y-22,w,44,-12,Color(Print.INK,t))
		Print.text(h,"平 局",middle.x-w*.5,middle.y+11,27,Color(Print.GOLD,t),w,1,900)
		return
	h.draw_texture_rect(INK,r,false,Color(1,1,1,t))

static func plaque(h,winner:int,hue:Color,caption:String,tag:String,hint:String):
	h.draw_rect(Rect2(0,0,640,360),Color("080d218f"))
	var id:=Panels.slot(h.duel.players[winner]) if winner>=0 else -1
	var portrait:=id>=0 and Panels.TEX[id]!=null
	var cx:=409. if portrait else 320.
	var w:=458. if portrait else 372.
	var left:=320.-w*.5+16.
	h.bar(left+4,83,w,142,-32,hue)
	h.bar(left,77,w,142,-32,Print.INK)
	h.bar(left-8,77,4,142,-32,hue)
	h.bar(left+w+11,125,2,96,-22,Color(hue,.55))
	Print.tone(h,Vector2(left+w-53,88),6,7,Color(hue,.22),5)
	if portrait:
		var q:=PackedVector2Array([Vector2(left+3,80),Vector2(left+180,80),
			Vector2(left+149,216),Vector2(left-28,216)])
		h.draw_colored_polygon(q,Color(hue,.33))
		Print.tone(h,Vector2(left+7,128),21,12,Color(hue,.24),6)
		Panels._paint(h,id,q,Vector2(left+81,143),196. if id in [2,4,5,6] else 179.,1.)
		h.draw_line(q[1],q[2],hue,3.)
		h.draw_line(q[1]+Vector2(5,0),q[2]+Vector2(5,0),Print.PAPER,1.)
	else:
		Print.tone(h,Vector2(left+12,93),7,9,Color(hue,.20),5)
	h.bar(cx-65,66,140,27,-9,hue)
	h.label(tag,cx-70,85,13,Print.INK,140)
	h.label(caption,cx-120,134,31,Print.PAPER,240)
	h.label("用时  %d:%02d   /   最高连击  %d  ·  %d"%[h.duel.tick/3600,h.duel.tick/60%60,h.best[0],h.best[1]],cx-126,161,11,Print.DIM,244)
	h.bar(cx-110,174,210,1,-1,Color(hue,.6))
	h.label(hint,cx-132,199,12,hue,242)
