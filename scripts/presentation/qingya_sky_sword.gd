extends RefCounted
## Qingya's summoned jian. Local coordinates are relative to the locked landing point.
const INK := Color("102252")
const BLUE := Color("1364cc")
const JADE := Color("23f2ea")
const ICE := Color("dbffff")
const GOLD := Color("ffda85")
const BRONZE := Color("976134")

static func _poly(c: CanvasItem, points: Array, color: Color, alpha: float) -> void:
	c.draw_colored_polygon(PackedVector2Array(points), Color(color,alpha))

static func _star(c: CanvasItem, p: Vector2, r: float, alpha: float) -> void:
	c.draw_circle(p,r*0.63,Color(JADE,alpha*0.18))
	c.draw_line(p-Vector2(r,0),p+Vector2(r,0),Color(ICE,alpha),1)
	c.draw_line(p-Vector2(0,r*1.4),p+Vector2(0,r*1.4),Color(GOLD,alpha),1)

static func draw_seal(c: CanvasItem, m, age: int, tint: Color, effects: bool) -> void:
	# Preserve the sleeve and replace just the fist above its cuff, in atlas pixels.
	var tex: Texture2D = m.texture()
	for box in [Rect2(0,0,112,128),Rect2(112,0,80,24),Rect2(127,24,65,12),Rect2(112,36,80,92)]:
		c.draw_texture_rect_region(tex,Rect2(box.position-m.anchor,box.size),box,tint)
	var u := smoothstep(0,6,age) * (1.0-smoothstep(26,32,age))
	var angle := lerpf(-0.57,0.0,u) + 0.54*smoothstep(14,18,age)*(1.0-smoothstep(19,25,age))
	var pivot := Vector2(119,m.current.back[1]+2) - Vector2(m.anchor)
	var finger := Vector2.UP.rotated(angle)
	var palm := pivot + finger*4.0
	var side := Vector2.RIGHT.rotated(angle)
	var skin := Color("ffd4bb")
	var shade := Color("b47176")
	var edge := Color("29132d")
	c.draw_circle(palm,5.0,edge)
	c.draw_circle(palm,4.0,shade)
	for i in [-1,1]:
		var a: Vector2 = palm + side*(i*1.55)
		var b: Vector2 = a + finger*(10.0+u*2.0+i*0.5)
		c.draw_line(a,b,edge,3.8)
		c.draw_line(a,b,skin,1.95)
	c.draw_line(palm-side*3.0,palm+side*2.5+finger*2.0,edge,4.8)
	c.draw_line(palm-side*3.0,palm+side*2.5+finger*2.0,skin,2.7)
	if effects and u>0:
		var tip := palm+finger*13
		c.draw_circle(tip,7,Color(JADE,0.24*u))
		_star(c,tip,3+u*3,u)

static func _ring(c: CanvasItem, center: Vector2, r: float, aspect: float, phase: float, alpha: float) -> void:
	var scale := Vector2(1,aspect)
	for band in [1.0,0.76]:
		var path := PackedVector2Array()
		for i in 49:
			path.append(center+Vector2.from_angle(i*TAU/48.0)*scale*r*band)
		c.draw_polyline(path,Color(BLUE,alpha*0.58),3.0)
		c.draw_polyline(path,Color(JADE if band==1.0 else GOLD,alpha),1.0)
	for i in 12:
		var v := Vector2.from_angle(phase+i*TAU/12.0)*scale
		var cross_axis := Vector2.from_angle(phase+i*TAU/12.0+PI*0.5)*scale
		var p := center+v*r
		_poly(c,[p+v*6,p+cross_axis*2,p-v*5,p-cross_axis*2],GOLD if i%3==0 else ICE,alpha)

