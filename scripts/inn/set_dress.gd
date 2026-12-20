extends RefCounted
## Chapter-local art, in 640 × 360 design units. Only one environment cached.
const EXTRA=["gallery","inn","kitchen","pass","library","engine","eaves","altar_roof"]
const ROOT="res://assets/inn/scroll/"
const LAMPS={
	"gallery":[[164,59],[387,59],[885,62],[1141,60],[297,190],[1121,163]],
	"inn":[[248,155],[492,156],[675,203],[1057,202],[1237,162]],
	"kitchen":[[222,55],[265,222],[327,224]],
	"library":[[1130,151],[476,196]],
	"engine":[[47,196],[226,201]],
	"eaves":[[174,131],[915,118]],
	"altar_roof":[[61,108],[217,138]]
}
const FOCUS={"painting":129,"page1":146,"scroll":196,"med":212,"bridge":190,"page2":224,"scar":207,"record":192,"tracks":240,"gear":109,"portrait":139,"key":171,"journal":191,"jade":167,"letter":172,"ferry_tea":172,"tea":179,"ledger":159,"catalog":168,"windbell":98,"cistern":188,"coat":142,"steamer":137,"mooring":180,"incense":154,"bamboo_box":94}
const ITEMS={
	"jade":["tokens",4,29],"letter":["tokens",1,31],"journal":["tokens",2,34],
	"tea":["objects",0,26],"ledger":["objects",1,28],
	"brook":["objects",9,45],"bridge":["waymarks",1,58],"scar":["waymarks",9,58],
	"statue":["relics",8,48],"well":["relics",9,36],"key":["tokens",11,31],
	"record":["waymarks",10,48],"tracks":["waymarks",3,26],
	"ridge":["objects",8,42],"altar":["waymarks",11,39],
	"chain":["relics",5,61],"nightlamp":["objects",10,38],
	"altar_fan":["relics",3,32],"scroll":["waymarks",2,50],"windbell":["relics",14,25],
	"ferry_tea":["objects",3,27],"orrery":["relics",6,42],
	"sunset":["objects",2,33],"catalog":["objects",1,25],
	"guard":["relics",10,30],"trial":["relics",10,34],"shade":["relics",11,25]
}
const BAG={
	"med":["objects",12],"qi":["objects",13],"fish":["tokens",13],
	"letter":["tokens",1],"logbook":["tokens",2],"jade":["tokens",0],"cinder":["tokens",3],
	"thread":["tokens",5],"key":["tokens",11],"memory":["relics",7]
}
var sheets:Dictionary={}
var layers:Dictionary={}
var season:String=""

func sheet(id:String)->Texture2D:
	if not sheets.has(id):sheets[id]=load(ROOT+id+".webp")
	return sheets[id]
func layer(id:String)->Texture2D:
	if not layers.has(id):layers[id]=load(ROOT+id+".webp")
	return layers[id]

func stamp(c:CanvasItem,id:String,index:int,feet:Vector2,w:float,tint:=Color.WHITE,h:float=-1.):
	var size=Vector2(w,h if h>0 else w)
	c.draw_texture_rect_region(sheet(id),Rect2((feet-Vector2(size.x*.5,size.y)).round(),size),Rect2(index%4*64,index/4*64,64,64),tint)

func motes(c:CanvasItem,index:int,pos:Vector2,size:float,angle:float,tint:Color):
	c.draw_set_transform(pos.round(),angle)
	stamp(c,"weather",index,Vector2(0,size*.5),size,tint)
	c.draw_set_transform(Vector2.ZERO)

func halo(c,p:Vector2,radius:float,color:Color):
	c.draw_texture_rect(c.world.tex("halo"),Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,color)

func variant(k:String)->String:
	if k!="inn":return k
	return {"day":"day","night":"night","rain":"night","red":"red"}.get(season,"inn")
