extends RefCounted
## Native arena coordinates. The signature always reads left to right.
const NIGHT := Color("111426")
const JADE := Color("007273")
const MINT := Color("69e9ce")
const PAPER := Color("fff5d8")
const GOLD := Color("ffca62")
const RED := Color("df2433")
# Water spreads through the negative space before the brush settles.
static var autumn: Texture2D

static func signature(c: CanvasItem, origin: Vector2, age: int, left: int, reduced: bool):
	if not autumn:
		autumn = load("res://assets/characters/yanqiu/autumn.png")
	var tail := smoothstep(0,20,left)
	var frame := clampi(age-16,0,15)
	var breath := .45 if reduced else .42+.15*cos((age-38)*.085)
	var opacity := tail*lerpf(.94,breath,smoothstep(38,67,age))
	var src := Rect2(frame%4*96,frame/4*96,96,96)
	c.draw_texture_rect_region(autumn,Rect2(origin-Vector2(25,46),Vector2(50,50)),src,Color(1,1,1,opacity))
	for i in 3:
		var y := origin.y-i
		var length := 16.0-i*4
		c.draw_line(Vector2(origin.x-length,y),Vector2(origin.x+length-i,y),Color(NIGHT,.55*tail),1)
	c.draw_line(origin-Vector2(8,1),origin+Vector2(5,-1),Color(PAPER,.35*tail),1)

# Hand-pixelled butterfly koi. The two palettes share a silhouette.
# The tail follows the spine with a phase lag. Only the atlas is cached.
const BODY := [
	"...................gg........................",
	"....ww.............wggrr.....................",
	".....wwg............wrroogg..................",
	".....wrrgg.........wwroorrrrww...............",
	"......gwoorr.....wwwwworrrwwwwwrrrww.........",
	"..w....wworrg..wwwgrrrwwwwwrrworrrrrww.......",
	"...ww....worrrwworrrroowgwrrrworrroogww......",
	"....gww...wgrrworrrwwwwwgrrowwwrooowwwww.....",
	".....gwww..wwwworrwwwgwowwwwssswwwwgkwwww....",
	".......wggwwwwwwwgwworrroowwwwsswwgkkgwwwg...",
	".........wroowwsssworrrrowgwwwwsswwgwwggggg..",
	".......wgoorrwssoowwwrrowwwwgwwsswwwwwwwg....",
	"......wworrg....wsssswwwwwwwwsswwwssggg......",
	".....worrw........sggssssworrrwwgggg.........",
	"....wrrg.............sssggwrrog..............",
	"...wrg.................worroog...............",
	"...g.................wgrrog..................",
	"....................wggww....................",
]
static var koi: ImageTexture

static func build_koi():
	var atlas := Image.create_empty(48*12,64,false,Image.FORMAT_RGBA8)
	for n in 2:
		var colors := {"w":PAPER,"s":Color("c6c2b4"),"k":NIGHT,"g":Color("efb762"),
			"o":Color("ff7540"),"r":Color("c52027")}
		if n==1:
			colors = {"w":Color("b6e4d5"),"s":Color("438783"),"k":NIGHT,"g":Color("f8d890"),
				"o":Color("117d7a"),"r":Color("123544")}
		for j in 12:
			var frame := Image.create_empty(48,32,false,Image.FORMAT_RGBA8)
			for y in BODY.size():
				for x in BODY[y].length():
					var mark: String = BODY[y][x]
					if mark == ".": continue
					var t := clampf((35-x)/31.0,0,1)
					var dy := roundi(5.5*t*t*sin(j*TAU/12-3.6*t))
					frame.set_pixel(x+1,y+7+dy,colors[mark])
			var tile := Vector2i(48*j,32*n)
			for y in range(1,31):
				for x in range(1,47):
					var pos := Vector2i(x,y)
					if frame.get_pixelv(pos).a == 0: continue
					for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						atlas.set_pixelv(tile+pos+d,NIGHT)
			atlas.blend_rect(frame,Rect2i(0,0,48,32),tile)
	koi=ImageTexture.create_from_image(atlas)

static func fish(c: CanvasItem, at: Vector2, angle: float, side: int, age: int, n: int, alpha: float):
	if not koi: build_koi()
	c.draw_set_transform(at.round(),angle*side,Vector2(side,1))
	var src := Rect2(((age+n*5)%12)*48,n*32,48,32)
	c.draw_texture_rect_region(koi,Rect2(-26,-16,48,32),src,Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)