static func _blade(c: CanvasItem, tip: Vector2, alpha: float) -> void:
	var base := tip+Vector2(0,-112)
	for i in [3,2,1]:
		c.draw_line(base,tip,Color(JADE,alpha*0.085),26+i*8)
	for sign_x in [-1,1]:
		var x := Vector2(sign_x,0)
		var down := Vector2.DOWN
		var shoulder := base+x*14
		var bevel := tip+x*11-down*26
		_poly(c,[base,shoulder,bevel,tip],ICE,alpha)
		_poly(c,[base,shoulder-x*2,bevel-x*2,tip-down*5],BLUE if sign_x<0 else JADE,alpha)
		_poly(c,[base,base+x*6,tip-down*8],INK if sign_x<0 else BLUE,alpha)
		c.draw_line(base+x*9,bevel-x*3,Color(JADE,alpha*0.82),1.4)
		c.draw_line(base+x*4+down*11,base+x*10+down*22,Color(GOLD,alpha),1.1)
		c.draw_line(base+x*10+down*22,base+x*7+down*34,Color(GOLD,alpha),1.1)
		c.draw_line(shoulder,bevel,Color(ICE,alpha),1.5)
		c.draw_line(bevel,tip,Color(ICE,alpha),1.5)
		var wing := base+x*34-down*9
		_poly(c,[base+x*4,base+x*23-down*15,base+x*18-down*3],GOLD,alpha)
		_poly(c,[base+x*7,base+x*18-down*10,base+x*14],JADE,alpha)
		_poly(c,[base-down*7,base+x*17-down*4,wing,base+x*26+down*3,base+down*12],INK,alpha)
		_poly(c,[base,base+x*18-down*2,wing,base+x*22+down*3,base+down*9],GOLD,alpha)
		_poly(c,[base+down*4,base+x*24,base+down*7],BRONZE,alpha)
	c.draw_line(base,tip-Vector2(0,8),Color(ICE,alpha),1.2)
	for i in 4:
		var p := base+Vector2(0,24+i*15)
		var r := 4.0-i*0.55
		_poly(c,[p+Vector2.UP*7,p+Vector2.RIGHT*r,p+Vector2.DOWN*7,p+Vector2.LEFT*r],GOLD,alpha)
		_poly(c,[p+Vector2.UP*4,p+Vector2.RIGHT*2,p+Vector2.DOWN*4,p+Vector2.LEFT*2],INK,alpha)
	c.draw_line(base,base+Vector2.UP*31,Color(INK,alpha),8)
	for i in 5:
		var grip := base+Vector2.UP*(9+i*5)
		c.draw_line(grip-Vector2(4,1),grip+Vector2(4,1),Color(GOLD,alpha),1.6)
	for y in [0,-34]:
		var gem := base+Vector2(0,y)
		var r := 9.0 if y==0 else 5.0
		_poly(c,[gem+Vector2.UP*r,gem+Vector2.RIGHT*r,gem+Vector2.DOWN*r,gem+Vector2.LEFT*r],GOLD,alpha)
		c.draw_circle(gem,r*0.55,Color(BLUE,alpha))
		_star(c,gem,r*0.52,alpha)

