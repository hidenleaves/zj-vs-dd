extends RefCounted
## Each shot has its own hold, sound marker and focal point, in design pixels.
const START=[
	["dream_tea","「你又迟了。茶都凉了。」",3.4,"pour",451,173],
	["letterdawn","我做了十年信使。碰见一封信，先看封皮、封口、墨迹。",4.6,"paper",394,205],
	["reader","可是这一封……谁把我的名字写了两遍？",3.8,"",327,140]
]
const BREAK=[
	["hesitate","「你明明能杀我。为什么每一招，都停在那半寸？」",3.5,"heartbeat",264,151],
	["mercy","「舍不得。」",2.95,"unspoken",454,119],
	["crack","「又断了。」他看着手里半截赤金扇骨，竟然笑了。",3.7,"split",388,204],
	["afterstrike","「沈归。……手给我。」",2.9,"",428,126],
	["leftknot","一绕，一穿，一抽。他把红绳系在我左腕上。",3.7,"twine",331,244],
	["leftknot","「你还记得怎么打这个结。可惜……已经不认得我了。」",4.2,"",344,221],
	["lightsout","镇上的灯一盏接一盏地灭了。",3.1,"bronze",322,151],
	["drop","他按住我的手，把断扇骨送进自己心口。我想挣开，没能挣开。",4.7,"pressure",335,142],
	["hush","「别听。」掌心微凉，钟声隔在了外面。",3.9,"muffled",303,142],
	["hush","「下回早点来。茶要趁热。……那角扇纸，别扔。」",4.6,"",290,148],
	["sliver","他说明天早上我就会忘。可是……我全记得。",4.4,"daybreak",303,174]
]
const EXTRA=[
	["stride_memory","铜壁里，那个人又停了下来。正好三步。",4.25,"paired",414,169],
	["foxrain","我忽然明白了。那夜阿霜的毛是干的。",4.5,"rainfall",415,175]
]
const DEFEAT=[
	["umbrella","雨落了下来。落在扇面上，没落在我身上。",4.2,"rainfall",428,156],
	["umbrella","「疼么？……这一次，换我记着。」",3.8,"",189,152],
	["return","门板卸下，蒸笼掀开。东厢的信还带着雨水。",4.2,"daybreak",323,155]
]

static func sequence(c)->Array:
	if c.mode=="intro":return START
	match c.r.ending:
		"又一次":return DEFEAT
		"故人不识":return EXTRA+BREAK
	return BREAK

static func timecode(seq:Array,time:float)->Array:
	var u=maxf(0.,time)
	for i in seq.size():
		if u<seq[i][2] or i==seq.size()-1:return [i,u]
		u-=seq[i][2]
	return [0,0.]

static func advance(c,_dt):
	var seq=sequence(c)
	var cue=timecode(seq,c.elapsed)
	var shot=seq[cue[0]]
	if c.reel_mark!=cue[0]:
		c.reel_mark=cue[0]
		if shot[3]:c.music.cue(shot[3])
	if cue[0]==seq.size()-1 and cue[1]>shot[2]+1.17:c.skip()