func stage(c,k:String,cam:float,t:float):
	var key=variant(k)
	var far=layer(key+"_far")
	var sky=layer(key+"_sky")
	var mid=layer(key+"_mid")
	var dx=roundf((cam-320.)*.011)
	var dx2=roundf((cam-320.)*.005)
	var light=Color(.83,.93,1.02) if k=="inn" and season=="rain" else Color.WHITE
	var distant=Color(.67,.77,.86) if k=="inn" and season=="rain" else Color.WHITE
	c.draw_texture(sky,Vector2(-cam+dx,0),distant)
	c.draw_texture(far,Vector2(-cam+dx2,0),distant)
	c.draw_texture(mid,Vector2(-cam,0),light)
	c.draw_texture(layer(key+"_floor"),Vector2(-cam,249),light)
	for spot in LAMPS.get(k,[]):
		if k=="inn" and season=="day":continue
		if spot[0]-cam< -52 or spot[0]-cam>692:continue
		var p=Vector2(spot[0]-cam,spot[1])
		halo(c,p,58,Color(1.,.54,.16,.4+.08*sin(t*5.3+spot[0])))
	match k:
		"kitchen":
			for x in [264,327]:
				stamp(c,"weather",4+int(t*8+x)%4,Vector2(x-cam,226),19)
			for i in 3:
				var u=fposmod(t*.53+i*.34,1.)
				stamp(c,"weather",9,Vector2(241-cam+13*sin(t+i),142-53*u),57,Color(1,.9,.78,.56*sin(PI*u)))
		"library":
			stamp(c,"weather",9,Vector2(477-cam+sin(t)*5,196),75,Color(.5,1.,.92,.25+.16*sin(t)))
			if c.r.flags.has("incense"):halo(c,Vector2(482-cam,193),60,Color(.3,1.,.91,.61))
		"engine":
			var hub=Vector2(725-cam,99)
			var active=c.r.flags.has("orrery")
			halo(c,hub,123,Color(.52,1.,.68,(.6 if active else .22)+.11*sin(t*3)))
			for j in 5:
				var point=hub+Vector2.from_angle(t*(1.33 if active else -.44)+j*TAU/5.)*Vector2(83,29)
				stamp(c,"weather",14,point,25,Color("afffba"))
		"pass":
			var x=416-cam
			stamp(c,"relics",12,Vector2(x,169),96,Color(.77,.81,.83),62.)
			for j in 4:
				var u=fposmod(t*.94+j*.25,1.)
				stamp(c,"weather",10,Vector2(1041-cam+29*sin(j*4.),168-12*u),64,Color(1,1,1,.68*sin(PI*u)))
			for f in [[1000,44,62,106],[990,184,72,122],[644,220,35,76]]:
				if f[0]-cam>640 or f[0]+f[2]<cam:continue
				for i in 6:
					var u=fposmod(t*.92+.16*i,1.)
					var x0=f[0]-cam+f[2]*.52+15*cos(i*5.)-u*17.
					stamp(c,"weather",9,Vector2(x0,f[1]+f[3]*u),21,Color(.91,.99,1,.62*sin(PI*u)),56)
		"inn","eaves":
			for j in 9:
				var u=fposmod(t*.61+j*.17,1.)
				var x=692+sin(j*4.)*190 if k=="eaves" else 832+cos(j*4.)*116
				var y=(216 if k=="eaves" else 178)+j%4*5
				stamp(c,"weather",11,Vector2(x-cam,y),15+u*31,Color(1,1.,.91,.53*sin(PI*u)),9)
		"altar_roof":
			halo(c,Vector2(754-cam,113),232,Color(1,.12,.13,.45+.09*sin(t*2)))
	atmosphere(c,k,cam,t,false)

