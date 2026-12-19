extends RefCounted
## Local space faces right, with (0,0) at the feet. Only simulation age drives motion.

# A curved brush with a thin leading edge and a tapered tail.
static func brush(c: CanvasItem, a: Vector2, b: Vector2, bend: float, width: float, color: Color) -> void:
	if color.a < .025 or absf(a.x-b.x) < 1:
		return
	var edge := PackedVector2Array()
	var back := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		var point := a.lerp(b,u) + Vector2(0,4*u*(1-u)*bend)
		edge.append(point)
		if i>0 and i<16:
			back.append(point + Vector2(0,width*sin(PI*u)*(.4+u)))
	back.reverse()
	edge.append_array(back)
	c.draw_colored_polygon(edge,color)


static func fleck(c: CanvasItem, pos: Vector2, v: Vector2, color: Color) -> void:
	var w := v.orthogonal()*.23
	c.draw_colored_polygon(PackedVector2Array([pos-v,pos+w,pos+v*.45,pos-w*.65]),color)


static func draw(c: CanvasItem,p,low: bool) -> void:
	var spec: Dictionary = p.moves[4]
	var t := int(p.age)-int(spec.start)
	var fade_ticks := 3 if p.kind in [0,5] else 6
	var k := 1.0-smoothstep(float(spec.active-1),float(spec.active+fade_ticks),t)
	if k<=0: return
	var wind := smoothstep(-float(spec.start),0,t)
	var a := k*(.64 if low else 1.0)
	c.draw_set_transform(Vector2(p.x,280+p.y),0,Vector2(p.face,1))
	if p.spirit:
		_summon(c,t,wind,a)
	elif p.kind==0:
		_piston(c,t,wind,a,spec.reach)
	elif p.kind==1:
		_breakthrough(c,t,wind,a)
	elif p.kind==2:
		_vortex(c,t,wind,a,p.cast_intent)
	elif p.kind==3:
		_ink(c,t,wind,a,spec.reach+p.cast_intent)
	elif p.kind==4:
		_fan(c,t,wind,a,mini(64,absi(p.aim_x-p.x)))
		_binding(c,p,t,a,low)
	elif p.kind==5:
		_wave(c,p,t,wind,a)
	c.draw_set_transform(Vector2.ZERO)


static func _piston(c,t:int,u:float,a:float,span:int):
	var tip := span*(.56+.43*clampf((t+3.)/6.,0,1)) if t>=0 else 12.+24*u
	for side: int in [-1,1]:
		var start := Vector2(10,-31+side*(17-10*u))
		var end := Vector2(tip,-31-3*u)
		brush(c,start,end,side*3,side*5,Color("1192bd",a*.65))
		brush(c,start,end,side*3,side*2,Color("8effff",a))
		for j in 3:
			var x := tip-10-j*9
			if x<12: continue
			var y := -33+side*(5+j*2)
			c.draw_polyline(PackedVector2Array([Vector2(x-6,y+side*3),Vector2(x,y+side*3),Vector2(x+3,y)]),Color("ffcc67",a),1)
	if t>=0:
		brush(c,Vector2(12,-29),Vector2(tip,-34),-3,5,Color("f1ffff",a))
		for j in 7:
			var x := 15+(j*17+t*7)%maxi(1,int(tip)-15)
			fleck(c,Vector2(x,-33+sin(j*3.7)*13),Vector2(4,0),Color("94faff",a))


static func _breakthrough(c,t:int,u:float,a:float):
	var top := Vector2(14+32*u,-11-36*u)
	for i in 3:
		var root := Vector2(-48+i*14,-2-i*5)
		brush(c,root,top,19-i*5,-12+i*2,Color("ad331b",.48*a))
		brush(c,root,top,18-i*5,-5,Color("ff9c32",a))
		brush(c,root,top,16-i*5,-2,Color("fff1ae",a))
	for i in 11:
		var q := fposmod(t*.063+i*.283,1.)
		var pos := Vector2(-8-54*q,-3-(8+i%4*4)*sin(q*PI))
		fleck(c,pos,Vector2(-6,-3+q*6),Color("ffce66",a*(1-q)))


static func _vortex(c,t:int,u:float,a:float,charged:int):
	# Follow the sphere baked into the supplied release frames; never draw a second orb.
	var center := Vector2(15+19*u,-33)
	if t >= 0:
		center = Vector2(76,-31)
		a *= 1.0-smoothstep(1,5,t)
	for i in 3:
		var path := PackedVector2Array()
		for j in 24:
			var q := j/23.
			var angle := t*.68+TAU*i/3.+q*4.
			var radius := (4+q*18)*(.4+.6*u)
			path.append(center+Vector2(cos(angle)*.76,sin(angle))*radius)
		c.draw_polyline(path,Color("0670a3",a*.72),3)
		c.draw_polyline(path.slice(5),Color("83f7ff",a),1)
		fleck(c,path[22],path[20]-path[23],Color("f3ffff",a))
	for side: int in [-1,1]:
		brush(c,Vector2(-42-20*charged,-25+side*13),Vector2(28,-31),side*(10+4*sin(t*.4)),side*3,Color("51caff",a*.85*u))


