extends RefCounted
## Coordinates are in 640 x 360 design pixels. No combat state is shared.
const Courtyard=preload("courtyard.gd")
const Signs=preload("scroll_fx.gd")
const Duel=preload("res://scripts/combat/duel.gd")
const Weapons=preload("res://scripts/presentation/equipped_weapons.gd")
const Ink=preload("res://scripts/presentation/fx/ink.gd")
var sentry=preload("sentry.gd").new()
const C=preload("chapter.gd")
const CAST={boxer=1,bell=6,fan=4,sword=5,girl=3,shade=3,guard=5,trial=0}
var dress=preload("set_dress.gd").new()
var lead=preload("shengui.gd").new()
var cache:Dictionary={}
var actors:Dictionary={}
var current:=""
func tex(id:String)->Texture2D:
	if not cache.has(id):
		cache[id]=load("res://assets/inn/world/"+id+".png")
	return cache[id]

const LIGHT={"pass":Color(.98,1.,.94),"gallery":Color(1.13,1.,.91),"inn":Color(1.09,1.,.95),"eaves":Color(.91,.95,1.17),"altar_roof":Color(1.15,.94,.94),"engine":Color(.96,1.12,1.09),"library":Color(1.09,.96,.86),"kitchen":Color(1.12,1.01,.91),"room":Color(1.12,1.01,.89),"hall":Color(1.15,.99,.85),"town":Color(1.08,.96,.91),"path":Color(.93,1.06,.98),"grove":Color(.92,.95,1.16),"temple":Color(1.06,1.,.93),"shrine":Color(1.1,.95,.84),"vault":Color(.94,1.08,1.12),"cave":Color(.8,1.12,1.08),"roof":Color(1.14,.94,.94)}
func light()->Color:
	if current=="path" and brook_time=="mistnight":return Color(.82,.92,1.21)
	if current=="path" and brook_time=="mistred":return Color(1.19,.87,.93)
	if current=="inn" and dress.season in ["rain","night"]:return Color(.87,.89,1.05)
	if current=="inn" and dress.season=="red":return Color(1.14,.84,.84)
	return LIGHT.get(current,Color.WHITE)
func rim()->Color:
	return Color(2.6,.22,.21,.83) if current in ["roof","altar_roof"] else Color(.5,1.7,2.,.65) if current in ["vault","cave","engine","eaves"] else Color(1.7,1.2,.6,.38) if current in ["hall","room","town","kitchen","gallery","inn"] else Color(.95,1.3,1.3,.38)

