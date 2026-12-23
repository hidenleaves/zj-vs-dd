extends RefCounted
## All paths are drawn in local button space. Skins never change tap geometry.
const Art = preload("res://scripts/presentation/manga.gd")
const INK=Color("0b1424")
const PAPER=Color("fff3d3")
const MINT=Color("70f2d6")
const BRASS=Color("e6b86c")
const CORAL=Color("ff8166")
const CUT=[Vector2(-.79,-.93),Vector2(.58,-.93),Vector2(1.,-.52),Vector2(.78,.94),Vector2(-.62,.94),Vector2(-1.,.57)]
const HEX=[Vector2(-.92,-.54),Vector2(-.21,-.98),Vector2(.48,-.98),Vector2(.92,-.54),Vector2(.92,.55),Vector2(.22,.98),Vector2(-.46,.98),Vector2(-.92,.55)]

static func tone(style:int,action:String) -> Color:
	var recovery:=action=="guard" or action=="burst"
	match style:
		1:return Color("f3d59b") if action in ["attack","ultimate"] else Color("c8f0d8")
		2:return Color("ffc5b0") if action=="ultimate" else Color("d9f8ff")
		3:
			if action=="ultimate":return Color("ffa9eb")
			return Color("91aaff") if recovery else Color("73eaff")
	if action=="ultimate":return CORAL
	return MINT if recovery else Color("ffe3a2")

static func _points(outline:Array,r:float,offset:=Vector2.ZERO) -> PackedVector2Array:
	var points:=PackedVector2Array()
	for v:Vector2 in outline:points.append(v*r+offset)
	return points

static func _shape(c:Control, outline:Array, r:float, fill:Color, edge:Color, shift:=Vector2.ZERO, width:=1.) -> void:
	var points:=_points(outline,r,shift)
	if fill.a>0.:c.draw_colored_polygon(points,fill)
	if edge.a>0.:
		points.append(points[0])
		c.draw_polyline(points,edge,width,true)

static func _path(c:Control, nodes:Array, color:Color, width:=1.6) -> void:
	c.draw_polyline(PackedVector2Array(nodes),color,width,true)

# Six emblems, designed on a 24-unit square. Short names remain visible below.
static func _emblem(c:Control, key:String, col:Color, detail:Color) -> void:
	match key:
		"attack":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-5,3),Vector2(4,-8),Vector2(11,-11),Vector2(8,-4),Vector2(-2,6)]),col)
			c.draw_line(Vector2(-3,4),Vector2(8,-7),detail,1.,true)
			_path(c,[Vector2(-10,1),Vector2(-7,1),Vector2(0,8),Vector2(0,11)],col,2.)
			c.draw_line(Vector2(-4,5),Vector2(-9,10),col,2.7,true)
			c.draw_line(Vector2(-11,8),Vector2(-8,11),col,1.6,true)
			_path(c,[Vector2(-10,-3),Vector2(-7,-7),Vector2(-3,-9)],col,1.2)
		"guard":
			_path(c,[Vector2(0,-10),Vector2(9,-7),Vector2(8,1),Vector2(5,6),Vector2(0,10),Vector2(-5,6),Vector2(-8,1),Vector2(-9,-7),Vector2(0,-10)],col,2.)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-5,-4),Vector2(0,-6),Vector2(0,6),Vector2(-4,1)]),col)
			_path(c,[Vector2(3,-4),Vector2(5,-3),Vector2(4,1)],col,1.4)
		"burst":
			for k in 2:
				var x:float=-8.+k*9.
				c.draw_colored_polygon(PackedVector2Array([Vector2(x,-9),Vector2(x+9,0),Vector2(x-3,9),Vector2(x+2,0)]),col)
			c.draw_line(Vector2(-12,0),Vector2(-7,0),col,2.,true)
		"skill":
			c.draw_colored_polygon(PackedVector2Array([Vector2(0,-12),Vector2(3,-3),Vector2(10,0),Vector2(3,3),Vector2(0,11),Vector2(-3,3),Vector2(-10,0),Vector2(-3,-3)]),col)
			c.draw_circle(Vector2.ZERO,2.,detail)
			for k in [-1.,1.]:
				_path(c,[Vector2(k*4,-8),Vector2(k*8,-5),Vector2(k*9,-3)],col)
				_path(c,[Vector2(k*4,8),Vector2(k*8,5),Vector2(k*9,3)],col)
		"ranged":
			_path(c,[Vector2(-10,-7),Vector2(-4,-7),Vector2(1,-5),Vector2(6,0),Vector2(7,5),Vector2(7,10)],col,2.)
			_path(c,[Vector2(-10,-7),Vector2(-7,7),Vector2(7,10)],col,1.2)
			c.draw_line(Vector2(-10,10),Vector2(9,-9),col,2.,true)
			c.draw_colored_polygon(PackedVector2Array([Vector2(3,-9),Vector2(11,-11),Vector2(9,-3)]),col)
		"ultimate":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-2,-12),Vector2(5,-5),Vector2(6,0),Vector2(10,-4),Vector2(9,3),Vector2(5,8),Vector2(0,10),Vector2(-6,8),Vector2(-10,3),Vector2(-8,-5),Vector2(-5,0),Vector2(-1,-6)]),col)
			c.draw_colored_polygon(PackedVector2Array([Vector2(0,-3),Vector2(4,3),Vector2(0,8),Vector2(-4,3)]),detail)