static func _summon(c,t:int,u:float,a:float):
	for side: int in [-1,1]:
		brush(c,Vector2(-30,-2),Vector2(43,-2),-7,4,Color("dc305a",a*u))
		for i in 3:
			var h := (14+9*i)*u
			var base := 4+side*(9+6*i)
			var tip := Vector2(base+side*11,-h+sin(t*.72+i)*4)
			brush(c,Vector2(3,-2),tip,7,9,Color("c01748",a*.74))
			brush(c,Vector2(base,-4),tip,4,4,Color("ffce92",a))
			fleck(c,tip+Vector2(0,-5),Vector2(side*2,-4),Color("ff6c91",a*u))


static func claw(c: CanvasItem,age:int):
	if age<6 or age>16: return
	var u := smoothstep(5,10,age)
	var a := 1.-smoothstep(10,16,age)
	for i in 3:
		var head := Vector2(7+i*6,-43+i*2)
		var end := head.lerp(Vector2(24+i*5,-11-i*3),u)
		brush(c,head,end,-7,7,Color("bb093b",a))
		brush(c,head,end,-7,3,Color("ffe2b7",a))


static func _ink(c,t:int,u:float,a:float,width:int):
	var tip := float(width) if t>=0 else 12.+20*u
	var start := Vector2(9,-36)
	var end := Vector2(tip,-32)
	brush(c,start,end,-4,14,Color("ece7cb",a*.7))
	brush(c,start,end,-3,11,Color("0c2229",a))
	brush(c,start,end,1,6,Color("22887f",a))
	for j in 13:
		var q := fposmod(j*.381+t*.037,1.)
		var pos := start.lerp(end,q)+Vector2(0,sin(j*7.7)*5)
		brush(c,pos,Vector2(minf(tip,pos.x+tip*.29),pos.y-2),-1,1.3,Color("bcf3db",a*.8))
		var h := sin(j*4.)*(10+maxi(t,0)*1.5)
		fleck(c,Vector2(tip*(.34+.65*q),-31+h),Vector2(2+j%5,h*.17),Color("de4530" if j%5==0 else "102c31",a*u))
	if width>80:
		brush(c,start,end,-7,2,Color("fed38b",a))


static func _binding(c: CanvasItem,p,t:int,a:float,low:bool) -> void:
	var center := Vector2((p.aim_x-p.x)*p.face,p.aim_y-p.y-28)

	var draw_in := smoothstep(-9,0,t)
	var strength := a*draw_in
	var pulling: bool = p.confirmed and p.hits < 3
	var radius := 36.-14.*draw_in + 3.*sin(t*.72)
	for i in 6:
		var theta := t*.11+i*TAU/6.
		var dir := Vector2.from_angle(theta)
		var petal := center+dir*radius
		fleck(c,petal,dir.rotated(.64)*8,Color("d31448",strength))
		fleck(c,petal,dir.rotated(.5)*5,Color("ffcc83",strength))
		c.draw_arc(center,radius,theta+.08,theta+.58,6,Color("ff6583",strength*.83),1)
	if strength < .025: return
	var raised := smoothstep(1,4,t)*(1.-smoothstep(8,10,t))
	var origin := Vector2(18+5*raised,-36-16*raised)
	var span := origin.distance_to(center)
	if span < 5: return
	# Reach the target on first contact. The loose end recoils against guard.
	var tip := smoothstep(-8,0,t)
	if not p.confirmed:
		tip *= 1.-smoothstep(10,17,t)
	if tip < .02: return
	var tension := smoothstep(0,6,t) if p.confirmed else 0.
	var lift := minf(26.,span*.09)*(1.-.55*tension)
	var axis := (center-origin).normalized()
	var normal := Vector2(-axis.y,axis.x)
	var count := clampi(ceili(span*tip/(9. if low else 5.)),8,112)
	for strand in [1,0]:
		var top := PackedVector2Array()
		var base := PackedVector2Array()
		var light := PackedColorArray()
		var shade := PackedColorArray()
		var rim := PackedVector2Array()
		var opacity := a*minf(1.,tip*3.)*(.8 if strand else 1.)
		for i in count+1:
			var u := float(i)/count
			var q := u*tip
			var phase := q*TAU*1.25+t*.27
			var wave := sin(phase)*.72-.33 if not strand else .65-.82*sin(phase+.8)
			var pos := origin.lerp(center,q)+normal*lift*sin(q*PI)*wave
			var fold := sin(phase*1.52+.5+strand)
			var w := (2.2 if strand else 6.8)*(.12+.88*absf(fold))
			w *= (.38+.62*sin(u*PI))*minf(1.,span/60.)
			var edge := normal*w
			top.append(pos-edge)
			base.append(pos+edge)
			rim.append(pos-edge*.68)
			var silk := Color("7a022d").lerp(Color("ff173b"),absf(fold))
			light.append(silk.lerp(Color("ff9387"),maxf(fold,0.)*.65)*Color(1,1,1,opacity))
			shade.append(Color("580628",opacity).lerp(Color("f91242",opacity),maxf(-fold,0.)))
			if span*tip > 90 and i%7==3:
				var drift := sin(q*39.+t*.42)
				fleck(c,pos+normal*(w+5+5*drift),axis*5+normal*drift*6,Color("ff3854",opacity))
		base.reverse()
		shade.reverse()
		top.append_array(base)
		light.append_array(shade)
		c.draw_polygon(top,light)
		c.draw_polyline(rim,Color("ffc181" if not strand else "ff7581",opacity*.88),1.)
	if pulling:
		# Two slanted turns cinch around the waist.
		for side in [-1,1]:
			var offset := Vector2(16,side*6)
			brush(c,center-offset,center+offset,4,6,Color("be0832",a))
			brush(c,center-offset,center+offset,4,1.6,Color("ffc291",a))