func person(c,id:String,k:int,x:float,y:float,face:int,moving:bool,air:bool,t:float):
	var tick:=int(t*60)
	if id=="hero":
		var origin=Vector2(roundf(x),roundf(y))
		if not air:
			c.draw_set_transform(origin,0,Vector2(1,.22))
			c.draw_circle(Vector2.ZERO,19,Color("160d1b94"))
			c.draw_set_transform(Vector2.ZERO)
		lead.explore(c,origin,face,moving,air,light(),rim())
		return
	if not actors.has(id) or actors[id].hero!=k:
		var unit:=Duel.Fighter.new(160)
		unit.select(0 if k==6 else k,k==6)
		actors[id]={unit=unit,pose=Duel.motion_for(unit),tick=tick-1,hero=k}
	var data=actors[id]
	var p=data.unit
	var m=data.pose
	p.x=roundi(x)
	p.y=roundi(y-280)
	p.direction=face
	p.face=face
	p.visual_facing=face
	p.moving=moving
	p.grounded=not air
	var feet:=Vector2(p.x,p.y+280)
	c.draw_set_transform(feet,0,Vector2(1,.22))
	if not air:
		c.draw_circle(Vector2(-4,0),22,Color("140f2466"))
		c.draw_circle(Vector2.ZERO,15,Color("130e2080"))
	c.draw_set_transform(Vector2.ZERO)
	if id=="shade":
		lead.stray.wait_by_road(c,feet,face,t,air)
		return
	if id=="fan" and c.mode=="battle" and c.bridge.spacing and c.bridge.spacing.frame<=5:
		var idx=[1,1,1,2,2,3][c.bridge.spacing.frame]
		c.draw_set_transform(feet,0,Vector2(face,1))
		var src=Rect2(idx%3*192,idx/3*144,192,144)
		c.draw_texture_rect_region(dress.sheet("offering"),Rect2(-48.5,-69.5,96,72),src,rim())
		c.draw_texture_rect_region(dress.sheet("offering"),Rect2(-48,-69,96,72),src,light())
		c.draw_set_transform(Vector2.ZERO)
		return
	if k in [1,3,6] and not air and id not in ["trial","shade"]:
		var idx=[0,1,2,3,2,1][int(t*4.)%6]
		if moving:idx=[4,5,6,7][int(t*10.)%4]
		var src=Rect2(idx%4*192,idx/4*144,192,144)
		var sheet=dress.sheet({1:"boxer_walk",3:"yanqiu_walk",6:"xuanling_walk"}[k])
		c.draw_set_transform(feet,0,Vector2(face,1))
		c.draw_texture_rect_region(sheet,Rect2(-48.5,-69.5,96,72),src,rim())
		c.draw_texture_rect_region(sheet,Rect2(-48,-69,96,72),src,light())
		c.draw_set_transform(Vector2.ZERO)
		return
	if m==null:
		var alert=.45*(1.-smoothstep(44.,133.,absf(c.r.x-c.cam-x)))
		if c.mode=="talk" and c.who=="铜甲兵俑":alert=smoothstep(.25,.79,c.elapsed)
		sentry.vigil(c,feet,face,t,alert)
	else:
		for j in clampi(tick-data.tick,0,4):m.advance(p)
		data.tick=tick
		var tint:=lead.echo_tint(id,light())
		if m.get("is_atlas_motion"):
			m=m.drawing_pose(p)
			if id=="fan":lead.outfit(m)
			var f:=float(m.facing_scale(int(m.facing)))
			feet+=m.visual_offset
			Weapons.draw_behind(c,p,m,feet,0,f,m.pose_scale,tint)
			c.draw_set_transform(feet,0,Vector2(f,1)*m.pose_scale)
			c.draw_texture(m.texture(),-m.anchor+Vector2(-1,-1),rim())
			c.draw_texture(m.texture(),-m.anchor,tint)
			c.draw_set_transform(Vector2.ZERO)
			Weapons.draw_front(c,p,m,feet,0,f,m.pose_scale,tint,true)
		else:
			var pivot:=Vector2(m.pivot()) if k==3 else Vector2(120,96) if k==2 and m.using_sheet else Vector2(40,58)
			c.draw_texture(m.texture(),feet-pivot+Vector2(-1,-1),rim())
			c.draw_texture(m.texture(),feet-pivot,tint)
			if k==3:Ink.brush(c,p,m,feet)
		if id in ["shade","guard"]:
			lead.eyes(c,id,feet,face,tick)
	c.draw_set_transform(Vector2.ZERO)

const PEOPLE=preload("villagers.gd")
var residents=PEOPLE.new()

const FALL={path=[658,56,197,32],grove=[741,108,202,17],cave=[690,15,220,27]}
const LIGHTS={hall=[[283,59],[638,58],[1000,56],[434,146],[928,141]],room=[[723,31],[65,193]],town=[[26,135],[291,151],[449,149]],shrine=[[523,203],[761,203]],vault=[[642,97],[643,210]],roof=[[92,148],[1190,153]]}
const PROP={letter=0,jade=1,med=2,kite=3,herb=4,gear=5,key=5,board=6,page1=8,page2=8,ledger=8,cache=2,scroll=0}
var layers={}
var brook_time="clear"
func layer(id:String)->Texture2D:
	if id=="roof_mid":return dress.layer("roofline")
	if id.begins_with("path_") and brook_time in ["mistnight","mistred"]:
		return dress.layer(brook_time+id.substr(4))
	if not layers.has(id):layers[id]=load("res://assets/inn/stages/"+id+".webp")
	return layers[id]