static func draw(c: CanvasItem, p, reduced: bool) -> void:
	var age := int(p.age)
	var floor_pt := Vector2(p.sword_mark)+Vector2(0,280)
	var tip := floor_pt+Vector2(0,p.sky_tip()-42.0*(1.0-smoothstep(1,12,age)))
	var cast := smoothstep(0,9,age)
	var fade := 1.0-smoothstep(23,32,age)
	var power := 0.45 if reduced else 1.0
	var phase := age*0.075
	var impact := clampf((age-19)/13.0,0,1)
	var portal := floor_pt+Vector2(0,-122)
	var glow := cast*fade*power
	if not reduced:
		for k in 4:
			c.draw_circle(portal,28.0+k*12,Color(BLUE,0.055*glow))
		for i in 8:
			var v := Vector2.from_angle(i*PI/4.0+phase)
			var a := portal + v*Vector2(55,16)*cast
			_star(c,a,2.3+sin(i*2.0+phase),glow)
	c.draw_line(floor_pt,portal-Vector2(0,110),Color(JADE,glow*0.4),1.2)
	_ring(c,floor_pt,30.0+impact*30.0,0.26,-phase,fade*0.88)
	_ring(c,portal,52*cast+2,0.29,phase,glow)
	if not reduced:
		for i in 19:
			var v := fposmod(age*0.055+i*0.618,1.0)
			var pos := portal+Vector2(sin(i*14.5)*43,-105+v*124)
			c.draw_line(pos,pos-Vector2(0,9+i%4*5),Color(ICE if i%4==0 else JADE,glow*sin(v*PI)*0.69),1.0)
	if age>=14:
		c.draw_line(portal,tip,Color(JADE,0.15*glow),52.0)
		c.draw_line(portal,tip,Color(ICE,0.24*glow),22.0)
	if not reduced:
		_wind(c,tip,age,glow,false)
	_blade(c,tip,cast*fade)
	if not reduced:
		_wind(c,tip,age,glow,true)
		var gleam := tip-Vector2(0,fposmod(112.0-age*6.0,100.0))
		_star(c,gleam,5.0,glow)
		if age>=20 and age<32:
			_burst(c,floor_pt,impact,fade)
	if age<19:
		_star(c,tip,5+cast*6,glow)
		return
	for i in (8 if reduced else 26):
		var side := 1 if i%2==0 else -1
		var delta := Vector2(side*(14+fmod(i*37.2,74.0))*impact,-(20+fmod(i*17.5,46.0))*4*impact*(1-impact))
		var at := floor_pt+delta
		var v := Vector2(side*(0.25+i%5*0.2),-1+impact*1.55).normalized()
		var wing := v.orthogonal()*(1.2+i%3)
		_poly(c,[at-v*7,at+wing,at+v*(6+i%7),at-wing],JADE if i%3 else GOLD,fade*power)
		c.draw_line(at,at+v*8,Color(ICE,fade*power),1.0)
	_ring(c,floor_pt,16+impact*95,0.17,phase,fade*power)
	_star(c,floor_pt,24*(1.0-impact),fade*power)


static func _wind(c: CanvasItem, tip: Vector2, age: int, alpha: float, front: bool) -> void:
	# Split the helix at its depth crossings so it wraps around the blade.
	for band in 2:
		var last := tip
		for j in 49:
			var u := j/48.0
			var theta := u*TAU*1.24 - age*0.29 + band*PI
			var radius := 17.0+13.0*sin(u*PI)
			var at := tip+Vector2(cos(theta)*radius,-6.0-u*112.0+sin(theta)*6.0)
			var a := alpha*sin(u*PI)
			if j>0 and (sin(theta)>0)==front:
				c.draw_line(last,at,Color(BLUE,0.35*a),5.5)
				c.draw_line(last,at,Color(JADE,0.65*a),2.6)
				c.draw_line(last,at,Color(ICE if band==0 else GOLD,a),0.9)
				if (j+age*2+band*3)%21==0:
					_star(c,at,3.1,a)
			last=at

static func _burst(c: CanvasItem, ground: Vector2, t: float, alpha: float) -> void:
	for side in [-1,1]:
		for i in 7:
			var dir := Vector2.from_angle(-0.13-i*0.192)
			dir.x *= side
			var reach := (90.0-i*7.0+sin(i*8.0)*16.0)*(1.0-pow(1.0-t,5.0))
			var at := ground+dir*reach
			var root := ground+dir*reach*t*t
			var mid := root.lerp(at,0.34)
			var width := dir.orthogonal()*(5.5 if i%2==0 else 2.0)*(1.0-t)
			_poly(c,[root,mid-width,at,mid+width],BLUE,alpha*0.8)
			_poly(c,[root,mid-width,at],JADE,alpha*0.9)
			c.draw_line(mid,at,Color(ICE,alpha),1.0)
			_star(c,at,1.8+sin(i*5.6),alpha)
		for i in 3:
			var p := ground+Vector2(side*(13.0+17.0*i),0)
			var end := p+Vector2(side*23.0,-8.0)*t
			c.draw_line(p,end,Color(GOLD,alpha),1.2)


