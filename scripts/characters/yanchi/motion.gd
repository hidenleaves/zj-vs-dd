extends RefCounted
const ATLAS=preload("res://assets/characters/yanchi/spear.png")
const FX=preload("res://assets/characters/yanchi/frost.png")
const Rules=preload("res://scripts/characters/yanchi/rules.gd")
const Rig=preload("res://scripts/characters/yanchi/spear_rig.gd")
const Reveal=preload("res://scripts/characters/yanchi/reveal.gd")
const Winter=preload("res://scripts/characters/yanchi/winter.gd")
var winter:=Winter.new()
const NEW := 64
var rig:=Rig.new()
static var forms:Texture2D
static var reversed_forms:Texture2D
static var blizzard:Texture2D
var origin:=Vector2.ZERO
var cast_x:=0
var landing_age:=-1
var frame:=0
var time:=0
var facing:=1
var sprite:=AtlasTexture.new()
var transfer:=AtlasTexture.new()
const TRANSFER:=[32,32,43,43,42,42,44,44,33,33]
const LOAD:=[0,-1,-3,-5,-7,-7,-5,-3,-1,0]
static var reverse:Texture2D

func advance(p)->void:
	time+=1
	if p.state!=p.State.ATTACK or p.age<=1:
		cast_x=p.x
		landing_age=-1
	elif landing_age<0 and p.grounded and ((p.move==4 and p.age>=18) or (p.move==5 and p.confirmed and Rules.combo_time(p)>=Rules.SLAM_T)):
		landing_age=p.age
	facing=p.face
	match p.state:
		p.State.ATTACK:frame=attack(p)
		p.State.DASH:frame=45 if p.dash>4 else 47
		p.State.GUARD:frame=51
		p.State.BLOCK:frame=52
		p.State.STUN:frame=53 if p.grounded else 54
		p.State.KO:frame=54
		p.State.DOWN:frame=55
		p.State.RISE:frame=56
		_:
			if not p.grounded:frame=49 if p.vy<0 else 50
			elif p.moving:frame=57+(time/3)%6
			else:frame=NEW+40+(time/8)%6
	var index:=frame-NEW
	rig.sample(p,index)
	if p.state==p.State.ATTACK and p.move==5 and p.confirmed:
		var beat:=Rules.combo_time(p)-Rig.END
		if beat>=0 and beat<TRANSFER.size():
			rig.shift=LOAD[beat]*p.face
		winter.track(p,rig,frame)
	var page:Texture2D=ATLAS
	if index>=0:
		if forms==null:forms=load("res://assets/characters/yanchi/forms.png")
		page=forms
	else:index=frame
	if facing<0:
		if frame>=NEW:
			if reversed_forms==null:reversed_forms=_mirror(page)
			page=reversed_forms
		else:
			if reverse==null:reverse=_mirror(page)
			page=reverse
	sprite.atlas=page
	sprite.region=Rect2((index%8 if facing>0 else 7-index%8)*144,index/8*96,144,96)

static func _mirror(page:Texture2D)->Texture2D:
	var image:Image=page.get_image().duplicate()
	image.flip_x()
	return ImageTexture.create_from_image(image)

func texture()->AtlasTexture:
	return sprite

# A short shoulder transfer at the end of the crown spin. The gameplay
# sampler still reads texture(), including the original contact silhouette.
func battle_texture(p)->AtlasTexture:
	if p.state!=p.State.ATTACK or p.move!=5 or not p.confirmed:return sprite
	var j:=Rules.combo_time(p)-Rig.END
	if j<0 or j>=TRANSFER.size():return sprite
	var cel:int=TRANSFER[j]
	transfer.atlas=sprite.atlas
	transfer.region=Rect2((cel%8 if facing>0 else 7-cel%8)*144,cel/8*96,144,96)
	return transfer

func draw_lance(c:CanvasItem,feet:Vector2,rear:bool)->void:
	if rig.form>=0:rig.draw(c,feet,facing,forms,rear)