static func still(v,id:String,u:float,anchor:Vector2,amount:float):
	var size=Vector2(640.,360.)
	var c=v.c
	if id=="reader":
		c.world.stage(c,"room",324.-u*10.,c.t)
		v.rect(0,0,640,360,Color("150f1d7a"))
		v.cast.opening(c,u)
		return
	if id=="lightsout":
		extinguish(v,u)
		return
	if id=="return":
		var light=lerpf(.24,1.,smoothstep(.12,2.87,u))
		var hue=Color(.43,.55,.8).lerp(Color.WHITE,light)*light
		hue.a=1.
		var pan=roundf(-47.-u*9.)
		for pair in [["_sky",0],["_far",0],["_mid",0],["_floor",249],["_front",304]]:
			c.draw_texture(c.world.dress.layer("day"+pair[0]),Vector2(pan,pair[1]),hue)
		return
	var art=v.cel(id)
	var dest=Rect2(-anchor*amount,size*(1.+amount))
	if id=="redpainting":
		# The only new mark is at the cuff. Push in just as the innkeeper
		# denies it. Keep the fan and the wrist above the dialogue.
		var drift=.74*smoothstep(.51,3.46,u)
		dest=Rect2(-Vector2(553,348)*drift,size*(1.+drift))
	c.draw_texture_rect(art,dest,false)
	if id=="paperbridge":bridge_guest(c,u)
	if id=="silver":
		var clarity=smoothstep(.33,1.4,u)*(.78+.04*sin(2.1*u))
		var side=1 if c.book.memory.thread else 0
		var pane=Rect2(288,90.66667,144,144)
		c.draw_texture_rect_region(c.world.dress.sheet("glass"),pane,Rect2(216*side,0,216,216),Color(1,1,1,clarity))
		for j in 8:
			var point=Vector2(72.+22.*j+16.*sin(u*.53+j),174.-fposmod(j*57+u*11.,146.))
			c.world.dress.stamp(c,"weather",14,point,7+j%4,Color(.98,.91,.75,.32+.2*sin(u+j)))
	if id=="thirdwatch":
		var page=c.r.get("reading",["chimes",0])[1]
		var warm=smoothstep(.02,.91,c.elapsed) if page==2 else 0.
		var area=Rect2(376,24,106.66667,101.33333)
		c.draw_texture_rect(c.world.dress.sheet("orbit_pale"),area,false,Color(1,1,1,1.-warm))
		if warm>0.:
			c.draw_texture_rect(c.world.dress.sheet("orbit_rouge"),area,false,Color(1,1,1,warm))
			c.world.dress.halo(c,Vector2(461,96),61.,Color(1.,.09,.15,warm*.28))
	preload("pen.gd").write(v,id,dest,u)
	if id in ["umbrella","foxrain"]:c.world.dress.rain(c,u,0.)
	if id in ["hesitate","mercy","stride_memory","crack","afterstrike","hush","tea","drop","bellfox","tend","tiles","westward"]:
		for j in 12:
			var pos=Vector2(fposmod(j*101+u*38,690)-24,fposmod(j*31+u*34,315))
			var n=0 if id in ["tend","bellfox"] else 3 if id in ["stride_memory","westward","tiles"] else 13 if id in ["hesitate","mercy","crack","afterstrike","hush","drop"] else 2
			c.world.dress.motes(c,n,pos,7+j%8,j+u*1.6,Color(1,.92,.82,.56))
	if id in ["sliver","letterdawn","jadejoined","cakes","emptybell","warden","thirdwatch","lamplit"]:
		var light={"sliver":[458,118],"letterdawn":[388,188],"jadejoined":[316,176],"cakes":[433,147],"emptybell":[409,220],"warden":[382,173],"thirdwatch":[190,161],"lamplit":[529,166]}[id]
		var p=dest.position+Vector2(light[0],light[1])*(1.+amount)
		var tint=Color(.22,.81,1.,.51) if id=="warden" else Color(1.,.74,.35,.19 if id in ["letterdawn","cakes","sliver"] else .36)
		c.world.dress.halo(c,p,58.+8.*sin(u*4.),tint)
		for j in 6:
			var g=p+Vector2(33.*sin(j*3.14+j*.38+u*.38),25.-fposmod(j*21+u*6.,64.))
			c.world.dress.stamp(c,"weather",14,g,10+j%4,Color(tint,.19+.18*sin(u+j*3.33)))

# Keep each house with the lights directly reflected below it. Scenery
# stays put when the last light on the bridge goes out.
const BANKS=[
	[0,144,459,87,.59],[459,144,204,87,.4],[663,144,297,87,.78],
	[0,231,258,87,1.12],[258,231,141,87,.94],[399,231,123,87,.86],
	[522,231,135,87,1.02],[657,231,114,87,1.21],[771,231,189,87,1.41],
	[0,318,216,90,1.5],[216,318,168,90,1.36],[384,318,135,90,1.71],
	[519,318,108,90,1.75],[627,318,120,90,1.54],[747,318,213,90,1.86],
	[0,408,285,132,2.06],[285,408,174,132,2.3],[459,408,198,132,2.48],
	[657,408,123,132,2.18],[780,408,180,132,1.98]
]
static func extinguish(v,u:float):
	var c=v.c
	c.draw_texture_rect(v.cel("lightsout"),Rect2(0,0,640,360),false)
	var layer=c.world.dress.layer("lamps")
	for b in BANKS:
		if u<=b[4]:continue
		var area=Rect2(b[0],b[1],b[2],b[3])
		var src=Rect2(area.position-Vector2(0,144),area.size)
		var dst=Rect2(area.position/1.5,area.size/1.5)
		var strength=smoothstep(b[4],b[4]+.23,u)
		c.draw_texture_rect_region(layer,dst,src,Color(1,1,1,strength))

