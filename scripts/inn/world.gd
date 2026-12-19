extends RefCounted
## Coordinates are in 640 x 360 design pixels. No combat state is shared.
const Duel=preload("res://scripts/combat/duel.gd")
const Weapons=preload("res://scripts/presentation/equipped_weapons.gd")
const Ink=preload("res://scripts/presentation/fx/ink.gd")
const ROBOT=preload("res://assets/arena/robot.webp")
const FOX=preload("res://assets/characters/xuanling/combo/fox.png")
const CAST={boxer=1,bell=6,fan=4,sword=5,girl=3,shade=3,guard=5,trial=0}
var cache:Dictionary={}
var actors:Dictionary={}
var current:=""
func tex(id:String)->Texture2D:
	if not cache.has(id):
		cache[id]=load("res://assets/inn/world/"+id+".png")
	return cache[id]

const LIGHT={room=Color(1.12,1.01,.89),hall=Color(1.15,.99,.85),town=Color(1.08,.96,.91),path=Color(.93,1.06,.98),grove=Color(.92,.95,1.16),temple=Color(1.06,1.,.93),shrine=Color(1.1,.95,.84),vault=Color(.79,1.06,1.19),cave=Color(.8,1.12,1.08),roof=Color(1.2,.81,.84)}
func light()->Color:
	return LIGHT.get(current,Color.WHITE)
func rim()->Color:
	return Color(2.6,.22,.21,.83) if current=="roof" else Color(.5,1.7,2.,.65) if current in ["vault","cave"] else Color(1.7,1.2,.6,.38) if current in ["hall","room","town"] else Color(.95,1.3,1.3,.38)

func person(c,id:String,k:int,x:float,y:float,face:int,moving:bool,air:bool,t:float):
	var tick:=int(t*60)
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
	var age=t-c.feedback.started
	var reaching=id=="hero" and age>=0 and age<.7 and c.feedback.kind in ["loot","sign","box","fox","gear","stone","echo"]
	if k in [1,3,6] and not air and id not in ["trial","shade"]:
		var idx=[0,1,2,3,2,1][int(t*4.)%6]
		if moving:idx=[4,5,6,7][int(t*10.)%4]
		elif reaching:idx=[8,9,10,10,11,11,8][int(age*10.)]
		elif id=="hero" and c.mode=="talk" and c.feedback.kind=="npc":idx=8
		var src=Rect2(idx%4*64,idx/4*64,64,64)
		var sheet=c.ui.plate({1:"wander",3:"yanqiu",6:"xuanling"}[k])
		c.draw_set_transform(feet,0,Vector2(face,1))
		if k==6:
			var spirit=int(t*9)%5
			c.draw_texture_rect_region(FOX,Rect2(-39,-68+sin(t*3)*2,20,17),Rect2(spirit*80+26,35,23,22))
		c.draw_texture_rect_region(sheet,Rect2(-33,-63,64,64),src,rim())
		c.draw_texture_rect_region(sheet,Rect2(-32,-62,64,64),src,light())
		c.draw_set_transform(Vector2.ZERO)
		return
	if reaching and not moving:feet.y+=roundf(sin(age*PI/.7)*3.)
	if m==null:
		var frame:=Duel.Pixels.robot_frame(p,tick)
		c.draw_set_transform(feet,0,Vector2(face,1))
		c.draw_texture_rect_region(ROBOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),light())
	else:
		for j in clampi(tick-data.tick,0,4):m.advance(p)
		data.tick=tick
		var tint:=Color("382549") if id in ["shade","guard","trial"] else light()
		if m.get("is_atlas_motion"):
			m=m.drawing_pose(p)
			var f:=float(m.facing_scale(int(m.facing)))
			feet+=m.visual_offset
			Weapons.draw_behind(c,p,m,feet,0,f,m.pose_scale,tint)
			c.draw_set_transform(feet,0,Vector2(f,1)*m.pose_scale)
			c.draw_texture(m.texture(),-m.anchor+Vector2(-1,-1),rim())
			c.draw_texture(m.texture(),-m.anchor,tint)
			c.draw_set_transform(Vector2.ZERO)
			Weapons.draw_front(c,p,m,feet,0,f,m.pose_scale,tint)
		else:
			var pivot:=Vector2(m.pivot()) if k==3 else Vector2(120,96) if k==2 and m.using_sheet else Vector2(40,58)
			c.draw_texture(m.texture(),feet-pivot+Vector2(-1,-1),rim())
			c.draw_texture(m.texture(),feet-pivot,tint)
			if k==3:Ink.brush(c,p,m,feet)
		if id in ["shade","guard","trial"]:
			c.draw_line(feet+Vector2(face*3,-44),feet+Vector2(face*11,-46),Color("ff494e"),2)
	c.draw_set_transform(Vector2.ZERO)