# Flight-only energy blade. Local origin is the leading point of contact.
static func _blue_edge(c: CanvasItem, age: int, alpha: float, reduced: bool) -> void:
	# A hollow blade of light, with a seven-star current.
	var blue := Color("227aff")
	var azure := Color("51caff")
	var ice := Color("c4faff")
	var pulse := .82+.16*sin(age*.51)
	for side: int in [-1,1]:
		var edge := PackedVector2Array([Vector2(-46,2*side),Vector2(-7,2*side),Vector2.ZERO])
		c.draw_polyline(edge,Color(blue,.23*alpha),4)
		c.draw_polyline(edge,Color(azure,alpha*pulse),1)
		_poly(c,[Vector2(-43,0),edge[0],edge[1],Vector2.ZERO],blue,alpha*.28)
		# Only the pommel flares. The blade runs flush into the grip.
		var end := Vector2(-57,side*4)
		var base := Vector2(-57,0)
		_poly(c,[base+Vector2(-3,0),end,base+Vector2(3,0)],azure,alpha*.65)
		c.draw_line(base,end,Color(ice,pulse*alpha))
		if not reduced:
			var x := -40+fposmod(age*2.7+side*9,29)
			c.draw_line(Vector2(x,2*side),Vector2(x+8,2*side),Color(ice,alpha*.9))
	c.draw_line(Vector2(-58,0),Vector2.ZERO,Color(azure,alpha*.35),3)
	c.draw_line(Vector2(-56,0),Vector2.ZERO,Color(ice,alpha*.86))
	var stars := PackedVector2Array([Vector2(-39,-1),Vector2(-35,1),Vector2(-30,1),Vector2(-26,-1),Vector2(-21,-1),Vector2(-16,1),Vector2(-10,0)])
	c.draw_polyline(stars,Color(azure,alpha*.55))
	for i in stars.size():
		var glow := .52+.46*cos(age*.62-i*1.1)
		c.draw_rect(Rect2(stars[i],Vector2(2,1)),Color(ice,glow*alpha))
	if not reduced:
		for i in 8:
			var q := fposmod(age*.043+i*.381,1.)
			var pos := Vector2(-11-54*q,sin(2.4*i+q*3)*(2+2*q))
			c.draw_line(pos,pos+Vector2(3,0),Color(azure,alpha*(1.-q)*.8))


static func flying(c: CanvasItem, p, reduced: bool) -> void:
	var age := int(p.age)
	var t := age-int(p.moves[8].start)
	var face := float(p.face)
	var alpha := smoothstep(4,11,age)*(.78 if reduced else 1.)
	var tip := Vector2.ZERO
	var blade_scale := Vector2(face*.74,.56)
	if t<0:
		# Condense on the actual projectile axis, with the point facing downrange.
		var launch: Rect2i = p.Moves.RULES.qingya.projectile(p,0,true)
		tip = Vector2(p.x-face*16,launch.get_center().y+280)
		c.draw_set_transform(tip,0,blade_scale)
		for i in (12 if reduced else 32):
			var q := fposmod(i*.618034+.07,1.)
			var end := Vector2(-2.-76.*q,0)
			var phase := smoothstep(0,8+i%5,age)
			var side := 1 if i%2 else -1
			var offset := Vector2(sin(i*2.7)*11,side*(9+i%13))*(1.-phase)
			var strength := smoothstep(0,3,age)*(1.-smoothstep(.85,1.,phase))
			var point := end+offset
			c.draw_line(point,point+offset*.22,Color("489dff",strength*.78),1)
			c.draw_rect(Rect2(point,Vector2(2,1)),Color("a7edff",strength))
		c.draw_set_transform(Vector2.ZERO)
	else:
		var box: Rect2i = p.strike()
		if not box.has_area() or (p.contact and age>p.last_hit): return
		tip = Vector2(box.end.x if face>0 else box.position.x,box.get_center().y+280)
		var hilt := tip-Vector2(face*58,0)
		c.draw_line(hilt,hilt-Vector2(face*14,0),Color("87d6ff",alpha*.32),1)
	c.draw_set_transform(tip,0,Vector2(face*(1.56 if p.right_wall>608 else 1.13),1))
	if p.right_wall>608:
		# A cool ink edge keeps the narrow sword readable against sunlit clouds.
		_poly(c,[Vector2(-59,-3),Vector2(-8,-5),Vector2(3,0),Vector2(-8,5),Vector2(-59,3)],Color("092474"),alpha*.84)
	_blue_edge(c,age,alpha,reduced)
	c.draw_set_transform(Vector2.ZERO)
