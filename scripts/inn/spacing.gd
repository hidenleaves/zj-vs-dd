extends RefCounted
## Stand clear before the duel clock starts. All coordinates are local to the
## same backdrop used by exploration and by the match. No fighter is moved.
const STEPS=24
const CAST={boss="fan",fox="bell",spar="boxer",guard="guard",shade="shade",trial="trial"}
var actor:=""
var start:=Vector2.ZERO
var rival:=Vector2.ZERO
var frame:=0
var queued:Dictionary={}

func open(c,b)->bool:
	actor=CAST.get(b.id,"")
	for o in c.objects:
		if o.id!=actor:continue
		var dx:float=c.r.x-o.x
		var shift:=1.-smoothstep(24.,76.,absf(dx))
		start=Vector2(c.r.x-roundf(c.cam),c.r.y)
		rival=Vector2(o.x-roundf(c.cam)+26.*shift,o.y-12.*shift)
		if actor=="fan":rival=Vector2(o.x-roundf(c.cam)+10.,255.)
		b.arena.hide()
		b.arena.hud.hide()
		b.banner.hide()
		b.sight.hide()
		c.music.cue("jump")
		return true
	return false

func advance(b,keys:Dictionary)->bool:
	if frame>=STEPS:return false
	frame+=1
	if frame>STEPS-5:
		for k in ["jump","burst","attack","ranged","skill","ultimate"]:
			if keys.get(k,false):queued[k]=true
	if frame==STEPS:
		b.arena.show()
		b.arena.hud.show()
		b.sight.show()
		b.banner.show()
		b.get_parent().music.cue("step")
	return true

func ground(c,x:float,height:float):
	c.draw_set_transform(Vector2(x,280.),0.,Vector2(1.,.19))
	c.draw_circle(Vector2.ZERO,20.-height*.14,Color(.09,.05,.13,.57-height*.006))
	c.draw_set_transform(Vector2.ZERO)

func paint(c,b):
	var t=float(frame)/STEPS
	var u=smoothstep(.07,.89,t)
	var v=smoothstep(.14,.91,t)
	var crossing=start.x>rival.x
	var lift=(62. if crossing else 31.)*4.*u*(1.-u)
	var back=12. if actor=="trial" or crossing else 25.
	var hop=back*4.*v*(1.-v)
	var pos=start.lerp(Vector2(b.arena.players[0].x,280),u)-Vector2(0,lift)
	var enemy=rival.lerp(Vector2(b.arena.players[1].x,280),v)-Vector2(0,hop)
	var w=c.world
	var facing=-1 if pos.x>enemy.x else 1
	ground(c,pos.x,lift)
	if hop>.01:ground(c,enemy.x,hop)
	if actor=="trial":
		if hop<=.01:ground(c,enemy.x,0.)
		var stand=14 if v<.49 else 15
		w.sentry.body(c,enemy.round(),-facing,stand if hop>.01 else 2 if v<.5 else 12,Color(1.12,1.22,1.18))
	else:
		w.person(c,actor,w.CAST[actor],enemy.x,enemy.y,-facing,false,hop>.01,c.t)
	var index=88+clampi(int((t-.04)*9.),0,7)
	if t<.04:index=0
	if t>.92:index=16
	w.lead.pose(c,pos,facing,index,w.light(),w.rim())
	if t>=.76 and not b.arena.debug_suppress_combat_fx:
		var k=(t-.76)/.24
		for feet in [pos,enemy]:
			w.dress.stamp(c,"weather",15,Vector2(feet.x,280.),24.+32.*k,Color(1.,.94,.81,.68*(1.-k)),10.+k*3.)