static func _fan(c,t:int,u:float,a:float,width:int):
	var reach := float(width) if t>=0 else 15.+28*u
	var beat := clampi(t/4,0,2)
	var swept := clampf((t-beat*4)/3.,0,1)
	var s := -1 if beat==1 else 1
	var base := Vector2(12,-31+s*9)
	var end := Vector2(reach,-31+s*(swept-.5)*24)
	var bend := s*(-24.+swept*14.)
	brush(c,base,end,bend,19*s,Color("750b30",a*.78))
	brush(c,base,end,bend,10*s,Color("e32751",a))
	brush(c,base,end,bend,2*s,Color("ffda81",a))
	brush(c,base,end,bend+12*s,2*s,Color("ff8493",a))
	# Short gilded folds open from the pivot, followed by loose petals.
	for j in 7:
		var r := .18+j*.105
		var point := base.lerp(end,r)+Vector2(0,4*r*(1-r)*bend)
		var rib := Vector2(-7,s*12*r*(1-r)*4)
		c.draw_line(point,point+rib,Color("ffb757",a*.7*u),1)
		fleck(c,point+rib,Vector2(2,s*1.5),Color("ffdfa4",a*u))
	for i in 15:
		var q := fposmod(i*.347+t*.038,1.)
		var pos := base.lerp(end,q)+Vector2(0,bend*4*q*(1-q)+sin(i*4.1+t*.18)*15+4*s)
		var v := Vector2.from_angle(i*4.6+t*.33)*(4+i%5)
		fleck(c,pos,v*1.2,Color("940932",a*u))
		fleck(c,pos,v,Color("ff5475",a*u))
		fleck(c,pos+v.orthogonal()*.22,v.rotated(-.36)*.85,Color("ef294f",a*u))
		fleck(c,pos+v*.13,v*.62,Color("ffe5a7",a*u))


static func _wave(c: CanvasItem,p,t:int,u:float,a:float) -> void:
	if t<0:
		for i in 4:
			brush(c,Vector2(-28+i*9,-4-i*11),Vector2(12+20*u,-34),-8,3,Color("92fff8",a*u))
		return
	var box: Rect2i = p.strike()
	if not box.has_area() or (p.hits>=p.moves[4].hits and p.age>p.last_hit): return
	var tip := float(box.end.x-p.x if p.face>0 else p.x-box.position.x)
	# Curved, layered crescent. Trailing filaments dissolve behind the leading edge.
	if p.hits>0 and not p.wave_parried:
		var pulse := 1.-clampf((p.age-p.last_hit)/float(p.moves[4].interval),0.,1.)
		brush(c,Vector2(tip-54,-3),Vector2(tip-4,-35),10,-7,Color("b7ffff",pulse*a))
	for lane in 6:
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for j in 33:
			var q := j/32.
			var bulge := sin(PI*q)
			var pos := Vector2(tip-42+42*bulge-lane*lane*1.35*bulge,-92+90*q)
			outer.append(pos)
			if j>0 and j<32:
				inner.append(pos-Vector2((3+lane*2)*bulge,0))
		inner.reverse()
		outer.append_array(inner)
		var hue := Color("f6ffff") if lane==0 else Color("50f6ff") if lane<3 else Color("2478e9")
		c.draw_colored_polygon(outer,Color(hue,a*(1.-lane*.14)))
	for i in 15:
		var q := fposmod(i*.347+t*.034,1.)
		var h := sin(PI*q)
		var pos := Vector2(tip-42+35*h,-92+90*q)
		var tail := pos-Vector2(24+h*(21+i%5*11),sin(i*4.3)*13)
		brush(c,tail,pos,6*cos(i),1+i%3,Color("89f7ff",a*.65))
		fleck(c,tail.lerp(pos,.25),Vector2(5,-3),Color("fff3b1" if i%3==0 else "ceffff",a))
	for i in int(p.cast_intent):
		brush(c,Vector2(tip-90,-70+i*48),Vector2(tip-9,-52+i*12),-6+i*12,2,Color("ffe190",a))