# A dry edge above a tapered wash. Keep the paper highlights interrupted.
static func wash(c: CanvasItem, path: PackedVector2Array, size: float, opacity: float, seed: int):
	if opacity<=.01: return
	var spine := PackedVector2Array()
	const OFFSETS := [-.54,-.23,.05,.33,.51]
	const INKS := [NIGHT,Color("10353f"),JADE,Color("41bfac")]
	for i in path.size():
		var t := float(i)/(path.size()-1)
		var normal := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized().orthogonal()
		var width := size*pow(sin(PI*t) if i<path.size()-1 else 0.0,.68)*(.94+.11*sin(17*t+seed))
		for band in 5:
			var offset: float = OFFSETS[band]
			spine.append(path[i]+normal*(offset*width+.42*sin(i*1.5+seed)))
		if i>1 and (i+seed)%8<5 and t>.18:
			var edge := spine[-1]+normal*1.4
			c.draw_line(spine[-6]+normal*1.4,edge,Color(PAPER,opacity*.92),1)
		if i>2 and t<.8:
			c.draw_line(spine[-10]-normal*1.6,spine[-5]-normal*1.6,Color(GOLD,opacity*.74),1)
	for band in 4:
		for i in path.size():
			if i>0:
				var w := spine[i*5+band].distance_to(spine[i*5+band+1])
				if w>.45:
					var mid := (spine[i*5+band+1]+spine[i*5+band])*.5
					var last := (spine[i*5+band-4]+spine[i*5+band-5])*.5
					c.draw_line(last.lerp(mid,-.18),mid.lerp(last,-.18),Color(INKS[band],opacity*.96),w+.65)

# Ripples expand at the water surface while the koi travels up the arc.
static func ripples(c: CanvasItem, at: Vector2, elapsed: int, reduced: bool) -> void:
	for ring in (1 if reduced else 3):
		var t := (elapsed - ring*3)/15.0
		if t < 0.0 or t >= 1.0: continue
		var radius := 4.0 + 31.0*(1.0-pow(1.0-t,1.6))
		var alpha := (1.0-t)*.88
		for j in 30:
			var a := j*TAU/30.0
			var b := (j+1)*TAU/30.0
			var v := at+Vector2(cos(a),sin(a)*.245)*radius
			var w := at+Vector2(cos(b),sin(b)*.245)*radius
			c.draw_line(v,w,Color(JADE,alpha*.65),1.8)
			if sin(3*a+ring+t*3) > -.35:
				c.draw_line(v+Vector2.DOWN,w+Vector2.DOWN,Color(PAPER if j%4 else MINT,alpha),1.0)