func attack(p)->int:
	var t:int=p.age
	match p.move:
		1:return NEW+(31 if t<4 else 32 if t<9 else 28)
		2:return NEW+[46,47,48,49,50,50,51,51,28,40][mini(9,t/2)]
		3:return NEW+(34 if t<5 else 35 if t<11 else 30 if t<16 else 29)
		7:return NEW+(31 if t<4 else 32 if t<7 else 33 if t<14 else 39 if t<19 else 28)
		6:return 49 if t<4 else 22 if t<10 else 50
		4:
			if t<3:return NEW+16
			if t<7:return NEW+36
			if t<10:return NEW+17
			if t<13:return NEW+18
			if t<=Rules.SKILL_HIT:return NEW+[19,20,20,21,21,22,22,22][t-13]
			return _recover(t-Rules.SKILL_HIT)
		8:
			if p.spear_counter:return 15 if t<6 else 16 if t<13 else 17 if t<23 else 11
			return NEW+(28 if t<6 else 31 if t<12 else 32 if t<14 else 33 if t<20 else 39 if t<24 else 28)
		5:
			if t<13:return NEW+(29 if t<4 else 31 if t<8 else 34)
			if not p.confirmed:return NEW+(28 if t>=Rules.ULT_END-10 else 35)
			var elapsed:=Rules.combo_time(p)
			if elapsed<5:return NEW+35
			if elapsed<10:return NEW+36
			if elapsed<13:return 27
			if elapsed<Rig.START:return 28
			if elapsed<Rig.END:return NEW+Rig.spin_frame(elapsed)
			if elapsed<79:return 32
			if elapsed<82:return 33
			if elapsed<86:return NEW+36
			if elapsed<88:return NEW+24
			if elapsed<90:return NEW+18
			if elapsed<92:return NEW+19
			if elapsed<94:return NEW+20
			if elapsed<96:return NEW+21
			if elapsed<=Rules.SLAM_T:return NEW+22
			return _recover(elapsed-Rules.SLAM_T)
	return 0

func _recover(age:int)->int:
	if age<2:return NEW+23
	if age<5:return NEW+25
	if age<9:return NEW+26
	if age<14:return NEW+27
	return NEW+40

# Drawn in facing-local coordinates. Keep the opaque art on a separate pass
# from the silhouettes so a near-side fighter never hides the other's hands.
const CUTS := [Rect2(0,0,640,155),Rect2(0,169,640,124),Rect2(0,304,640,165),Rect2(0,483,640,157)]
const DETAILS := [Rect2(1,67,246,111),Rect2(262,10,248,222),Rect2(7,269,244,224),Rect2(265,269,239,213)]
const SNOW := [Rect2(20,1,607,179),Rect2(21,189,598,169),Rect2(8,363,624,88),Rect2(1,461,638,178)]
static var accents:Texture2D

func brush(c:CanvasItem, id:int, center:Vector2, size:Vector2, opacity:float, angle:=0.0,
		mask:=-1, front:=1.2, erase:=-.25)->void:
	if opacity<=0.01:return
	var sheet:Texture2D
	var region:Rect2
	if id>=8:
		if not blizzard:blizzard=load("res://assets/characters/yanchi/blizzard.png")
		sheet=blizzard
		region=SNOW[id-8]
	elif id>=4:
		if not accents:accents=load("res://assets/characters/yanchi/swallow.png")
		sheet=accents
		region=DETAILS[id-4]
	else:
		sheet=FX
		region=CUTS[id]
	var at:=origin+Vector2(facing*center.x,center.y)
	if mask>=0:
		c.draw_set_transform(at,angle*facing,size*Vector2(facing,1))
		Reveal.draw(c,sheet,region,mask,opacity,front,erase)
		return
	c.draw_set_transform(at,angle*facing,Vector2(facing,1))
	c.draw_texture_rect_region(sheet,Rect2(-size*.5,size),region,Color(1,1,1,opacity))

func pulse(t:int, first:int, peak:int, end:int)->float:
	return smoothstep(first,peak,t)*(1.0-smoothstep(peak,end,t))

func cast(c:CanvasItem,feet:Vector2,age:int,fade:float)->void:
	origin=feet
	var u:=smoothstep(0.,21.,age)
	brush(c,9,Vector2(4,-4),Vector2(60+97*u,18),.84*fade)
	brush(c,4,Vector2(-75+49*u,-29-9*u),Vector2(46+27*u,27),fade*u,-.24)
	brush(c,10,Vector2(24,-16),Vector2(52+42*u,8),u*fade,.16)
	c.draw_set_transform(Vector2.ZERO)

