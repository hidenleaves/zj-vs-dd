extends RefCounted
## 玄玲焚息的狐首、下颚和火流。

const Draw = preload("res://scripts/presentation/fx/primitives.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const HOT := Color("ffb443")
const WHITE := Color("fffbe7")


# The breath origin is shared with ContactPixels. All coordinates below are
# local to the mouth, facing right. Only the hinged jaw and hackles move.
static func _fur(c:CanvasItem, ink:String, points:Array) -> void:
	var path := PackedVector2Array()
	for i in range(0,points.size(),2):
		path.append(Vector2(points[i],points[i+1]))
	c.draw_colored_polygon(path,Color(ink))


static func _roaring_fox(c:CanvasItem, at:Vector2, face:float, size:float, t:float, power:float, reduced:bool) -> void:
	var flick := 0.0 if reduced else sin(t*0.41)*2.6
	var open := power*(0.91+0.09*cos((t-16)*TAU/9))
	var ink := "211734"
	var milk := "fff7f0"
	var lilac := "d5c7ef"
	var dusk := "8274bb"
	var red := "c21747"
	var gold := "ffbf58"
	var scale := Vector2(face,1)*size
	c.draw_set_transform(at,0,scale)
	# Back ear, swept mane and a violet rim along the neck.
	_fur(c,ink,[-71,-40,-48,-72,-47,-56,-43,-43,-37,-32])
	_fur(c,lilac,[-66,-41,-50,-65,-50,-50,-43,-37])
	_fur(c,dusk,[-62,-42,-52,-59,-53,-46])
	_fur(c,ink,[-48,-26,-46,6,-80,26,-111,33,-105,25,-136,22+flick,-117,13,-154,3+flick,-126,-1,-151,-20-flick,-119,-14,-141,-43+flick,-105,-32,-122,-55,-86,-43])
	_fur(c,"51418c",[-64,-24,-75,16,-104,29,-98,20,-126,21+flick,-108,11,-143,5+flick,-116,1,-142,-16-flick,-109,-8,-134,-37+flick,-99,-26,-116,-49])
	_fur(c,dusk,[-75,-26,-71,7,-111,20,-98,9,-133,5,-108,-2,-132,-12,-104,-10,-121,-30])
	_fur(c,lilac,[-67,-30,-65,1,-99,14,-90,3,-119,5+flick,-96,-6,-123,-10,-103,-15,-126,-33+flick])
	_fur(c,milk,[-70,-32,-81,-9,-111,-11,-96,-16,-119,-29+flick,-93,-23,-103,-38])
	# Oral cavity and lower jaw rotate about the hinge, keeping the throat closed.
	var hinge := Vector2(-61,-4)
	c.draw_set_transform(at+hinge*scale,face*open*0.48,scale)
	_fur(c,ink,[-17,-9,46,-14,44,4,48,7,40,13,17,12,7,17,-14,12])
	_fur(c,"590e33",[-9,-6,42,-11,41,5,10,9])
	_fur(c,"ed3853",[-4,3,12,-1,36,5,17,9])
	_fur(c,"ff8870",[4,3,13,1,29,5])
	_fur(c,lilac,[-12,6,11,8,42,7,39,11,16,10,8,14])
	_fur(c,milk,[15,8,44,6,39,10])
	for j in 4:
		var x := 12+j*6
		_fur(c,milk,[x,7,x+2,2,x+4,7])
	_fur(c,milk,[32,7,35,-4,39,6])
	c.draw_set_transform(at,0,scale)
	# Sharp cheek line, long muzzle and foreshortened near ear.
	_fur(c,ink,[-100,-76-flick,-72,-58,-54,-49,-39,-44,-28,-34,-26,-30,-8,-22,0,-21,-3,-12,-12,-6,-27,-7,-43,-10,-53,-5,-65,7,-63,12,-77,9,-97,26,-92,11,-117,14,-98,-3,-115,-2,-94,-17,-113,-20,-91,-30,-102,-39,-86,-37])
	_fur(c,lilac,[-96,-70-flick,-70,-54,-43,-43,-29,-30,-20,-20,-48,-13,-67,4,-68,9,-78,6,-93,20,-88,7,-109,11,-92,-6,-107,-5,-88,-18,-104,-20,-86,-28,-95,-36,-82,-33])
	_fur(c,milk,[-95,-69-flick,-72,-53,-49,-45,-36,-39,-27,-28,-10,-21,-5,-16,-14,-10,-32,-12,-45,-14,-60,-7,-78,4,-73,-4,-98,6,-82,-10,-100,-8,-82,-20,-99,-21,-79,-30])
	_fur(c,ink,[-93,-66-flick,-63,-46,-79,-34])
	_fur(c,"a52151",[-90,-62-flick,-66,-46,-75,-46,-78,-38])
	_fur(c,"ff7581",[-87,-58-flick,-74,-49,-79,-49,-78,-43])
	_fur(c,milk,[-83,-39,-77,-44,-78,-39,-68,-45,-72,-35])
	# Crimson temple markings converge towards the narrowed eyelid.
	_fur(c,red,[-79,-31,-62,-32,-53,-28,-66,-29,-74,-26])
	_fur(c,red,[-81,-13,-64,-23,-51,-21,-65,-19,-72,-13])
	_fur(c,"f54552",[-74,-8,-65,-16,-53,-18,-64,-14])
	_fur(c,lilac,[-65,-42,-46,-39,-36,-32,-52,-36])
	_fur(c,ink,[-65,-38,-50,-35,-31,-28,-37,-27,-33,-24,-44,-25,-54,-30])
	_fur(c,"fb2635",[-53,-33,-37,-28,-43,-26,-49,-28])
	_fur(c,"ffdf77",[-49,-32,-39,-28,-44,-27,-47,-28])
	_fur(c,ink,[-45,-31,-43,-30,-44,-26])
	_fur(c,"ffffff",[-48,-31,-46,-31,-47,-29])
	_fur(c,"7e5586",[-32,-26,-21,-21,-29,-22])
	_fur(c,"a54565",[-31,-22,-24,-20,-29,-20])
	_fur(c,ink,[-14,-19,-6,-22,0,-21,-4,-13,-10,-13])
	_fur(c,"805580",[-11,-19,-6,-21,-3,-20])
	_fur(c,ink,[-56,-6,-44,-15,-33,-14,-10,-10,-14,-7,-41,-10])
	for j in 4:
		var x := -44+j*5
		_fur(c,milk,[x,-11,x+4,-10,x+2,-6])
	_fur(c,ink,[-26,-11,-15,-9,-22,5,-25,1])
	_fur(c,"ffce9e",[-25,-11,-17,-10,-22,3])
	_fur(c,milk,[-23,-11,-17,-10,-22,1])
	_fur(c,milk,[-16,-10,-11,-10,-15,-4])
	_fur(c,red,[-89,10,-75,0,-78,5])
	_fur(c,gold,[-92,-68,-72,-54,-55,-48,-76,-54])
	Draw.halo(c,Vector2(-45,-29),Vector2(17,8),Color("ff2309"),0.32+open*0.34)
	if not reduced:
		_fur(c,"ff6b3655",[-91,-36-flick,-45,-30,-36,-28,-51,-29])
		c.draw_line(Vector2(-47,-30),Vector2(-71,-33-flick),Color("ff633d",open*0.8),0.72,true)
	c.draw_set_transform(Vector2.ZERO)


static func summon_fire(c:CanvasItem,p,reduced:bool) -> void:
	var t := float(p.age)
	var face := float(p.face)
	var mouth := Vector2(Pixels.mouth(p))+Vector2(0,280)
	var shoulder := Vector2(Motion.display_x(p.x,p.right_wall)-15*face,233+p.y)
	var grow := smoothstep(1,15,t)*(1-smoothstep(88,103,t))
	var at := shoulder.lerp(mouth+Vector2(-face*(15-2*cos(t*TAU/9)),-10+1.8*sin(t*0.32)),grow)
	var heat := smoothstep(5,16,t)*(1-smoothstep(88,98,t))
	var u := clampf((t-16)/72,0,1)
	var beat := 0.5+0.5*cos(u*8*TAU)
	var blaze := Color("ff5817")
	var strength := grow*(0.48 if reduced else 1.0)
	c.draw_rect(Rect2(-640,-360,1920,1080),Color("240e32",strength*0.54))
	var center := at-Vector2(68*face,24)*grow
	Draw.halo(c,center,Vector2(166,128),Color("721857"),strength*0.84)
	Draw.halo(c,center,Vector2(122,91),blaze,strength*0.88)
	Draw.halo(c,at+Vector2(face*48,38),Vector2(220,30),blaze,strength*0.94)
	if not reduced and grow>0.02:
		for i in 9:
			var angle := (i-4)*0.24
			var origin := center+Vector2(0,19)*grow
			var prev := origin
			for j in range(1,23):
				var k := j/22.0
				var drift := sin(k*7-t*0.16+i)*k*11
				var v := Vector2(-face*cos(angle),sin(angle)*0.71-0.18)
				var q := origin+(v*k*(121+18*sin(i*4+t*0.13))+Vector2(0,drift))*grow
				c.draw_line(prev,q,Color(blaze,0.32*strength),13*(1-k)+0.2,true)
				c.draw_line(prev,q,Color(HOT,0.9*strength),3*(1-k)+0.1,true)
				prev=q
	_roaring_fox(c,at,face,0.19+grow*0.86,t,heat,reduced)
	# Bridge the luminous throat to the unchanged breath origin behind the caster.
	if heat>0.01:
		var throat := at+Vector2(-39*face,2)*(0.19+grow*0.86)
		Draw.halo(c,throat,Vector2(34,19),blaze,heat*0.95)
		Draw.halo(c,throat,Vector2(12,9),Color("ffea76"),heat)
		if t>=16 and t<95:
			var jet := mouth+Vector2(face*18,-1)
			var power := heat*(1.0-smoothstep(88,95,t))
			if not reduced:
				for j in 10:
					var f := fposmod(t*0.085+j*0.1,1)
					var spot := throat.lerp(jet,f)+Vector2.UP*sin(f*13+t*0.6)*4
					Draw.halo(c,spot,Vector2(17,12),blaze,power*0.45)
					c.draw_circle(spot,1+2*sin(f*PI),Color(HOT,power*0.86))
			for i in 3:
				var width := Vector2.UP*(8-i*3)*(0.8+0.2*beat)
				var mid := throat.lerp(jet,0.38)+Vector2.UP*sin(t*0.61)
				var hue: Color = [blaze,HOT,WHITE][i]
				Draw.facet(c,[throat,mid+width,jet+width*0.36,jet-width*0.36,mid-width],hue,power*0.92)
	if t<16:
		Draw.halo(c,at,Vector2.ONE*heat*28,blaze,strength)
		if heat>.08:Draw.sparkle(c,at,heat*10+0.2,HOT,heat)
	if t>=16 and t<95:
		var reach := absf(Pixels.fire_scale(p).x)*142
		var power := strength*(1-smoothstep(87,95,t))
		Draw.halo(c,mouth+Vector2(face*reach*0.54,-4),Vector2(reach,54+beat*10),blaze,power*0.86)
		if not reduced:
			for i in 57:
				var k := fposmod(i*0.618+t*(0.013+0.004*(i%4)),1)
				var y := sin(i*37.1+t*0.06)*k*32-54*k*k
				var pos := mouth+Vector2(face*reach*k,y)
				var a := sin(k*PI)*power
				c.draw_line(pos,pos+Vector2(face*(2+i%7),-2-k*3),Color(HOT,a),1.1,true)
				if i%5==0:
					Draw.sparkle(c,pos,1+i%4,HOT,a)


static func breath(c:CanvasItem,p,reduced:bool) -> void:
	var t:=int(p.age)
	var mouth:=Vector2(Pixels.mouth(p))+Vector2(0,280)
	if t>=p.moves[5].start and t<p.moves[5].start+p.moves[5].active+7:
		var scale:=Pixels.fire_scale(p)
		var alpha:float=(0.78 if reduced else 0.93)*(1-smoothstep(88,95,t))
		c.draw_set_transform(mouth,0,scale)
		c.draw_texture_rect_region(Pixels.BREATH,Rect2(-12,-72,160,116),Rect2(Pixels.fire_region(p)),Color(1,1,1,alpha))
		c.draw_set_transform(Vector2.ZERO)
		if not reduced:
			var beat := fposmod(t-16,9)/9.0
			var q := mouth+Vector2(scale.x*132*beat,-sin(beat*PI)*6)
			Draw.halo(c,q,Vector2(39,14),Color("ffda50"),alpha*sin(beat*PI)*0.76)
			Draw.halo(c,mouth,Vector2(28,22),Color("ff7e21"),alpha*0.82)
			Draw.sparkle(c,mouth,5+4*(1-beat),WHITE,alpha)


# Display-only artwork. Pixels.POUNCE remains the original contact mask.