# Ink passes behind the painted stone handrail. At the crest the
# guest turns and waves to the player. Hold that last pose for slow readers.
static func bridge_guest(c,u:float):
	var dress=c.world.dress
	var width=48.
	var walk=clampf((u-.32)/1.92,0.,1.)
	var x=roundf(226.+108.*walk)
	var y=170.+roundf((x-317.)*(x-317.)*.00099)
	var frame=floori(walk*16.)%4
	if walk>=1.:frame=4+mini(4,floori((u-2.24)*4.5))%2
	var alpha=smoothstep(.12,.61,u)
	var src=Rect2(frame%3*96,frame/3*96,96,96)
	c.draw_texture_rect_region(dress.sheet("paperwalk"),Rect2(x-24,y-44,width,width),src,Color(.83,.91,1.08,.94*alpha))
	c.draw_texture_rect(dress.sheet("paperrail"),Rect2(192,144,192,48),false)
	for j in 3:
		var p=fposmod(u*.71+j*.34,1.)
		dress.stamp(c,"weather",11,Vector2(480,277),31.+141.*p,Color(.4,.87,1.,.69*sin(PI*p)),7.+20.*p)
	dress.halo(c,Vector2(480,219),24.,Color(.24,.87,1.,.29+.21*sin(PI*2*u)))
	for j in 8:
		var v=fposmod(j*.34+u*.19,1.)
		dress.motes(c,0,Vector2(137.+163.*v+39.*sin(j+u),26.+v*208.),7.+j%3,u+j,Color(1.,.86,.93,.84*sin(PI*v)))

static func play(v):
	var c=v.c
	var time=c.elapsed
	var seq=sequence(c)
	var cue=timecode(seq,time)
	var i=cue[0]
	var u=cue[1]
	var shot=seq[i]
	var end=i==seq.size()-1
	var held=i>0 and seq[i-1][0]==shot[0]
	var reverse=shot[0] in ["mercy","crack"]
	var duration=shot[2]
	var unit=clampf(u/duration,0.,1.)
	var drift=unit*.044
	var anchor=Vector2(shot[4],shot[5])
	if held:drift+=.044
	still(v,shot[0],u+seq[i-1][2] if held else u,anchor,drift)
	var opening=c.mode=="intro"
	var tag="序　血月残梦" if opening else "雨夜　扇下" if c.r.ending=="又一次" else "五　血月庭院" if not end else "六　枕边红绳"
	v.plaque(1,13,13,144,26,.87)
	v.txt(13,31,tag,12,v.GOLD,144,1)
	v.plaque(1,532,13,94,25,.87)
	v.txt(532,30,"跳过  Esc",11,v.PAPER,94,1)
	for j in 27:v.rect(0,252+j*4,640,4,Color(v.INK,j*.037))
	v.center(322,shot[1],14,Color(v.PAPER,smoothstep(.0,.3,u)))
	for j in seq.size():v.slash(320-seq.size()*9+18*j,341,14,2,v.GOLD if i==j else Color("685849"),1)
	if u<.32 and not held and not reverse:
		for j in 12:
			var fade=1.-smoothstep(0.,.21,u-j*.01)
			v.slash(j*56-28,0,56*fade+27,360,Color(v.INK,fade),27)
	if end and u>duration-.64:
		var f=smoothstep(duration-.64,duration+.19,u)
		v.rect(0,0,640,360,Color(v.INK,f))
		var sign="卷一　·　客栈惊梦" if opening else "枕边红绳" if c.r.ending!="又一次" else "雨中留扇"
		preload("scroll_fx.gd").glyph(c,11,Vector2(320,174),144.,.19*f,0.)
		v.ink(0,187,sign,28,Color(v.GOLD,f),640,1)