func effects(c,p,feet:Vector2,behind:bool,low:bool)->void:
	if p.state!=p.State.ATTACK:return
	# Snow on the ground must not follow the fist when the spear is pulled out.
	origin=feet+Vector2(rig.shift if rig.form!=27 else 0,0)
	var t:int=p.age
	var strength:=.62 if low else 1.
	var u:=float(t)
	if p.move==8 and p.spear_counter:
		if behind and t<15:
			var dx:float=(cast_x-p.x)*facing
			c.draw_set_transform(feet,0,Vector2(facing,1))
			c.draw_texture_rect_region(ATLAS,Rect2(dx-72,-89,144,96),Rect2(1008,96,144,96),Color(.62,.9,1,.44*pulse(t,0,5,14)*strength))
			if not low:brush(c,4,Vector2(dx-3,-32-u),Vector2(54,24),pulse(t,3,8,15),-.22)
		elif not behind:
			brush(c,1,Vector2(38,-31),Vector2(74,15),pulse(t,11,14,21)*strength)
	elif p.move==8:
		if behind:
			var k:=smoothstep(8.,14.,u)
			var mouth:=lerpf(36.,124.,k)
			var span:=lerpf(54.,134.,k)
			brush(c,0,Vector2(mouth-.5*span,-24+2*cos(.7*u)),Vector2(span,24+18*k),strength*smoothstep(7.,13.,u)*(1.-smoothstep(18.,24.,u)))
		elif not low:
			brush(c,1,Vector2(54,-23),Vector2(94,13),.66*pulse(t,11,14,19))
			brush(c,7,Vector2(112,-24),Vector2(44,40),.8*pulse(t,14,18,24))
	elif p.move==4:
		if behind and not low:
			brush(c,4,Vector2(-12,-19),Vector2(70,32),pulse(t,1,6,12),-1.06)
		_plunge(c,t-Rules.SKILL_HIT,behind,low,false)
	elif p.move==5:
		if low:
			_reduced_ultimate(c,p,behind)
		else:
			winter.perform(c,p,self,behind)
	elif not behind:
		match p.move:
			1,7:
				var reach:=int(p.moves[p.move].reach)
				var start:=int(p.moves[p.move].start)
				brush(c,1,Vector2(reach*.61,-29),Vector2(reach*.86,12 if p.move==1 else 19),strength*pulse(t,start-2,start+1,start+7))
			2:brush(c,3,Vector2(25,-25),Vector2(84,28),strength*pulse(t,3,7,13),-.09)
			3:brush(c,6,Vector2(34,-25),Vector2(55,51),strength*pulse(t,3,7,13),.08)
			6:brush(c,1,Vector2(13,-23),Vector2(73,13),strength*pulse(t,2,5,11),.85)
	if landing_age>=0 and (p.move==4 or (p.move==5 and low)):
		var age:=t-landing_age
		var at:=float(Rules.DROP_X)
		var slam:bool=p.move==5
		var bloom:=smoothstep(-1.,4.,age)
		var fade:=1.-smoothstep(4.,12.,age)
		if behind:
			var h:=lerpf(19.,54. if slam else 37.,bloom)
			brush(c,2,Vector2(at,-.4*h),Vector2(136 if slam else 98,h),.85*strength*fade)
		else:
			var spread:=lerpf(75.,194. if slam else 140.,smoothstep(-1.,7.,age))
			brush(c,11,Vector2(at,-7),Vector2(spread,24 if slam else 18),strength*fade)
			if not low:
				brush(c,7,Vector2(at,-12.-age*2),Vector2(60+age*7,32+age*3),.74*pulse(age,-1,3,12))
	c.draw_set_transform(Vector2.ZERO)

func _plunge(c,t:int,behind:bool,low:bool,slam:bool)->void:
	if t < -7 or t>2:return
	var x:=float(Rules.DROP_X)
	var drive:=smoothstep(-6.,0.,t)
	var fade:=pulse(t,-7,-1,3)*(.6 if low else 1.)
	if behind:
		var extent:=lerpf(49.,135. if slam else 105.,drive)
		brush(c,10,Vector2(x,-extent*.5),Vector2(extent,28 if slam else 19),fade,PI/2)
		if not low:
			brush(c,4,Vector2(x,-71.+drive*35.),Vector2(52,27),.7*pulse(t,-7,-3,1),PI/2)
	else:
		brush(c,10,Vector2(x,-24),Vector2(56,10),.65*fade,PI/2)