const PEOPLE=preload("villagers.gd")
var residents=PEOPLE.new()

const FALL={path=[658,56,197,32],grove=[741,108,202,17],cave=[690,15,220,27]}
const LIGHTS={hall=[[283,59],[638,58],[1000,56],[434,146],[928,141]],room=[[723,31],[65,193]],town=[[26,135],[291,151],[449,149]],shrine=[[523,203],[761,203]],vault=[[642,97],[643,210]],roof=[[92,148],[1190,153]]}
const PROP={letter=0,jade=1,med=2,kite=3,herb=4,gear=5,key=5,board=6,page1=8,page2=8,ledger=8,cache=2,scroll=0}
var layers={}
func layer(id:String)->Texture2D:
	if not layers.has(id):layers[id]=load("res://assets/inn/stages/"+id+".webp")
	return layers[id]

func stage(c,room:String,cam:float,t:float,fight:=false,phase:=0.):
	if current!=room:
		cache.clear()
		actors.clear()
		layers.clear()
		residents.reset()
		current=room
	c.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	cam=roundf(cam)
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
	if fight and room=="roof":
		# Keep the moon in the visible sky when the camera pushes toward the floor.
		var arena=c.bridge.arena
		var z:float=arena.camera_zoom
		var top:float=maxf(0.,floorf(-arena.position.y/z)-1.)
		var start:float=floorf(-arena.position.x/z)-1.
		var span:float=ceilf(640./z)+2.
		var blend=smoothstep(1.,1.48,z)
		var from_x=lerpf(cam+start-drift,535.,blend)
		c.draw_texture_rect_region(layer("roof_far"),Rect2(start,top,span,216.-top),Rect2(from_x,0,lerpf(span,573.,blend),216),tint)
	else:c.draw_texture(layer(room+"_far"),Vector2(-cam+drift,0),tint)
	if FALL.has(room) or room=="town":
		currents(c,room,cam,t,drift,tint)
	if room in ["path","grove","town","roof"]:
		breeze(c,cam,t,tint)
	else:
		c.draw_texture(layer(room+"_mid"),Vector2(-cam,0),tint)
	c.draw_texture(layer(room+"_floor"),Vector2(-cam,249),tint)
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

	if room=="roof" and phase>0:
		c.draw_texture_rect(tex("halo"),Rect2(840-cam+drift-223,-160,446,446),false,Color(1,.09,.06,phase*.76))
	var forest:=FALL.has(room)
	for j in int(19+phase*38):
		var x:=fposmod(j*167.4-cam*1.17+t*15+sin(j+t)*7,680)-20
		var y:=fposmod(j*47+t*(19 if forest or room=="roof" else -9),320)
		if fight and y>169:continue
		var color:=Color("bde576" if forest else "ff4538" if room=="roof" else "ffc47a",.5+.32*sin(j+t*2))
		var v:=Vector2(x,y)
		var w:=Vector2(4*cos(t*3+j),sin(t*4+j)*3)
		c.draw_line(v,v+w,color,2)
		if forest or room=="roof":c.draw_line(v+w,v+w*1.65+Vector2(2,-1),color)
	if fight:front(c,room,cam,tint)

