extends Control
## The decision and its presentation are separate. No timer or animation callback
## may unlock a rematch. Only the final committed curtain tick does so.
const Cast=preload("res://scripts/presentation/entrance_cast.gd")
const D=Cast.D
const R=D.Roster
const S=Cast.S
const Print=preload("res://scripts/presentation/manga.gd")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
const GOLD=preload("res://assets/vfx/painted/victory.webp")
const MARGIN=preload("res://assets/vfx/painted/closing_ink.png")
const NAME=preload("res://assets/vfx/painted/banners.png")
const TITLE=preload("res://assets/vfx/painted/titles.png")
const Speech=preload("res://scripts/presentation/intro_speech.gd")
const VOICE_CUE:=49 # The nameplate starts at 35, the phrase itself at 47.
const Closing=preload("res://scripts/presentation/victory_pose.gd")
var closing:Closing
const WORDS={
	"zj":"任务完成，请求归队。","boxer":"下回，我请你喝茶","xuanling":"走啦，阿霜。",
	"yanqiu":"再接再厉。","xuanyi":"可惜了。",
	"qingya":"风停了。","yanchi":"从我而止。","shenbaiye":"为你默哀。",
	"moqianji":"好样的，悟巧。"}
var speech:=Speech.new()
var cast:=Cast.new()
var age:=0
var side:=-1
var subject:=-1
var id:=""
var caption:=""
var phrase:=""
var detail:=""
var reduced:=false
var from_zoom:=1.
var from_at:=Vector2.ZERO
var to_at:=Vector2.ZERO
var to_zoom:=1.
var hero_left:=true
var start_height:=0
var span:=0

func _ready():
	add_child(speech)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	reset()


func reset():
	hide()
	speech.clear()
	closing=null
	cast.actors.clear()
	cast.motions.clear()
	id=""
	caption=""
	phrase=""
	detail=""
	age=0
	subject=-1
	side=-1


func begin(a):
	reset()
	var d:D=a.duel
	span=d.curtain_duration()
	side=d.winner()
	from_zoom=a.scale.x
	from_at=a.position
	reduced=a.hud.reduced
	if side<0:
		detail="同血出局" if d.clock.timed else "同时倒下"
		show()
		return
	subject=side if d.players[side].health>0 else -1
	detail="时间判胜" if d.clock.timed else "一穿三" if d.relay and d.relay.current(side).kills==3 else ""
	if subject<0:
		# Both active fighters fell but one bench still has a living reserve.
		caption="青队" if side==0 else "赤队"
		phrase="尚有替补"
		hero_left=side==0
		show()
		return
	cast.start(d,0)
	var p=cast.actors[side]
	var live=d.players[side]
	start_height=live.y
	p.support_y=live.support_y
	if not live.grounded:
		p.support_y=0
		for platform in d.platforms:
			if platform.x_from<=p.x and p.x<=platform.x_to and platform.y>=live.y:
				p.support_y=mini(p.support_y,platform.y)
	hero_left=p.x<=(p.right_wall+32)/2
	p.face=1 if hero_left else -1
	p.visual_facing=p.face
	p.direction=p.face
	p.aim_x=p.x+p.face*61
	p.aim_y=p.support_y
	p.umbrella=live.umbrella.duplicate(true)
	p.moves=live.moves.duplicate(true)
	if not live.fan.is_empty():p.fan=live.fan.duplicate(true)
	id=R.character_id(p.kind,p.spirit)
	caption=R.CHARACTER_NAMES[id]
	phrase=WORDS.get(id,"")
	var take:="victory"
	if p.kind==7:
		const Rules = D.Fighter.Moves.RULES.shenbaiye
		var u:Dictionary=p.umbrella
		var night:bool=u.phase==Rules.Phase.YELAN \
				or (u.phase==Rules.Phase.AWAKENING and u.shift>=Rules.NIGHT_CEL) \
				or (u.phase==Rules.Phase.RETURNING and u.shift<Rules.RETURN_CEL)
		p.umbrella.phase=2 if night else 0
		caption+=" · 夜阑" if night else " · 白露"
		if night:
			phrase="你自找的。"
			take="victory_night"
	if p.works:
		p.works.inherit_companion(p,side,live.works)
		if live.works.bird.state!=live.works.Bird.READY:p.works.bird.state=p.works.Bird.BROKEN
		if not p.works.health:
			phrase="回去修修。"
			take="victory_broken"
	# Bind audio and caption to the same frozen winner. A missing variant
	# must stay silent rather than using a line for the wrong form.
	if not phrase.is_empty():
		speech.stream=Cast.Dialogue.recording({id=id,take=take,cue=VOICE_CUE,end=span})
	to_zoom=1.68 if reduced else 2.32 if not p.works else 2.02
	var aim:=182. if hero_left else 458.
	to_at=Vector2(aim-p.x*to_zoom,262.-(280.+p.support_y)*to_zoom)
	# Only the side bays extend beyond a wall. Never pan out of those bays.
	to_at.x=clampf(to_at.x,640.-(p.right_wall+114.)*to_zoom,82.*to_zoom)
	if id in ["boxer","qingya","yanchi","xuanling","moqianji"] \
			or (id=="xuanyi" and p.fan.is_empty()) or (id=="shenbaiye" and p.umbrella.phase==0):
		closing=Closing.new(id,p)
	_pose()
	show()


