extends RefCounted
const C=preload("chapter.gd")
## Local transients are presentation only; persistent details derive from save flags.
const AFTER={guard="残甲",shade="褪去的竹影",trial="夜巡铭牌",kite="半截风筝线",herb="灵草根",jade="窗沿旧痕",cache="空铁匣",page1="残页旧址",page2="翻过的经箱",key="钟口的空环",gear="守夜"}
const Signs=preload("scroll_fx.gd")
const PRIZE={"med":"med","tea":"fish","key":"key","gear":"memory","ledger":"qi","cache":"qi"}
const MARKS={"echo":11,"jade":10,"fox":15,"gear":8,"orrery":8,"letter":0,"cache":1,"page1":1,"page2":1,"med":1,"herb":3,"wind":6,"chime":5,"water":4,"bamboo_box":13,"incense":9,"silhouette":12,"nightlamp":12,"chain":7,"catalog":14}
const GOLD=Color("ffda85")
const JADE=Color("97ffce")
const RED=Color("ff6b58")
var started:float=-100.
var id: String=""
var kind: String=""
var point:=Vector2.ZERO
var acquired:=false
var bad:=false
var landing:float=-100.
var feet:=Vector2.ZERO
var focus:float=-100.
var focus_id:=""
var completed:float=-100.


func clear():
	started=-100.
	focus=-100.
	focus_id=""
	completed=-100.
	landing=-100.
	kind=""
	id=""

func begin(c,obj):
	started=c.t
	point=Vector2(obj.x,obj.y)
	id=obj.id
	kind=obj.type
	bad=false
	acquired=not c.r.flags.has(id)
	if id in ["ledger","scroll","portrait"]:c.music.cue("paper")
	if kind=="npc":
		c.world.residents.greet(id,c.t)
	elif kind=="door" and id=="next" and c.story.blocked(c.r.room):
		bad=true
		c.music.cue("close")
	elif id in ["water","wind","chime"]:
		bad=not c.r.flags.has("seal") and (not c.r.flags.has("scroll") or c.r.sequence.size()>=3 or C.SEALS[c.r.sequence.size()]!=id)
	elif id=="painting":c.music.cue("copperglint" if not c.r.flags.has("passage") else "open")
	elif id in ["scar","statue","record","brook"]:
		c.music.cue("open")
	elif kind in ["box","gear","loot"] and not acquired:
		c.music.cue("move")

func reward(c,sound:String):
	completed=c.t
	if sound!="":c.music.cue(sound)

func label(obj,r):
	if obj.type!="npc" and not AFTER.has(obj.id) and obj.id!="fox":return
	if not obj.has("original_label"):obj.original_label=obj.label
	obj.label=obj.original_label
	if r.flags.has(obj.id) and AFTER.has(obj.id):obj.label=AFTER[obj.id]
	elif obj.id=="guest" and r.flags.has("ink"):obj.label="桥上人"
	elif obj.id=="fox" and r.flags.has("help"):obj.label="阿霜 · 痊愈"
	elif obj.id=="fox" and r.flags.has("bandage"):obj.label="阿霜 · 包扎"
	elif obj.id=="sword" and r.flags.has("sword"):obj.label="顾长青"
	elif obj.id=="gear" and r.flags.has("watchman"):obj.label="守夜"
	elif obj.id=="bell" and r.flags.has("bandage"):obj.label="玄铃"
	elif obj.id=="fan" and r.flags.has("meeting"):obj.label="玄一"

func star(c,p:Vector2,s:float,tint:Color):
	Signs.glyph(c,0,p,s*2.6,tint.a,0.,1.,false,tint)