static func _comic(c:Control,r:float,col:Color,base:Color) -> void:
	_shape(c,CUT,r,Color(INK,.68*col.a),Color.TRANSPARENT,Vector2(-1.2,2.2))
	_shape(c,CUT,r,base,col,Vector2.ZERO,1.5)
	_shape(c,CUT,r-3.,Color.TRANSPARENT,Color(col,.38*col.a),Vector2.ZERO,.65)
	c.draw_line(Vector2(-.84,.46)*r,Vector2(-.66,-.75)*r,col,1.2,true)
	for k in 3:
		var at:=Vector2(.28+k*.13,.89)*r
		c.draw_line(at-Vector2(0,3),at+Vector2(-2,1),col,1.25,true)
	c.draw_line(Vector2(-.75,-.92)*r,Vector2(-.23,-.92)*r,PAPER*Color(1,1,1,col.a),2.,true)

static func _jade(c:Control,r:float,col:Color,base:Color,seal:bool) -> void:
	var outline:=Color(BRASS,.86*col.a)
	if seal:
		c.draw_rect(Rect2(-r*.79,-r*.79,r*1.58,r*1.58),base)
		for d in [.8,.7]:
			c.draw_rect(Rect2(-r*d,-r*d,r*2.*d,r*2.*d),col,false,1.1)
	else:
		c.draw_circle(Vector2.ZERO,r*.94,base,true,-1,true)
		c.draw_arc(Vector2.ZERO,r*.8,-PI,PI,60,Color(col,.52*col.a),.7,true)
	# Broken, tapered dry-brush ribbons surrounding the jade medallion.
	for i in 3:
		var start:float=2.094*i-.4
		var ribbon:=PackedVector2Array()
		for j in 26:
			var t:=float(j)/25.
			var point:=Vector2.from_angle(start+2.05*t)
			var edge:=r-.45+sin(j*6.73+i)*.46
			ribbon.append(point*edge)
			ribbon.insert(0,point*(edge-2.5*(1.-t)*(.94+.15*sin(j))))
		c.draw_colored_polygon(ribbon,outline)
		c.draw_arc(Vector2.ZERO,r+1.3,start+.1,start+1.14,21,outline,.6,true)
	for i in 3:
		c.draw_circle(Vector2.from_angle(i*2.094-.4)*(r+1.),1.55,Color("bb4432",col.a),true,-1,true)

static func _glass(c:Control,r:float,col:Color,base:Color) -> void:
	c.draw_circle(Vector2.ZERO,r,base,true,-1,true)
	c.draw_arc(Vector2.ZERO,r,-PI,PI,60,Color(col,col.a*.72),.85,true)
	c.draw_arc(Vector2.ZERO,r-2.4,-2.73,-.74,22,Color(Color.WHITE,.74*col.a),1.3,true)
	c.draw_arc(Vector2.ZERO,r-2.3,.4,1.9,23,Color(col,.55*col.a),.8,true)
	c.draw_circle(Vector2.from_angle(-.70)*(r-2.4),1.2,col,true,-1,true)

static func _tech(c:Control,r:float,col:Color,base:Color) -> void:
	_shape(c,HEX,r,base,Color(col,.74*col.a))
	_shape(c,HEX,r-3.,Color.TRANSPARENT,Color(col,.26*col.a))
	for side in [-1,1]:
		var p:=Vector2(side*.92,0.)*r
		c.draw_line(p-Vector2(0,r*.43),p+Vector2(0,r*.43),Color(col,.26*col.a),4.,true)
		c.draw_line(p-Vector2(0,r*.32),p+Vector2(0,r*.32),col,1.5,true)
		for i in 3:
			var q:=Vector2(.09*i*side,-.91*side)*r
			c.draw_line(q,q+Vector2(1.,-2.),col,1.2,true)

