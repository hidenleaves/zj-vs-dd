extends Node2D
## Draws only chapter cues. Coordinates follow the active arena zoom.
var bridge
const Signs=preload("scroll_fx.gd")
const GOLD=Color("ffe697")
const HOT=Color("ff4163")
const JADE=Color("75ffd6")

func _draw():
	if not is_instance_valid(bridge) or bridge.done:return
	var a=bridge.arena
	var tick:int=a.duel.tick
	if bridge.paused:
		draw_rect(Rect2(0,0,640,360),Color("0f102184"))
		_ribbon(GOLD)
		return
	if a.duel.result!="":
		_verdict(a.duel.result=="P1 WINS")
		return
	if bridge.phase>=0 and tick-bridge.phase<54 and not a.debug_suppress_combat_fx:_eclipse(tick-bridge.phase)
	if bridge.banner.text!="":_ribbon(JADE if bridge.warning=="open" else GOLD)
	var used:Dictionary=bridge.used
	if used.has("art") and tick-used.at<52:
		var t:float=(tick-used.at)/52.
		var text:String=bridge.Arts.ALL[used.art].name
		var pt:=Vector2(43,104-4*t)
		var opacity:=1.-smoothstep(.6,1.,t)
		draw_string_outline(ThemeDB.fallback_font,pt,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,5,Color("151020",opacity))
		draw_string(ThemeDB.fallback_font,pt,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(JADE,opacity))
	if bridge.id=="guard" and tick<52 and not a.debug_suppress_combat_fx:
		var foe=a.players[1]
		var alpha=sin(PI*tick/52.)
		Signs.glyph(self,12,a.transform*Vector2(foe.x,foe.y+192),69.,.67*alpha,0.,1.,true)
	if bridge.id!="boss" or a.duel.result!="":return
	var b=a.players[1]
	var world:Transform2D=a.transform
	if b.fan_visible_in_flight() and b.fan.back<0:
		# Contrasting leading crescents outside the actual fan; never paint its face.
		var center:=world*Vector2(b.fan.x,280+b.fan.y)
		for i in 3:
			var angle:float=b.fan.ticks*.43+i*TAU/3.
			draw_arc(center,15.*world.get_scale().x,angle,angle+1.23,9,Color("53132c"),3)
			draw_arc(center,15.*world.get_scale().x,angle,angle+1.23,9,GOLD,1)
	if bridge.warning=="":return
	var u:float=bridge.fill
	var tint:=JADE if bridge.warning=="open" else HOT
	var tip:=Vector2(320,329)
	for side:int in [-1,1]:
		draw_line(tip,tip+Vector2(side*80,0),Color("221526"),4)
		draw_line(tip,tip+Vector2(side*80*u,0),tint,2)
		draw_line(tip+Vector2(side*80*u,-2),tip+Vector2(side*80*u,2),GOLD,2)
	if bridge.warning=="open":return
	if bridge.warning=="fan":
		var axis:=Vector2(b.face,0)
		var start:=world*Vector2(b.x,280+b.y-31)
		var target:=world*Vector2(a.players[0].x,280+a.players[0].y-31)
		for i in range(32,294,13):
			var p:=start+axis*i*world.get_scale().x
			if p.distance_to(target)<33.:continue
			draw_line(p,p+axis*7,Color("200a1e"),3)
			draw_line(p,p+axis*7,Color(GOLD,.85),1)
	else:
		var hero=a.players[0]
		var at:=world*Vector2(hero.x,280+hero.y-29)
		var r:=(47.-11.*u)*world.get_scale().x
		if not a.debug_suppress_combat_fx:
			Signs.glyph(self,2,at,r*3.1,.35+.3*u,tick*.018,1.,true)
		for i in 6:
			var angle:=tick*.024+i*TAU/6.
			var dir:=Vector2.from_angle(angle)
			draw_arc(at,r,angle,angle+.68,10,Color("631639"),3)
			draw_arc(at,r,angle,angle+.68,10,HOT,1)
			draw_line(at+dir*r,at+dir*(r+6.),GOLD,2)

func _ribbon(c:Color):
	var half:=clampf(bridge.banner.get_theme_font("font").get_string_size(bridge.banner.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x*.5+33,95.,281.)
	var y:float=bridge.banner.position.y-3.
	var style=1 if c==JADE else 2 if bridge.id=="boss" and not bridge.paused else 0
	var panel=bridge.get_parent()
	if panel.get("world")!=null:
		var silk=panel.world.dress.sheet("silk"+str(style))
		draw_texture_rect(silk,Rect2(320.-half,y,half*2,31 if style==0 else 27),false,Color(1,1,1,.96))
	else:draw_rect(Rect2(320.-half,y,half*2,27),Color("140e1edc"))

func _eclipse(tick:int):
	var t:=float(tick)/54.
	var arc:=sin(PI*t)
	for side:int in [-1,1]:
		var x:=320.+320.*side
		Signs.glyph(self,6,Vector2(x-side*13.,134.+t*110.),186.,arc*.85,-side*1.4,side,true)
		for i in 6:
			var pos:=Vector2(x-side*fposmod(i*39.+t*132.,142.),fposmod(i*72.-t*230.,360.))
			Signs.glyph(self,0,pos,14.+6.*cos(t*5.+i),arc*.81,t*3.+i,1.,false,Color(1.,.53,.44))
	draw_rect(Rect2(0,0,640,8*arc),Color("120f1b"))
	draw_rect(Rect2(0,360-8*arc,640,8*arc),Color("120f1b"))

func _verdict(win:bool):
	var t:=float(bridge.outro)
	var u:=smoothstep(0.,13.,t)
	var tint:=GOLD if win else Color("ffad94")
	draw_rect(Rect2(0,0,640,360),Color("110e1b",.36*u))
	# Keep the ground and both silhouettes unobstructed, even after a corner KO.
	var y:=122.-9.*u
	var scale=1.+.09*(1.-u)
	var size=Vector2(325.,90. if win else 75.)*scale
	var name="cranes" if win else "embers"
	if not has_meta(name):set_meta(name,load("res://assets/inn/scroll/"+name+".webp"))
	var top=Vector2(320.,y)-size*Vector2(.5,.61 if win else .5)
	draw_texture_rect(get_meta(name),Rect2(top.round(),size.round()),false,Color(1,1,1,u))
	var title:="胜" if win else "惜败"
	var sub:="扇骨折，古钟鸣" if win and bridge.id=="boss" else "再入残梦" if bridge.id=="boss" else "切磋已毕" if bridge.id=="spar" else "心有所悟" if win else "调息后可再战"
	var text_font=bridge.banner.get_theme_font("font")
	draw_string(text_font,Vector2(0,y+10),title,HORIZONTAL_ALIGNMENT_CENTER,640,26,Color(tint,u))
	draw_string_outline(text_font,Vector2(0,y+55),sub,HORIZONTAL_ALIGNMENT_CENTER,640,13,6,Color("110d18",u))
	draw_string(text_font,Vector2(0,y+55),sub,HORIZONTAL_ALIGNMENT_CENTER,640,13,Color("ffe5bc",u))
	var u_out=smoothstep(40.,57.,t)
	draw_rect(Rect2(0,0,640,360),Color("100e19",u_out))
	if win and bridge.id!="boss" and not bridge.arena.debug_suppress_combat_fx:
		preload("postmark.gd").stamp(self,15,Vector2(320,139),36.+30.*u_out,u_out)