func paint(c,cam:float):
	var shift=Vector2(roundf(cam),-c.gallery_offset())
	var t:float=c.t
	var f:Dictionary=c.r.flags
	for obj in c.objects:
		var p=Vector2(obj.x,obj.y)-shift
		if p.x< -90 or p.x>730:continue
		match obj.id:
			"fox":
				if f.has("help"):
					if c.mode=="talk" and c.who=="玄铃":continue
					for i in 5:
						var a=t*1.8+i*TAU/5.
						star(c,p+Vector2(24*cos(a),-32+9*sin(a)),1.9+sin(2*a),Color(JADE,.75))
				else:
					c.world.dress.stamp(c,"weather",14,p-Vector2(0,42),12.,Color(1.,.75,.46,.67))
			"gear":
				if f.has("gear"):
					for i in 3:
						var v=p+Vector2.from_angle(t+i*TAU/3.)*15+Vector2(19,-116)
						star(c,v,3,JADE)
			"child":
				if f.has("child"):
					var kite=p+Vector2(82+8*sin(t),-152+5*sin(t*1.6))
					var hand=p+Vector2(-6+11*c.world.residents.residents.get("child",{}).get("face",1),-43)
					c.draw_polyline(PackedVector2Array([hand,hand.lerp(kite,.45)+Vector2(9,8),kite]),Color("fbe0aba8"))
					c.world.item(c,3,kite,42)
			"guest":
				if not f.has("ink"):
					for j in 3:
						var u=fposmod(t*1.37+j*.32,1.)
						var a=p+Vector2(-18+j*10,-42+26*u*u)
						c.draw_line(a,a+Vector2(0,3*u),Color("a5d1e799"))
			"tracks":
				if f.has("shade"):
					for j in 6:
						var toe=p+Vector2(j*12,(-5 if j%2 else -1))
						c.draw_rect(Rect2(toe,Vector2(4,2)),Color("b54a3abb"))
						for k in 3:c.draw_rect(Rect2(toe+Vector2(3+k%2, k-2),Vector2.ONE),RED)
	if t-landing<.28:
		var u=(t-landing)/.28
		c.world.dress.stamp(c,"weather",15,feet-shift,30.+34.*u,Color(1,1,1,.74*(1.-u)),10.+5.*u)
	if t-focus<.4 and c.near==focus_id and c.mode=="walk":
		for o in c.objects:
			if o.id==focus_id:
				var u=(t-focus)/.4
				star(c,Vector2(o.x,o.y-(73 if o.type=="npc" else 49)-u*8)-shift,4*(1-u),Color(GOLD,1.-u))
	var age:float=t-started
	var src=point-shift
	if age<.8 and kind not in ["npc","bed"]:
		var u=age/.8
		var collected=acquired and f.has(id) and kind in ["box","loot","gear","echo","sign"]
		var color=RED if bad else GOLD if collected else JADE
		var origin=src-Vector2(0,33)
		if id in c.world.dress.FOCUS:origin.y=c.world.dress.FOCUS[id]+13
		if id=="painting":origin=Vector2(src.x-5,78)
		if id in ["wind","water","chime"]:origin.y=186
		if id=="orrery":origin.y=107
		if id in ["wind","water","chime"]:
			Signs.glyph(c,0,origin,48.*sin(u*PI),.87,0.,1.,false,color)
		elif id in MARKS and (acquired or id=="orrery"):
			var kind_id=MARKS[id] if not bad else 7
			var reveal=smoothstep(0.,.4,u)
			var large=id in ["orrery","gear","echo","chain"]
			Signs.glyph(c,kind_id,origin-Vector2(0,9*reveal),lerpf(19.,83. if large else 50.,reveal),sin(u*PI)*.84,-.48*(1.-reveal),1.,false,RED if bad else Color.WHITE)
		if collected and u<.86:
			var at=origin.lerp(Vector2(c.r.x,c.r.y-37)-shift,u)-Vector2(0,51*sin(PI*u))
			var w=28*(1.-smoothstep(.62,.86,u))
			if id in PRIZE:
				var spec=c.world.dress.BAG[PRIZE[id]]
				c.world.dress.stamp(c,spec[0],spec[1],at+Vector2(0,w*.5),w)
			elif c.world.PROP.has(id):c.world.item(c,c.world.PROP[id],at,w)
		for i in (9 if collected else 4):
			var p=origin+Vector2.from_angle(i*2.4)*(7+25*u)-Vector2(0,32*u)
			star(c,p,3.6*(1-u),Color(color,1-u))
	if c.site()=="temple" and c.lock_times.has("seal"):
		var u=clampf((t-c.lock_times.seal)/1.42,0.,1.)
		if u<1.:
			Signs.glyph(c,7,Vector2(1154,181)-shift,66.+58.*u,sin(PI*u),u*.28)
			for x in [481,642,791]:
				Signs.glyph(c,9,Vector2(x,168-23*u)-shift,58.,.77*sin(PI*u))
	if t-completed<1.0:
		var u=t-completed
		for i in 12:
			var p=Vector2(c.r.x,c.r.y)-shift+Vector2(cos(i*2.4+u*3)*26,-12-64*u-i%3*6)
			star(c,p,2.6*sin(PI*u),Color(JADE if i%2 else GOLD,sin(PI*u)))