# Distances across the wake grow with the time since the tail passed.
static func wake(c: CanvasItem, path: PackedVector2Array, age: int, alpha: float, reduced: bool, width: float) -> void:
	if alpha < .01: return
	var previous := PackedVector2Array()
	var distance := 0.0
	for i in range(path.size()-1,-1,-1):
		var t := i/float(path.size()-1)
		var tangent := (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if i+1<path.size(): distance+=path[i].distance_to(path[i+1])
		var normal := tangent.orthogonal()
		var k := distance*.24-age*.59
		var spread := width*(.16+.97*sqrt(1.0-t))*(.96+.16*sin(k*.72))
		var p := path[i]+normal*(sin(k)*1.15)
		var row := PackedVector2Array()
		for lane in [-1.0,-.55,0.0,.55,1.0]:
			row.append(p+normal*(lane*spread+.8*sin(k+lane*4)))
		if not previous.is_empty() and distance>1.0:
			var a := alpha*smoothstep(0,.27,t)
			c.draw_line(previous[2],row[2],Color(Color("06364b"),a*.33),spread*1.27)
			for sign_index: int in [-1,1]:
				var idx := 2+sign_index
				var outer := 2+2*sign_index
				var shimmer := .5+.5*sin(k*1.21+sign_index*2)
				c.draw_line(previous[idx],row[idx],Color(JADE.lerp(MINT,shimmer*.61),a*.74),spread*(.25+.29*shimmer))
				c.draw_line(previous[outer],row[outer],Color(MINT,a*(.4+.53*shimmer)),1.65)
				if shimmer>.34:
					c.draw_line(previous[outer],row[outer],Color(PAPER,a*shimmer),1.48)
				if reduced: continue
				var offset := normal*sign_index*(1.3+spread*.56+1.5*sin(k*.79))
				if i%4==1 and t>.14:
					var tip := row[idx]+tangent*2.1
					var arc := PackedVector2Array()
					for j in 7:
						var q := j/6.0
						arc.append(tip+normal*sign_index*spread*q*.9-tangent*(1.5+q*q*6.3))
					c.draw_polyline(arc,Color(MINT.lerp(PAPER,shimmer),a*.86),1.1)
					var glint := arc[-1]+normal*sign_index*(1.5+shimmer*2.0)
					c.draw_line(glint,glint+tangent*2.3,Color(PAPER,a*.9),1.3)
				if shimmer<.72:
					c.draw_line(previous[outer]+offset,row[outer]+offset,Color(MINT,a*.65),1)
				if i%5==0:
					var spray := row[outer]+offset*1.4+Vector2.DOWN*(1.0-t)*4
					c.draw_line(spray,spray+tangent*2,Color(PAPER,a*.91),1.25)
			if i%5<4:
				c.draw_line(previous[2],row[2],Color(PAPER,a*(.56+.35*sin(k))),1.7)
		previous=row


static func flight(start: Vector2, end: Vector2, t: float) -> Vector2:
	return start.lerp(end,t)-Vector2(0,36*sin(PI*t)+6*sin(TAU*t))

static func orbit(center: Vector2, angle: float, side: int, r: float) -> Vector2:
	return center+Vector2(side*cos(angle)*r,sin(angle)*r*.86)

static func draw(c: CanvasItem, p, feet: Vector2, reduced: bool):
	var a: Dictionary = p.ink
	var side: int = a.face
	var age: int = a.age
	var dt: int = age-a.strike
	var origin := Vector2(a.x,279+int(a.get("y",0)))
	var span := Vector2(side*p.moves[8].reach,0)
	var middle := origin+span*.5
	var end := origin+span
	var center := middle-Vector2(-5*side,37)
	var fade := 1.0-smoothstep(4,16,dt)
	if dt<0:
		c.draw_line(origin,end,NIGHT,3)
		c.draw_line(origin,origin.lerp(end,smoothstep(-22,0,dt)),GOLD,1)
		c.draw_rect(Rect2(end-Vector2(1,5),Vector2(2,6)),RED)
	if not a.swapped and age>=17:
		signature(c,origin,age,a.expiry-age,reduced)
	if fade<=0: return
	if not a.swapped and age<22:
		var from := feet+Vector2(30*side,-34)
		var to := center-Vector2(0,20)
		var u := clampf(age/17.0,0,1)
		var pos := flight(from,to,u)
		ripples(c,from+Vector2(0,3),age,reduced)
		var tail := PackedVector2Array()
		for j in 25:
			var t := lerpf(maxf(0,(age-14)/17.0),u,j/24.0)
			tail.append(flight(from,to,t))
		wake(c,tail,age,1-smoothstep(15,22,age),reduced,10.5)
		if age<17:
			var velocity := (flight(from,to,u+.02)-pos).lerp(Vector2(side*3,0),smoothstep(0.72,1,u))
			fish(c,pos,Vector2(velocity.x*side,velocity.y).angle(),side,age,0,1)
			return
	if not a.swapped: ripples(c,center+Vector2(0,22),age-17,reduced)
	var swell := smoothstep(-6,1,dt)
	var r := 24+6*swell
	var theta := -PI*.5+(dt+13)*.152+.84*swell
	for n in 2:
		var angle := theta+n*PI
		var strength := fade*(smoothstep(17,22,age) if n==1 and not a.swapped else 1.0)
		var path := PackedVector2Array()
		for j in 23:
			var t := j/22.0
			path.append(orbit(center,angle-(1-t)*2.18-.18,side,r-(1-t)*8+sin(4*t+n)*2))
		wake(c,path,age+n*4,strength,reduced,7.0+3*swell)
		if not reduced:
			for j in 7:
				var phi := angle-j*.41-.4
				var bead := orbit(center,phi,side,r+5+sin(j*8+age*.14)*7)
				c.draw_rect(Rect2(bead.round(),Vector2.ONE*(2 if j%3==0 else 1)),Color(PAPER if j%2 else GOLD,strength))
		var pos := orbit(center,angle,side,r)
		var leave := smoothstep(2,16,dt)
		var dir := 1 if n==0 else -1
		pos += Vector2(-side*dir*leave*23,-leave*24)
		fish(c,pos,angle+PI*.5+leave*.47,side,age,n,strength)
	if dt>=-3 and dt<11:
		var impact := smoothstep(-3,1,dt)*(1-smoothstep(3,11,dt))
		for i in 2:
			var path := PackedVector2Array()
			for j in 19:
				var t := j/18.0
				path.append(origin+span*t-Vector2(0,30+(1-2*i)*((t-.5)*25+4*sin(t*PI))))
			wash(c,path,8,impact,i)
		if not reduced:
			for j in 12:
				var d := Vector2.from_angle(j*2.4)
				var off := center+d*(8+maxi(dt,0)*(2+j%3))
				c.draw_line(off,off+d*5*impact,Color(GOLD if j%3 else PAPER,impact),1)
	if a.swapped and dt<3:
		fish(c,feet+Vector2(-side*21,-36-(dt+8)*2),-1.25,side,age,1,1-smoothstep(-4,3,dt))