func _pose():
	var p=cast.actors[subject]
	var m=cast.motions[subject]
	p.state=S.FREE
	p.age=0
	p.y=roundi(lerpf(start_height,p.support_y,smoothstep(0.,24.,age)))
	p.grounded=p.y==p.support_y
	if p.works:
		p.works.bird.pos=p.works.bird.orbit(p,age)
		p.works.bird.t=age
	if p.kind==3:
		m.play_pose(&"victory",p.face)
		return
	if id=="shenbaiye" and p.umbrella.phase==2:Closing.night(m,age)
	if m:m.advance(p)
	if closing and age>=16:closing.close(p,m,age)


func sync(a):
	var next:int=span-a.duel.victory_left
	if next<=age:return
	if age<VOICE_CUE and next>=VOICE_CUE and next-VOICE_CUE<=Cast.Dialogue.MAX_LATE and speech.stream:
		speech.play()
	while age<next:
		age+=1
		if subject>=0:_pose()
	if subject>=0:
		var t:=smoothstep(0.,68.,age)
		if id in ["moqianji","yanchi"] and not reduced:
			t=.15*smoothstep(0.,13.,age)+.56*smoothstep(13.,19.,age)+.29*smoothstep(19.,68.,age)
		a.camera_zoom=lerpf(from_zoom,to_zoom,t)
		a.scale=Vector2.ONE*a.camera_zoom
		a.position=from_at.lerp(to_at,t).round()
		a.camera_x=a.position.x
		a.camera_y=a.position.y
		for bay in a.painted_bays:bay.follow_vertical(a.position.y,a.camera_zoom)
	if age==span:
		speech.clear()
		hide()
	queue_redraw()


func _word(s:String,x:float,y:float,px:int,ink:Color,alpha:float):
	if s=="" or alpha<=.01:return
	var at:=Vector2(roundf(x-119.),roundf(y))
	var font:=Print.face(840 if px>=19 else 655)
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,238.,px,4,Color("101126",alpha))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,238.,px,Color(ink,alpha))


# The winner's stage double replaces both live actors at tick 16. In
# companion shots the change of positions must happen *under* opaque ink.
# Reduced motion keeps the cut, without moving the brush edges.
func _ink_cut():
	if id not in ["moqianji","yanchi"] or subject<0 or age<4 or age>33:return
	var a:=smoothstep(4.,13.,age)*(1.-smoothstep(19.,33.,age))
	var drift:=0. if reduced else 1.-a
	var d:=1. if hero_left else -1.
	# Banner fibres contain partial alpha even in their dark centre. A solid
	# undercoat guarantees identical coverage on both sides of the handoff.
	draw_rect(Rect2(-1,-1,642,362),Color("0b1020",a))
	draw_texture_rect_region(NAME,Rect2(-20.+16.*drift*d,-7,680,374),Rect2(129,61,591,73),Color(1.,1.,1.,a*.83))
	Paint.stamp(self,MARGIN,Vector2i.ONE,0,Rect2(-44.*drift,-25.*drift,640.+88.*drift,360.+50.*drift),a)



func _draw():
	_ink_cut()
	var out:=1.-smoothstep(span-21.,span-1.,age)
	var a:=smoothstep(0.,26.,age)*out
	Paint.stamp(self,MARGIN,Vector2i.ONE,0,Rect2(0,0,640,360),a*.92)
	if side<0:
		Paint.pose(self,TITLE,Vector2i(2,4),5,Vector2(320,144),Vector2(179,89),a)
		_word(detail,320.,214.,14,Print.PAPER,a)
		return
	var x:=472. if hero_left else 168.
	if subject<0:x=320.
	var reveal:=smoothstep(31.,42.,age)
	var lift:=1.-smoothstep(39.,54.,age)
	var mark_size:=137. if reduced else 137.+lift*51.+smoothstep(58.,182.,age)*6.
	var mark:=Vector2(x,125.+lift*6.)
	Paint.pose(self,GOLD,Vector2i.ONE,0,mark,Vector2.ONE*mark_size,reveal*out,1.,-.056)
	var ink:=smoothstep(35.,56.,age)*out
	var shift:=(1.-ink)*(8. if reduced else 39.)*(1. if hero_left else -1.)
	Paint.stamp(self,NAME,Vector2i(1,3),0,Rect2(x+shift-146.,185.,292.,96.),ink)
	var hue:=Print.CYAN if side==0 else Print.CORAL
	_word(caption,x+shift,228.,23,Print.PAPER,ink)
	_word(phrase,x+shift,250.,13,Print.PAPER,ink*smoothstep(47.,65.,age))
	_word(("青方" if side==0 else "赤方")+("   ·   "+detail if detail else ""),x,290.,12,hue,ink)
