extends Node2D
## Draws only chapter cues. Coordinates follow the active arena zoom.
var bridge
const GOLD=Color("ffe697")
const HOT=Color("ff4163")
const JADE=Color("75ffd6")

func _draw():
	if not is_instance_valid(bridge) or bridge.done or bridge.paused:return
	var a=bridge.arena
	var tick:int=a.duel.tick
	var used:Dictionary=bridge.used
	if used.has("art") and tick-used.at<52:
		var t:float=(tick-used.at)/52.
		var text:String=bridge.Arts.ALL[used.art].name
		var pt:=Vector2(65,83-4*t)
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
			draw_arc(center,15.,angle,angle+1.23,9,Color("53132c"),3)
			draw_arc(center,15.,angle,angle+1.23,9,GOLD,1)
	if bridge.warning=="":return
	var u:float=bridge.fill
	var tint:=JADE if bridge.warning=="open" else HOT
	var tip:=Vector2(320,107)
	for side in [-1,1]:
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
		var r:=49.-13.*u
		for i in 6:
			var angle:=tick*.024+i*TAU/6.
			var dir:=Vector2.from_angle(angle)
			draw_arc(at,r,angle,angle+.68,10,Color("631639"),3)
			draw_arc(at,r,angle,angle+.68,10,HOT,1)
			draw_line(at+dir*r,at+dir*(r+6.),GOLD,2)