func atmosphere(c,k:String,cam:float,t:float,fight:bool):
	var breeze=k in ["path","grove","pass","cave","inn","gallery","eaves","altar_roof","roof","town","temple"]
	var code=0 if k in ["path","pass","cave"] else 3 if k in ["grove","inn","gallery","town"] else 2
	if k in ["engine","vault","path","pass","grove","cave","roof","altar_roof","eaves","temple"]:
		for i in 3:
			var x=wrapf(i*427.+t*10-cam*.94,-179.,1101.)
			var y=156+29*sin(i*7.+t*.25) if k=="pass" else 218+i*11
			var col=Color("ffacb6" if k in ["roof","altar_roof"] else "cdeeff",.09 if fight else .22)
			c.draw_texture_rect(sheet("haze"),Rect2(x-202.,y-80.,411,89),false,col)
	if k=="inn" and season=="rain":
		rain(c,t,cam)
	for j in (10 if fight else 17):
		var x=fposmod(j*197.+t*(14+j%8)+sin(j+t*.9)*17-cam*1.13,698.)-29.
		var y=fposmod(j*41.+t*(17+j%13 if breeze else -7.),349.)-8.
		if fight and y>155:continue
		if breeze:
			var i=1 if code==0 and j%4==0 else code
			if k in ["roof","altar_roof"] and j%6==0:i=13
			motes(c,i,Vector2(x,y),7+j%5,t*(.8+.1*(j%6))+j,Color(1,1,1,.56+.2*sin(t+j)))
		elif k!="room" or j%2==1:
			stamp(c,"weather",15 if k=="temple" else 14,Vector2(x,y),11+j%6,Color(1,.92,.69,.35+.21*sin(t+j)))
	if k in ["temple","shrine"]:
		for i in 3:stamp(c,"weather",15,Vector2(fposmod(i*271+t*26-cam,850.)-63,269),83,Color(1,.85,.65,.24),30)

func rain(c,t:float,cam:float):
	for i in 82:
		var u=fposmod(t*1.22+i*.872,1.)
		var p=Vector2(fposmod(i*174.37-u*35.-cam,664.)-12,u*324.)
		c.draw_line(p,p+Vector2(-1,10),Color(.81,.91,1.,.39))
		if u>.91:stamp(c,"weather",11,p+Vector2(0,4),18,Color(1,1,1,.44),5)

func foreground(c,k:String,cam:float):
	var v=clampf(roundf(cam+(cam-320.)*.023),0,640)
	c.draw_texture(layer(variant(k)+"_front"),Vector2(-v,304),Color(.83,.93,1.02) if k=="inn" and season=="rain" else Color.WHITE)