func stage(c,room:String,cam:float,t:float,fight:=false,phase:=0.):
	if current!=room:
		cache.clear()
		actors.clear()
		layers.clear()
		dress.layers.clear()
		residents.reset()
		current=room
	c.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	cam=roundf(cam)
	if room in dress.EXTRA:
		var weather=c.r.flags.get("ferry_time",["dusk","night","rain","red"][c.book.memory.loops%4])
		if weather!=dress.season:dress.layers.clear()
		dress.season=weather
		dress.stage(c,room,cam,t)
		return
	if room=="path":
		var moment=c.r.flags.get("brook_time","clear")
		if moment!=brook_time:
			dress.layers.clear()
			brook_time=moment
	if room=="dream":
		c.draw_texture(tex("dream_sky"),Vector2(-cam*.5,0))
		c.draw_texture(tex("dream"),Vector2(-cam,0))
		return
	var tint:=Color.WHITE
	if room=="roof":tint=Color(.71,.85,1.).lerp(Color(1.15,.69,.65),phase)
	if fight:tint*=Color(.82,.83,.85)
	var drift:=roundf((cam-320)*(.006 if room in ["room","hall","shrine","vault"] else .009 if room in ["temple","town","cave"] else .017))
	# Far layer contains only scenery revealed by the traced openings. Distort
	# the water before the bank is composited, never on top of the same pixels.
	if room=="roof":
		moon_sky(c,cam,t,fight,phase)
	else:
		if room=="path" and brook_time in ["mistnight","mistred"]:
			c.draw_texture(dress.layer(brook_time+"_sky"),Vector2(-cam+drift,0),tint)
		c.draw_texture(layer(room+"_far"),Vector2(-cam+drift,0),tint)
	if FALL.has(room) or room=="town":
		currents(c,room,cam,t,drift,tint)
	if room in ["path","grove","town","roof"]:
		breeze(c,cam,t,tint)
	else:
		c.draw_texture(layer(room+"_mid"),Vector2(-cam,0),tint)
		if room=="shrine":
			c.draw_texture(dress.sheet("hollow"),Vector2(513-cam,-1),tint*Color(.81,.82,.84))
			var echo=t-c.opened_at.get("key",-5.)
			if echo<2.2:
				dress.halo(c,Vector2(641-cam,175),29.,Color(1.,.72,.39,.64*sin(echo*PI/2.2)))
	c.draw_texture(layer(room+"_floor"),Vector2(-cam,249),tint)
	if room=="roof":Courtyard.grove(c,cam,t,tint,fight)
	if room=="hall" and not fight:
		var chains:=layer("chains")
		for i in 4:
			var x:float=[283,635,999,1261][i]-cam
			if x< -23 or x>663:continue
			var angle:=.028*sin(1.8*t+i*.81)+.013*sin(2.3*t+i)
			c.draw_set_transform(Vector2(x,0),angle)
			c.draw_texture_rect_region(chains,Rect2(-20,0,40,116),Rect2(i*40,0,40,116),tint)
			c.draw_texture(tex("halo"),Vector2(-72,-30),Color(1,.56,.22,.32+.08*sin(t*4+i)))
			c.draw_set_transform(Vector2.ZERO)
	if room=="hall" and fight:
		for i in 4:
			var x:float=[283,635,999,1261][i]-cam
			c.draw_texture_rect_region(layer("chains"),Rect2(x-20,0,40,116),Rect2(i*40,0,40,116),tint)
	for l in LIGHTS.get(room,[]):
		if room=="hall" and l[1]<100:continue
		var spot:=Vector2(l[0]-cam,l[1])
		c.draw_texture(tex("halo"),spot-Vector2(72,72),Color(.3,1.,1.,.38) if room=="vault" else Color(1,.68,.38,.35+.11*sin(t*4+l[0])))

	if room=="path":dress.bamboo(c,cam,t,brook_time,fight)
	dress.atmosphere(c,room,cam,t,fight)
	if fight:front(c,room,cam,tint)

# The camera zooms about foot level. Inverting only its Y scale would flatten
# the moon. Project a complete sky at its native 3:1 aspect behind the railing.
func moon_sky(c,cam:float,t:float,fight:bool,phase:float):
	var center=Vector2(840.-cam+(cam-320.)*.058,103.)
	var height=368.
	var tint=Color(.84,.94,1.)
	var shift=Vector2.ZERO
	var scale=1.
	if fight:
		var arena=c.bridge.arena
		shift=arena.position
		scale=arena.camera_zoom
		var u=smoothstep(0.,36.,arena.duel.tick)*(1.-arena.chapter_exit)
		center=center.lerp(Vector2(320.+(shift.x-320.*(1.-scale))*.058,110.),u)
		height=lerpf(height,226.+phase*14.,u)
		tint=tint.lerp(Color(.64,.78,.94).lerp(Color(1.,.63,.61),phase),u)
		c.draw_set_transform(Vector2.ZERO)
	var size=Vector2(height*3.,height)
	var at=(center-size*Vector2(.5,.53)).round()
	c.draw_texture_rect(dress.layer("skylight"),Rect2(at,size),false,tint)
	if phase>0. and not c.bridge.arena.debug_suppress_combat_fx:
		dress.halo(c,center,132.,Color(1,.09,.08,phase*(.45+.14*sin(t*3))))
		Signs.glyph(c,2,center,height*.68,phase*.48,t*.08,1.,true)
	if fight:
		var b=c.bridge
		if b.phase>=0 and not b.arena.debug_suppress_combat_fx:
			var f=clampf((b.arena.duel.tick-b.phase)/54.,0.,1.)
			if f<1.:Signs.glyph(c,3,center+Vector2(0,42),105.+140.*f,sin(PI*f)*.73,0.,1.,true)
		c.draw_set_transform(shift,0,Vector2.ONE*scale)

