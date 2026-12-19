extends RefCounted
## Local transients are presentation only; persistent details derive from save flags.
const REFLECTIONS={boxer=1,girl=3,fan=4,sword=5,bell=6,trial=0}
const NAMES={boxer="旧约拳影",girl="画中砚秋",fan="留字扇影",sword="桥上剑影",bell="水中玄铃",trial="守夜旧机"}
const AFTER={guard="残甲",shade="褪去的竹影",trial="夜巡铭牌",kite="半截风筝线",herb="灵草根",jade="窗沿旧痕",cache="空铁匣",page1="残页旧址",page2="空经箱",key="卸下的钟座",gear="已醒的机芯"}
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
	if kind=="npc":
		c.world.residents.greet(id,c.t)
	elif kind=="door" and id=="next" and c.story.GATES.has(c.r.room) and not c.r.flags.has(c.story.GATES[c.r.room]):
		bad=true
		c.music.cue("close")
	elif id in ["water","wind","chime"]:
		bad=not c.r.flags.has("seal") and ["water","chime","wind"][c.r.sequence.size()]!=id
	elif id in ["scar","statue","record","brook","painting"]:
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
	elif obj.id=="fox" and r.flags.has("help"):obj.label="痊愈的灵狐"
	elif REFLECTIONS.get(obj.id,-1)==r.hero:obj.label=NAMES[obj.id]

func star(c,p:Vector2,s:float,tint:Color):
	p=p.round()
	c.draw_line(p-Vector2(0,s),p+Vector2(0,s),tint)
	c.draw_line(p-Vector2(s*.68,0),p+Vector2(s*.68,0),tint)
	c.draw_rect(Rect2(p-Vector2.ONE,Vector2(2,2)),Color(Color.WHITE,tint.a))

func paint(c,cam:float):
	var shift=Vector2(roundf(cam),0)
	var t:float=c.t
	var f:Dictionary=c.r.flags
	for obj in c.objects:
		var p=Vector2(obj.x,obj.y)-shift
		if p.x< -90 or p.x>730:continue
		if obj.type=="npc" and REFLECTIONS.get(obj.id,-1)==c.r.hero and not (obj.id=="trial" and f.has("trial")):
			# A second, inverted shadow rising in drops from the reflection.
			var amt=1.-smoothstep(24.,76.,absf(c.r.x-obj.x))
			var base=p+Vector2(23.,-17.)*amt
			for i in 7:
				var u=fposmod(.135*i+t*.56,1.)
				var side=-1 if i%2 else 1
				var a=base+Vector2((17+5*sin(t*2+i))*side,-u*62)
				c.draw_line(a.round(),(a+Vector2(2*side,5)).round(),Color(JADE,sin(PI*u)*.78),2)
			var b=base+Vector2(0,-72+2*sin(t*2))
			c.draw_polyline(PackedVector2Array([b+Vector2(-5,0),b+Vector2(0,6),b+Vector2(5,0)]),JADE,2)
			star(c,b-Vector2(0,3),3,GOLD)
		match obj.id:
			"fox":
				if f.has("help"):
					for i in 5:
						var a=t*1.8+i*TAU/5.
						star(c,p+Vector2(24*cos(a),-32+9*sin(a)),1.9+sin(2*a),Color(JADE,.75))
				else:
					for i in 3:c.draw_rect(Rect2(p+Vector2(8+i*4,-4+i%2*2),Vector2(3,2)),Color("af3532"))
			"board":
				if f.has("board"):
					c.draw_rect(Rect2(p+Vector2(9,-31),Vector2(7,8)),Color("a33622"))
					c.draw_rect(Rect2(p+Vector2(10,-30),Vector2(5,6)),GOLD,false)
			"gear":
				if f.has("gear"):
					for i in 3:
						var v=p+Vector2.from_angle(t+i*TAU/3.)*15-Vector2(0,21)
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
		for i in 8:
			var p=feet-shift+Vector2((i-3.5)*6*u,-sin(PI*u)*(4+i%3*3))
			c.draw_rect(Rect2(p.round(),Vector2(3,1)),Color("f5d5aa",.7*(1-u)))
	if t-focus<.4 and c.near==focus_id and c.mode=="walk":
		for o in c.objects:
			if o.id==focus_id:
				var u=(t-focus)/.4
				star(c,Vector2(o.x,o.y-(73 if o.type=="npc" else 49)-u*8)-shift,4*(1-u),Color(GOLD,1.-u))
	var age:float=t-started
	var src=point-shift
	if age<.8 and kind not in ["npc","fox","bed"]:
		var u=age/.8
		var collected=acquired and f.has(id) and kind in ["box","loot","gear","echo","sign"]
		var color=RED if bad else GOLD if collected else JADE
		var origin=src-Vector2(0,34)
		if collected and c.world.PROP.has(id) and u<.86:
			var a=origin.lerp(Vector2(c.r.x,c.r.y-37)-shift,u)-Vector2(0,51*sin(PI*u))
			c.world.item(c,c.world.PROP[id],a,30*(1.-smoothstep(.62,.86,u)))
		for i in (13 if collected else 6):
			var p=origin+Vector2.from_angle(i*2.4)*(7+25*u)-Vector2(0,32*u)
			star(c,p,2.8*(1-u),Color(color,1-u))
	if t-completed<1.0:
		var u=t-completed
		for i in 12:
			var p=Vector2(c.r.x,c.r.y)-shift+Vector2(cos(i*2.4+u*3)*26,-12-64*u-i%3*6)
			star(c,p,2.6*sin(PI*u),Color(JADE if i%2 else GOLD,sin(PI*u)))