func object(c,o,p:Vector2,done:bool,t:float):
	var k=o.id
	var feet=p-Vector2(0,7)
	if k=="painting":
		stamp(c,"waymarks",0,Vector2(p.x-9,109),51,Color(.89,.84,.81))
		var dust=.29*pow(maxf(0.,sin(t*1.95)),4.)
		halo(c,Vector2(p.x-4,76),16,Color(.8,1.,.99,dust))
		return true
	if k=="page1":
		# The scenic scroll is already on its stand in the pavilion.
		var spread=t-c.opened_at.get(k,-8.)
		if not done or spread<.97:
			var a=1. if not done else 1.-smoothstep(.03,.97,spread)
			halo(c,Vector2(p.x,170),56,Color(1.,.66,.13,a*(.5+.16*sin(t*3.))))
			for i in 5:
				var v=fposmod(t*.61+i*.21,1.)
				stamp(c,"weather",14,Vector2(p.x+32.*sin(i*11.+v*.2),170.-25.*v),11,Color(1.,.92,.63,a*sin(PI*v)))
		return true
	if k in ["med","page2"]:
		var age=t-c.opened_at.get(k,-20.)
		var opened=done and age>.16
		var width=46 if k=="med" else 39
		var where=Vector2(p.x,261 if k=="med" else 269)
		c.draw_set_transform(where,0.,Vector2(1.,.19))
		c.draw_circle(Vector2.ZERO,width*.57,Color("0d102477"))
		c.draw_set_transform(Vector2.ZERO)
		var tile=(4 if k=="med" else 6)+int(opened)
		stamp(c,"waymarks",tile,where,width,c.world.light())
		if opened and age<.89:halo(c,where-Vector2(0,15),33.,Color(.98,.78,.34,.7*sin((age-.16)*PI/.73)))
		return true
	if k in ["cache","bamboo_box"]:
		var opened=done and t-c.opened_at.get(k,-20.)>.16
		var size=29 if k=="bamboo_box" else 42
		if k=="bamboo_box":feet.y=p.y+1
		stamp(c,"objects",(6 if k=="cache" else 4)+int(opened),feet,size,c.world.light())
		return true
	if k=="portrait":
		var echo=c.r.flags.get("afterword","")=="walk" or c.book.memory.thread
		var art=sheet("hung_redpainting" if echo else "hung_oldpainting")
		c.draw_polyline(PackedVector2Array([Vector2(p.x-32,143),Vector2(p.x,127),Vector2(p.x+32,143)]),Color("d5b277"))
		c.draw_rect(Rect2(p.x-43,141,86,54),Color("3b211f"))
		c.draw_rect(Rect2(p.x-41,143,82,50),Color("bd8755"),false)
		c.draw_texture_rect(art,Rect2(p.x-39,146,78,44),false)
		return true
	if k=="gear":
		var wake=c.r.flags.has("watchman") or c.who in ["守夜","镇界一号"] and c.mode=="talk"
		var light=1. if wake else .48*(1.-smoothstep(22.,185.,absf(p.x-(c.r.x-c.cam))))
		var pos=Vector2(p.x+29,260)
		c.draw_set_transform(pos,0,Vector2(1.,.19))
		c.draw_circle(Vector2.ZERO,49,Color("050918b3"))
		c.draw_set_transform(Vector2.ZERO)
		c.draw_texture_rect(sheet("shouye"),Rect2(pos-Vector2(50,152),Vector2(100,152)),false,Color(.65,.75,.87).lerp(Color(1.09,1.14,1.22),light))
		var lamp=pos-Vector2(10,96)
		halo(c,lamp,32.+light*24.+sin(t*3)*4.,Color(.13,.86,1.,.31+.57*light))
		if wake:
			for j in 8:
				var u=fposmod(t*.32+.45*j,1.)
				stamp(c,"weather",14,lamp+Vector2(11.*sin(j*33.+t+u*4.),8.-38.*u),7.,Color(.32,1.,1.,sin(u*PI)))
		return true
	if k=="echo":
		if c.r.flags.get("afterword","")=="walk":
			if not done:stamp(c,"tokens",3,Vector2(p.x,198),18.)
			return true
		var n={"梦未醒":15,"又一次":13,"故人不识":15}.get(c.book.memory.get("last",""),15)
		if not done:stamp(c,"relics" if c.book.memory.get("last","")=="梦未醒" else "objects",n,feet,23)
		return true
	if k not in ITEMS:return false
	if k in ["key","tea","jade","letter","journal"] and done:return true
	if k=="key":return true
	if k=="jade":feet=Vector2(p.x+2,189)
	if k=="bridge":feet.y=253
	if k=="scar":feet.y=250
	if k in ["scroll","record"]:feet.y=256
	if k=="tracks":feet.y=276
	if k=="altar":feet.y=264
	if k=="letter":
		c.draw_set_transform_matrix(Transform2D(Vector2(.99,-.15),Vector2(.04,.61),Vector2(p.x,196))*Transform2D(PI*.5,Vector2.ZERO))
		stamp(c,"tokens",1,Vector2(0,18),34.,c.world.light())
		c.draw_set_transform(Vector2.ZERO)
		return true
	if k=="journal":feet=Vector2(p.x-8,218)
	if k=="chain" and c.r.flags.has("seal"):return true
	var spec=ITEMS[k]
	if k=="tea":feet=Vector2(p.x-4,210)
	if k=="ledger":feet=Vector2(p.x+9,187)
	if k=="orrery":feet.y-=7+sin(t*2.)*2
	if k=="orrery" and done:
		halo(c,feet-Vector2(0,22),61,Color(.41,.94,1,.52))
	if k=="windbell":return true
	if k=="ferry_tea":feet=Vector2(p.x+17,206)
	if k=="catalog":feet=Vector2(p.x-9,200)
	if k=="chain":feet=Vector2(p.x+24,244)
	if k=="shrine_lamp":return true
	if k in ["altar","nightlamp","well"]:
		halo(c,feet-Vector2(0,16),52,Color(1,.73,.31,.42+.12*sin(4*t)))
	var tint=c.world.light()
	if k=="scar":tint*=Color(.62,.6,.72)
	if k in ["scroll","record","bridge","tracks","altar","ridge","scar"]:
		c.draw_set_transform(feet-Vector2(1,1),0.,Vector2(1.,.2))
		c.draw_circle(Vector2.ZERO,spec[2]*.54,Color("130d1f7a"))
		c.draw_set_transform(Vector2.ZERO)
	stamp(c,spec[0],spec[1],feet,spec[2],tint)
	return true