func front(c,room,cam,tint):
	if room in dress.EXTRA:return dress.foreground(c,room,cam)
	c.draw_texture(layer(room+"_front"),Vector2(-clampf(roundf(cam+(cam-320)*.016),0,640),304),tint)

func item(c,n:int,pos:Vector2,size:float):
	c.draw_texture_rect(layer("prop"+str(n)),Rect2((pos-Vector2.ONE*size*.5).round(),Vector2.ONE*size),false)

func paint(c:CanvasItem,room:String,cam:float,t:float,objects:Array,_platforms:Array,actor:Dictionary,flags:Dictionary):
	if room=="path" and flags.get("upper_room")=="path":room="cave"
	cam=roundf(cam)
	stage(c,room,cam,t)
	if room=="dream":return
	dress.life(c,room,cam,t)
	if room=="hall":service(c,cam,t)
	if room=="hall" and c.r.flags.get("afterword","")=="walk":
		dress.stamp(c,"tokens",13,Vector2(448-cam,226),36,light())
	if room=="temple" and actor.has("hero"):locks(c,cam,t,flags)
	for o in objects:
		var x:float=o.x-cam
		if x< -70 or x>710:continue
		var base:=Vector2(x,o.y+c.gallery_offset())
		if o.id=="fan" and room=="roof":
			Courtyard.tea(c,x)
			continue
		if o.type=="npc":
			# Actors yield a little space when approached; the interaction point stays fixed.
			var distance:float=actor.get("x",-100)-o.x
			var separation:=1.-smoothstep(24.,76.,absf(distance))
			var offset:=Vector2(26.*separation,-12.*separation)
			base+=offset
			if o.id=="shade" and c.mode=="talk" and c.r.get("reading",[])==["charm",1]:
				lead.stray.farewell(c,base,1 if distance<0 else -1,c.elapsed)
				continue
			if not CAST.has(o.id):residents.paint(c,o.id,t,Vector2(x+18*separation,264),distance)
			elif not (o.id in ["guard","shade","trial"] and flags.get(o.id,false)):
				person(c,o.id,CAST[o.id],base.x,base.y,1 if actor.get("x",0)>o.x else -1,false,false,t)
			else:dress.object(c,o,Vector2(x,o.y),true,t)
			if o.id=="sword" and absf(distance)<126:
				var hand=base+Vector2(12 if distance<=0 else -12,-42)
				Signs.glyph(c,0,hand,8.,.5*pow(maxf(0.,cos(t*3.)),3.),0.,1.,false,Color(.56,1.,1.6))
			continue
		if o.type=="fox":
			if c.mode=="talk" and c.who=="玄铃" and flags.has("help"):continue
			var awake=flags.has("help")
			var shift=20.*(1.-smoothstep(14.,58.,absf(actor.get("x",0)-o.x)))
			var frame=PEOPLE.sample([[3,19],[4,5],[3,13],[5,6],[3,8]] if awake else [[0,19],[1,7],[2,6],[1,3],[0,6]],t,true)
			if c.mode=="talk" and c.who in ["阿霜","玄铃"]:frame=5 if awake else 2
			var spot=Vector2(x+shift,268)
			c.draw_set_transform(spot,0,Vector2(1.,.17))
			c.draw_circle(Vector2.ZERO,22,Color("181322a0"))
			c.draw_set_transform(spot,0,Vector2(-1. if actor.get("x",0)<o.x else 1.,1.))
			c.draw_texture_rect_region(dress.sheet("frost"),Rect2(-48,-69,96,72),Rect2(frame%3*192,frame/3*144,192,144),light())
			c.draw_set_transform(Vector2.ZERO)
			continue
		var done:bool=flags.has(o.id)
		if C.afterword(c.r):
			done=flags.has({"letter":"turned","echo":"ash","portrait":"ribbon","journal":"checked"}.get(o.id,o.id))
			if o.id=="jade":done=true
		if o.id in ["wind","water","chime","vault"]:
			done=flags.has("seal") or o.id in flags.get("sequence",[])
			if o.id!="vault":continue
		var supplied=dress.object(c,o,base,done,t)
		if not supplied and PROP.has(o.id) and (not done or o.id=="board"):
			var size:=54 if o.id=="board" else 33
			item(c,PROP[o.id],base-Vector2(0,size*.44+4),size)
		if done:continue
		var v:=base-Vector2(0,40+sin(t*3+x*.01)*3)
		if o.id=="tea":v.y=186
		if o.id=="echo" and C.afterword(c.r):v.y=175
		if o.id=="ledger":v.y=162
		if o.id in dress.FOCUS:v.y=dress.FOCUS[o.id]+1.7*sin(t*3.)
		if o.id=="key":v.y=175
		if o.id=="gear":v.x+=19;v.y=164
		if o.id=="painting":v.x-=5;v.y=78
		if o.id=="page1":v.y=166
		dress.halo(c,v,29.,Color(1,.75,.21,.63))
		Signs.glyph(c,0,v,12.+2.*sin(t*3.),.98)
		if o.type=="door" and o.id!="vault":
			c.draw_polyline(PackedVector2Array([v+Vector2(-3,10),v+Vector2(0,13),v+Vector2(3,10)]),Color("ffe8bf"),1.)
	if actor.has("hero"):
		person(c,"hero",actor.hero,actor.x-cam,actor.y,actor.face,actor.moving,actor.air,t)
	front(c,room,cam,Color.WHITE)