func front(c,room,cam,tint):
	c.draw_texture(layer(room+"_front"),Vector2(-clampf(roundf(cam+(cam-320)*.016),0,640),304),tint)

func item(c,n:int,pos:Vector2,size:float):
	c.draw_texture_rect(layer("prop"+str(n)),Rect2((pos-Vector2.ONE*size*.5).round(),Vector2.ONE*size),false)

func paint(c:CanvasItem,room:String,cam:float,t:float,objects:Array,_platforms:Array,actor:Dictionary,flags:Dictionary):
	if room=="path" and flags.get("upper_room")=="path":room="cave"
	cam=roundf(cam)
	stage(c,room,cam,t)
	if room=="dream":return
	if room=="hall":service(c,cam,t)
	if room=="temple" and actor.has("hero"):locks(c,cam,t,flags)
	for o in objects:
		var x:float=o.x-cam
		if x< -70 or x>710:continue
		var base:=Vector2(x,o.y)
		if o.type=="npc":
			# Actors yield a little space when approached; the interaction point stays fixed.
			var distance:float=actor.get("x",-100)-o.x
			var separation:=1.-smoothstep(24.,76.,absf(distance))
			var offset:=Vector2(23.*separation,-17.*separation)
			base+=offset
			if not CAST.has(o.id):residents.paint(c,o.id,t,Vector2(x,264),distance)
			elif not (o.id in ["guard","shade","trial"] and flags.get(o.id,false)):
				person(c,o.id,CAST[o.id],base.x,base.y,1 if actor.get("x",0)>o.x else -1,false,false,t)
			continue
		if o.type=="fox":
			var i:=int(t*8)%15
			c.draw_texture_rect_region(FOX,Rect2(x-22,241+sin(t*3)*2,44,40),Rect2(i%5*80+26,i/5*64+35,23,22))
		var done:bool=flags.has(o.id)
		if o.id in ["wind","water","chime","vault"]:
			done=flags.has("seal") or o.id in flags.get("sequence",[])
			if o.id!="vault":continue
		if PROP.has(o.id) and (not done or o.id=="board"):
			var size:=54 if o.id=="board" else 33
			item(c,PROP[o.id],base-Vector2(0,size*.44+4),size)
		if done:continue
		var v:=base-Vector2(0,40+sin(t*3+x*.01)*3)
		if o.y<120:v.y=83
		c.draw_texture(tex("halo"),v-Vector2(72,72),Color(1,.83,.43,.32))
		c.draw_line(v-Vector2(0,5),v+Vector2(0,5),Color("ffe193"),2)
		c.draw_line(v-Vector2(4,0),v+Vector2(4,0),Color.WHITE)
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
	var x=roundf(lerpf(342.,821.,progress if east else 1.-progress))-cam
	if x< -36 or x>676:return
	var frame=int(local*10.)%6 if local<6.7 else 1
	var dip=sin(PI*clampf((local-6.7)/1.8,0.,1.))
	c.draw_set_transform(Vector2(x,250),0,Vector2(1 if east else -1,1.))
	c.draw_texture_rect_region(layer("waiter"),Rect2(-30,-58+dip*3,60,60-dip*3),Rect2(frame%3*64,frame/3*64,64,64),light())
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
		var spin=smoothstep(0.,.72,age) if lit else 0.
		c.draw_set_transform(pos,spin*TAU*.375)
		c.draw_texture_rect(layer("prop5"),Rect2(-17,-17,34,34),false,Color.WHITE if lit else Color(.67,.58,.41))
		c.draw_set_transform(Vector2.ZERO)
		if lit:c.draw_texture(tex("halo"),pos-Vector2(72,72),Color(.33,.96,1.,.63))
	gate(c,1154-cam,184,t-c.lock_times.get("seal",-5.) if flags.has("seal") else -1.)