# Front-to-back staging. NPCs behind the walk lane have independent, unhurried beats.
const LIFE={
	"hall":[[1,560,249,1]],
	"gallery":[[2,653,259,1]],
	"inn":[[1,438,247,1],[2,725,257,-1],[0,1066,258,1]],
	"kitchen":[[0,650,257,-1]],
	"town":[[2,307,257,1]],
	"library":[[3,403,258,1]],
	"temple":[[3,888,258,1]]
}
const BEATS=[
	[[0,14],[1,4],[2,3],[3,5],[0,8],[1,4],[2,4],[3,5]],
	[[0,17],[1,4],[2,6],[1,4],[3,11],[0,8],[3,9]],
	[[0,24],[1,9],[0,6],[2,19],[3,7],[0,6]],
	[[0,23],[1,6],[2,18],[1,5],[3,11]]
]
func life(c,room:String,cam:float,t:float):
	if not LIFE.has(room):return
	for setting in LIFE[room]:
		var x=setting[1]-cam
		if x< -56 or x>696:continue
		var row=setting[0]
		var pos=Vector2(x,setting[2])
		var time=t*(.8+fmod(float(setting[1]),7.)*.039)+setting[1]*.15
		var frame=c.world.PEOPLE.sample(BEATS[row],time,true)
		c.draw_set_transform(pos,0,Vector2(1,.21))
		c.draw_circle(Vector2.ZERO,15,Color("150d2075"))
		c.draw_set_transform(pos,0,Vector2(setting[3],1))
		var tint=Color(.92,.88,.85) if room in ["hall","kitchen","gallery","library"] else Color(.88,.91,.97)
		if room=="inn" and season in ["red","night","rain"]:tint=Color(.69,.72,.87)
		c.draw_texture_rect_region(sheet("residents"),Rect2(-48,-69,96,72),Rect2(frame*192,row*144,192,144),tint)
		c.draw_set_transform(Vector2.ZERO)

func bamboo(c,cam:float,t:float,k:String,fight:bool):
	if k=="clear":return
	if k=="fog":
		for i in 5:
			var x=wrapf(i*331.1+t*(9.+3.*(i%2))-cam*.82,-360.,1226.)
			var y=47.+i%3*45.+sin(i*4.71+t*.24)*21.
			c.draw_texture_rect(sheet("haze"),Rect2(x-309.,y-43.,630.,157.),false,Color(.87,.94,1.,.18 if fight else .41))
		return
	var red=k=="mistred"
	var glint=Color(1.,.28,.13) if red else Color(.9,1.,.42)
	halo(c,Vector2(163-cam,154),80,Color(1,.31 if red else .61,.21,.42+.09*sin(t*4)))
	if fight:return
	for i in 22:
		var x=wrapf(i*82.+sin(t*.48+i)*17.-cam,-24,1256)
		if x>650.:continue
		var y=112.+(i*72)%121+cos(t*.7+i)*11.
		var light=sin(t*2.+i*1.2)*.45+.49
		halo(c,Vector2(x,y),12.,Color(glint,light*.49))
		stamp(c,"weather",14,Vector2(x,y),11.,Color(glint,light))
