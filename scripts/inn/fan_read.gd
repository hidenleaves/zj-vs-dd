extends Node2D
## Draws only chapter cues. Coordinates follow the active arena zoom.
var bridge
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
	if bridge.phase>=0 and tick-bridge.phase<54:_eclipse(tick-bridge.phase)
	if bridge.banner.text!="":_ribbon(JADE if bridge.warning=="open" else GOLD)
	var used:Dictionary=bridge.used
	if used.has("art") and tick-used.at<52:
		var t:float=(tick-used.at)/52.
		var text:String=bridge.Arts.ALL[used.art].name
		var pt:=Vector2(43,104-4*t)
		var opacity:=1.-smoothstep(.6,1.,t)
		draw_string_outline(ThemeDB.fallback_font,pt,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,5,Color("151020",opacity))
		draw_string(ThemeDB.fallback_font,pt,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(JADE,opacity))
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
	var tip:=Vector2(320,85)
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
		for i in 6:
			var angle:=tick*.024+i*TAU/6.
			var dir:=Vector2.from_angle(angle)
			draw_arc(at,r,angle,angle+.68,10,Color("631639"),3)
			draw_arc(at,r,angle,angle+.68,10,HOT,1)
			draw_line(at+dir*r,at+dir*(r+6.),GOLD,2)

func _ribbon(c:Color):
	var half:=clampf(ThemeDB.fallback_font.get_string_size(bridge.banner.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x*.5+23,75.,258.)
	for side:int in [-1,1]:
		var x:=320.+side*half
		draw_colored_polygon(PackedVector2Array([Vector2(320,59),Vector2(x,59),Vector2(x-side*9,72),Vector2(x,85),Vector2(320,85)]),Color("140e1edc"))
		draw_line(Vector2(320,59),Vector2(x,59),Color(c,.75))
		draw_line(Vector2(x-side*3,65),Vector2(x-side*8,72),c,2)
		draw_line(Vector2(x-side*8,72),Vector2(x-side*3,79),c,2)

func _eclipse(tick:int):
	var t:=float(tick)/54.
	var arc:=sin(PI*t)
	var c:=Color("fb453e",.7*arc)
	for side:int in [-1,1]:
		var x:=320.+320.*side
		var w:=side*arc
		for j in 10:
			var pt:=Vector2(x,36.*j)
			draw_colored_polygon(PackedVector2Array([pt,pt+Vector2(-w*(18+18*sin(1.8*j)),22),pt+Vector2(0,74)]),c)
		for i in 14:
			var pos:=Vector2(x-side*fposmod(i*39.+t*132.,185.),fposmod(i*72.-t*230.,360.))
			var v:=Vector2.from_angle(i+t*5.)*6.
			draw_colored_polygon(PackedVector2Array([pos+v,pos+v.orthogonal()*.58,pos-v*.83,pos-v.orthogonal()*.3]),c)
	draw_rect(Rect2(0,0,640,11*arc),Color("120f1b"))
	draw_rect(Rect2(0,360-11*arc,640,11*arc),Color("120f1b"))

func _verdict(win:bool):
	var t:=float(bridge.outro)
	var u:=smoothstep(0.,14.,t)
	var shade:=Color("110e1b",.39*u)
	var tint:=GOLD if win else Color("f19187")
	draw_rect(Rect2(0,0,640,360),shade)
	var y:=147.
	for side:int in [-1,1]:
		for i in 9:
			var x:=320.+side*(141.+26.*sin(i*3.44))*u
			var h:=y-35.+i*8.
			draw_colored_polygon(PackedVector2Array([Vector2(320,h),Vector2(x,h-3.),Vector2(x-side*30*u,h+7),Vector2(320,h+9)]),Color("120f1dec"))
		draw_line(Vector2(320,y+26),Vector2(320.+side*121*u,y+26),tint,1)
		for i in 3:
			var p:=Vector2(320+side*(90+12*i)*u,y-7.)
			draw_line(p-Vector2(3,-5),p+Vector2(3,-5),Color(tint,u*.8),3)
	var title:="胜" if win else "惜败"
	var sub:="扇骨折，古钟鸣" if win and bridge.id=="boss" else "再入残梦" if bridge.id=="boss" else "切磋已毕" if bridge.id=="spar" else "心有所悟" if win else "调息后可再战"
	draw_string(ThemeDB.fallback_font,Vector2(0,y+9),title,HORIZONTAL_ALIGNMENT_CENTER,640,30,Color(tint,u))
	draw_string_outline(ThemeDB.fallback_font,Vector2(0,y+45),sub,HORIZONTAL_ALIGNMENT_CENTER,640,13,5,Color("110d18",u))
	draw_string(ThemeDB.fallback_font,Vector2(0,y+45),sub,HORIZONTAL_ALIGNMENT_CENTER,640,13,Color("ffe5bc",u))
	draw_rect(Rect2(0,0,640,360),Color("100e19",smoothstep(40.,57.,t)))