# The motion samples the painted cascades, keeping the ledges and the bank fixed.
const CASCADES={
	path=[[598,52,60,89,10],[636,152,57,43,13]],
	grove=[[745,71,30,61,-16],[694,144,41,39,-11]],
	cave=[[673,16,49,68,-4],[681,94,35,67,0],[652,179,41,34,-9]]}
func currents(c,room,cam,t,drift,tint):
	var source=layer(room+"_far")
	var left=roundf(cam-drift)
	for ledge in CASCADES.get(room,[]):
		if ledge[0]+ledge[2]+20<left or ledge[0]-20>left+640:continue
		for i in range(0,ledge[3]-1,2):
			var x=ledge[0]+roundi(float(i)*ledge[4]/ledge[3])
			var y=ledge[1]+i
			var wave=sin(i*.44-t*15.)+sin(i*.23-t*8.)
			var sy=clampi(i+roundi(wave*2),0,ledge[3]-2)
			var col=tint*(.99+.06*wave)
			col.a=.79*sin(PI*i/ledge[3])
			c.draw_texture_rect_region(source,Rect2(x-left,y,ledge[2],2),Rect2(x,ledge[1]+sy,ledge[2],2),col)
	var pools={town=Rect2i(465,224,302,22),path=Rect2i(573,204,210,43),grove=Rect2i(445,213,234,33),cave=Rect2i(583,220,102,11)}
	var pool:Rect2i=pools[room]
	for y in range(pool.position.y,pool.end.y):
		var dx=roundi(sin(y*1.6+t*3.)+sin(y*.45-t*5.)*2.)
		var dst=Rect2(pool.position.x-left,y,pool.size.x,1)
		c.draw_texture_rect_region(source,dst,Rect2(pool.position.x+dx,y,pool.size.x,1),tint)
	for i in 10:
		var u:=fposmod(t*.64+i*.28,1.)
		var origin:=Vector2(pool.get_center().x-left+sin(i*4.)*pool.size.x*.37,pool.position.y+3+i%5*pool.size.y*.15)
		var ripple=PackedVector2Array()
		for k in 19:ripple.append(origin+Vector2.from_angle(TAU*k/18.)*Vector2(15*u,2*u))
		c.draw_polyline(ripple,Color(.78,1,1,.36*(1-u)),1.)