static func button(c:Control,style:int,key:String,label:String,center:Vector2,r:float,ready:bool,held:bool,flash:float,clearance:float) -> void:
	var alpha:=(1. if ready or held else .62)*clearance
	var col:=Color(tone(style,key),alpha)
	var base:=Color(INK,.86*alpha)
	if style==1:base=Color("8c261f" if key=="ultimate" else "103737",.89*alpha)
	if style==2:base=Color("162840",.56*alpha)
	if style==3:base=Color("151735",.83*alpha)
	if held:
		base=Color(col,.96*alpha)
		r-=1.5
	var angle:=-.11 if style==1 and key=="ultimate" else 0.
	c.draw_set_transform(center,angle)
	match style:
		0:_comic(c,r,col,base)
		1:_jade(c,r,col,base,key=="ultimate")
		2:_glass(c,r,col,base)
		3:_tech(c,r,col,base)
	if flash>0.:
		c.draw_arc(Vector2.ZERO,r+2.+5.*(1.-flash),-PI,PI,48,Color(col,flash*clearance),1.7,true)
	# Filled notch and white crest indicate readiness without relying on hue.
	if key in ["skill","ultimate","ranged"]:
		var tip:=Vector2(0,-r*.94)
		var crest:=PackedVector2Array([tip+Vector2(-4.,0.),tip+Vector2(0.,-2.8),tip+Vector2(4.,0.),tip+Vector2(0.,2.8)])
		c.draw_colored_polygon(crest,Color(PAPER if ready else INK,alpha))
		if not ready:
			c.draw_line(tip-Vector2(2.,0.),tip+Vector2(2.,0.),col,1.2,true)
	var glyph:=Color(INK,alpha) if held else col
	var glyph_scale:=r*(.037 if style==1 and key=="ultimate" else .040)
	var pos:=center+Vector2(0,-r*.265)
	if not held:
		c.draw_set_transform(pos+Vector2(.6,1.),0.,Vector2.ONE*glyph_scale)
		_emblem(c,key,Color(INK,.82*alpha),Color(INK,.82*alpha))
	c.draw_set_transform(pos,0.,Vector2.ONE*glyph_scale)
	_emblem(c,key,glyph,base)
	c.draw_set_transform(center,0.)
	var px:=15 if key=="attack" else 11 if key=="ultimate" else 12
	var font:=Art.face(850 if style!=2 else 720)
	var at:=Vector2(-r,roundf(.645*r))
	# Keep a locator when an actor passes behind an otherwise faded key.
	var text_alpha:=maxf(alpha,.46 if ready or held else .36)
	if not held:c.draw_string_outline(font,at,label,HORIZONTAL_ALIGNMENT_CENTER,2.*r,px,2,Color(INK,text_alpha*.91))
	c.draw_string(font,at,label,HORIZONTAL_ALIGNMENT_CENTER,2.*r,px,Color(INK,text_alpha) if held else Color(PAPER,text_alpha))
	c.draw_set_transform(Vector2.ZERO)

static func stick(c:Control,style:int,center:Vector2,vector:Vector2,held:bool) -> void:
	var col:=tone(style,"guard")
	var knob:=center+vector*30.
	c.draw_set_transform(center,0.)
	match style:
		0:
			_shape(c,CUT,43.,Color(INK,.37),Color(MINT,.52))
			_shape(c,CUT,39.,Color.TRANSPARENT,Color(BRASS,.65))
		1:_jade(c,46.,Color(BRASS,.76),Color("0b302b66"),false)
		2:_glass(c,46.,Color(PAPER,.64),Color(INK,.26))
		3:
			_tech(c,46.,Color(col,.75),Color("10183865"))
			c.draw_arc(Vector2.ZERO,31.,-PI,PI,54,Color(col,.4),.75,true)
	for i in 4:
		var angle:=i*PI*.5
		var a:=Vector2.from_angle(angle)
		var b:=a.orthogonal()
		var at:=a*31.
		var active:=vector.dot(a)>.35
		var arrow_color:=col if active else Color(PAPER,.84)
		_path(c,[at-a*2.5+b*5.,at+a*2.5,at-a*2.5-b*5.],arrow_color,2.1)
		if active:c.draw_arc(Vector2.ZERO,39.,angle-.33,angle+.33,12,col,2.4,true)
	c.draw_set_transform(knob,0.)
	var lit:=Color(col,.90 if held else .47)
	match style:
		0:_comic(c,17.,Color(col,.83),Color(INK,.73))
		1:_jade(c,18.,Color(PAPER,.85),Color("19554bc5"),true)
		2:_glass(c,17.,col,Color(col,.17))
		3:_tech(c,19.,col,Color("171335cf"))
	c.draw_circle(Vector2.ZERO,5.,lit,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