func rush_echo(c:CanvasItem,at:Vector2,cel:int,opacity:float)->void:
	# Stamp the pose that crossed this point, even after the real body moved on.
	var index:=cel-NEW if cel>=NEW else cel
	c.draw_set_transform(at,0.,Vector2(facing,1))
	c.draw_texture_rect_region(forms if cel>=NEW else ATLAS,Rect2(-72,-89,144,96),
			Rect2(index%8*144,index/8*96,144,96),Color(.61,.84,1,opacity))

func _reduced_ultimate(c,p,behind:bool)->void:
	var t:=Rules.combo_time(p)
	var k:=.58
	if behind:
		var reach:int=p.moves[5].reach
		brush(c,6,Vector2((reach+1)*.5,-32),Vector2(reach-1,66),k*pulse(t,-5,0,6),-.26)
		# Trace the outer sweep between the raised tip and a distant contact.
		if t>=-2 and t<5:
			var outer:=smoothstep(64.,float(reach+5),(p.aim_x-p.x)*p.face)
			brush(c,3,Vector2(reach-24,-20),Vector2(59,18),outer*k*pulse(t,-2,1,5),-.41)
	if not p.confirmed:return
	if t>=Rules.SLAM_T-7:
		_plunge(c,t-Rules.SLAM_T,behind,true,true)
		return
	if behind:
		brush(c,10,Vector2(-21,-24),Vector2(210,29),k*pulse(t,9,14,21))
		brush(c,6,Vector2(29,-31),Vector2(86,77),k*pulse(t,79,84,90),-.18)
	if t<Rig.START or t>=Rig.END+4:return
	# Four distinct trajectories. Let the spear silhouette lead each trace.
	var style:=mini(3,(t-Rig.START)/Rules.GAP)
	var phase:=t-Rig.START-style*Rules.GAP
	var power:=k*pulse(phase,-1,6,18)
	var orbit:=Rig.turn_at(style,phase)
	match style:
		0:
			if behind:brush(c,5,Vector2(11,-31),Vector2(88,82),.85*power,-orbit)
		1,3:
			var top:=style==3
			var y:=-55. if top else -26.
			var tilt:=(.14 if top else -.08)*cos(orbit)
			var span:=Vector2(128 if top else 115,22 if top else 19)
			if behind:
				brush(c,9,Vector2(0,y-5),span,power,PI+tilt)
			else:
				brush(c,9,Vector2(0,y+4),span,.85*power,tilt)
		2:
			if behind:brush(c,8,Vector2(0,-33),Vector2(131,57),power,.65*sin(orbit))

func impact(c:CanvasItem,event:Dictionary,age:int,low:bool)->void:
	if event.move==5 and not low:
		winter.strike(c,event,age)
		return
	if age>=11:return
	var prior:=facing
	var prior_origin:=origin
	facing=int(event.side)
	origin=event.spear_at
	var finisher:bool=event.move==5 and event.strike_index==Rules.HIT_COUNT
	var weight:=1.4 if finisher else 1.13 if event.move in [4,7,8] else 0.88
	if event.move==5 and not finisher:
		weight=[1.08,1.21,.99,1.02,1.06,1.10,1.22][event.strike_index-1]
	var direction:float={2:.62,3:-.28,4:2.30,6:1.46}.get(event.move,.33)
	if event.move==5:direction=[-.25,.70,-.62,.63,1.33,.5,-.36,2.30][clampi(event.strike_index-1,0,Rules.HIT_COUNT-1)]
	var peak:=weight*(1.-smoothstep(1.,7.,age))
	if age<7:
		brush(c,6,Vector2.ZERO,Vector2(28,26)*peak,(.68 if low else 1.),direction)
	if not low:
		var k:=smoothstep(0.,10.,age)
		brush(c,7,Vector2(6*k,-4*k),Vector2(24+32*k,21+22*k)*weight,.88*(1.-k),direction*.23)
	c.draw_set_transform(Vector2.ZERO)
	facing=prior
	origin=prior_origin