func breeze(c,cam,t,tint):
	# Each section replaces its strip, instead of superimposing a second tree.
	var source=layer(current+"_mid")
	var tips={path=[[314,468,147],[1008,1132,55]],grove=[[330,678,143]],town=[[870,1074,99]],roof=[[316,538,38],[982,1104,79]]}
	var start:=0
	for section in tips[current]:
		var x0:int=section[0]
		var x1:int=section[1]
		var h:int=section[2]
		c.draw_texture_rect_region(source,Rect2(start-cam,0,x0-start,249),Rect2(start,0,x0-start,249),tint)
		start=x1
		if x1<cam or x0>cam+640:continue
		c.draw_texture_rect_region(source,Rect2(x0-cam,h,x1-x0,249-h),Rect2(x0,h,x1-x0,249-h),tint)
		for x in range(x0,x1,3):
			if x-cam< -3 or x-cam>640:continue
			var width:=mini(3,x1-x)
			var u:=float(x-x0)/(x1-x0)
			var sway:=roundi(sin(PI*u)*(sin(t*2.4-x*.022)*1.5+sin(t*4.-x*.05)*.65))
			var sy:=maxi(0,sway)
			c.draw_texture_rect_region(source,Rect2(x-cam,0,width,h),Rect2(x,sy,width,h-sy-mini(0,sway)),tint)
	c.draw_texture_rect_region(source,Rect2(start-cam,0,1280-start,249),Rect2(start,0,1280-start,249),tint)


func service(c,cam,t):
	var beat=fposmod(t+3.,17.)
	var east=beat<8.5
	var local=fposmod(beat,8.5)
	var progress=clampf(local/6.7,0.,1.)
	var x=roundf(lerpf(266.,422.,progress if east else 1.-progress))-cam
	if x< -36 or x>676:return
	var frame=int(local*6.)%6 if local<6.7 else 1
	var dip=sin(PI*clampf((local-6.7)/1.8,0.,1.))
	c.draw_set_transform(Vector2(x,250),0,Vector2(1 if east else -1,1.))
	c.draw_texture_rect_region(dress.sheet("waiter"),Rect2(-48,-69+dip*3,96,72-dip*3),Rect2(frame%3*192,frame/3*144,192,144),light())
	for i in 4:
		var h=fposmod(t*13+i*4,16.)
		c.draw_line(Vector2(17+sin(t*4+h*.35),-40-h),Vector2(18+sin(t*4+h*.35),-43-h),Color(1,.94,.87,.5-h*.03))
	c.draw_set_transform(Vector2.ZERO)

func gate(c,x,y,age):
	var opened=smoothstep(.38,1.65,age)
	var door=layer("gate")
	c.draw_texture(layer("passage"),Vector2(x-41,y-41),Color(.88,.93,1.))
	var width=48.-32.*opened
	for side in [-1,1]:
		var dst=Rect2(x-48 if side<0 else x+48-width,y-48,width,96)
		c.draw_texture_rect_region(door,dst,Rect2(0 if side<0 else 48,0,48,96),Color.WHITE.lerp(Color("859ba2"),opened*.4))
	if age>=0:
		c.draw_texture(tex("halo"),Vector2(x-72,y-72),Color(.15,1.,.92,.28+.43*sin(PI*opened)))
		if age<1.9:
			for j in 27:
				var a=age-j*.031
				if a<0 or a>1.:continue
				var p=Vector2(x+sin(j*11.)*(20.+12.*a),y-35+80*a*a)
				c.draw_line(p,p+Vector2(1,a*4),Color(1,.82,.52,1.-a),1.)

func locks(c,cam,t,flags):
	for id in ["wind","water","chime"]:
		var pos=Vector2({"wind":486,"water":641,"chime":794}[id]-cam,194)
		var lit=flags.has("seal") or id in flags.get("sequence",[])
		var age=t-c.lock_times.get(id,-5.)
		var index=C.STATUES[id]
		var turn=sin(PI*smoothstep(0.,.64,age)) if lit else 0.
		var tone=Color(1.16,1.38,1.32) if lit else Color(.93,.86,.77)
		var glare=[.85,.07,.46][index]
		if not lit:dress.halo(c,pos,38.,Color(1.,.75,.3,glare*.47))
		dress.stamp(c,"tokens",8+index,pos+Vector2(0,24.-turn*2.),54.-turn*9.,tone,54.)
		if not lit:
			var glint=pos+Vector2([-9,0,6][index],[-10,-8,-11][index])
			dress.halo(c,glint,13.,Color(1.,.83,.42,glare))
			Signs.glyph(c,0,glint,5.+9.*glare,.95*glare*(.86+.14*sin(3.*t+index)))
		if lit:
			c.draw_texture(tex("halo"),pos-Vector2(72,72),Color(.33,.96,1.,.63))
			for j in 4:
				var v=Vector2.from_angle(j*PI*.5+t)*21
				dress.stamp(c,"weather",14,pos+v+Vector2(0,5),9,Color("bffce9"))
	gate(c,1154-cam,184,t-c.lock_times.get("seal",-5.) if flags.has("seal") else -1.)
