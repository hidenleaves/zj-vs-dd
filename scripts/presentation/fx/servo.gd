extends RefCounted
## The same hardware is required at every quality. The cylinder extends beneath
## the illustrated end caps. A hit, an echo and the wrist share the contact tip.
const Armor=preload("res://scripts/characters/zj/armor.gd")
const FIST:=Rect2(541,677,70,54)
const BOOT:=Rect2(676,678,56,52)
const ROD:=Rect2(787,688,91,32)
const JOINT:=Rect2(932,678,56,52)

static func piston(c,local:Transform2D,anchor:Vector2,tip:Vector2,art:Color,leg:=false):
	var d:=tip-anchor
	var length:=d.length()
	var sheet:=Armor.sheet()
	var axis:=local*Transform2D(d.angle(),anchor)
	c.draw_set_transform_matrix(axis)
	if length>4.:
		# The collars keep their diameter and only the shaft telescopes.
		if length>=15.:
			c.draw_texture_rect_region(sheet,Rect2(2,-2.5,length-4.,5),Rect2(820,694,25,20),art)
			c.draw_texture_rect_region(sheet,Rect2(-1,-4,10,8),Rect2(787,688,34,32),art)
			c.draw_texture_rect_region(sheet,Rect2(length-10.,-4,10,8),Rect2(844,688,34,32),art)
		else:
			c.draw_texture_rect_region(sheet,Rect2(-1,-3.5,length+2.,7),ROD,art)
	c.draw_texture_rect_region(sheet,Rect2(-4.6,-4.5,9.2,9),JOINT,art)
	if leg:
		c.draw_set_transform_matrix(local*Transform2D(d.angle()*.37,tip))
		c.draw_texture_rect_region(sheet,Rect2(-6,-6,13,12),BOOT,art)
	else:
		c.draw_texture_rect_region(sheet,Rect2(length-7.,-5.5,14,11),FIST,art)
	c.draw_set_transform(Vector2.ZERO)

static func draw_cell(c,where:Transform2D,id:int,dest:Rect2,gain:float):
	if gain<.015:return
	c.draw_set_transform_matrix(where)
	c.draw_texture_rect_region(Armor.volts(),dest,Rect2(id%2*320+4,id/2*320+4,312,312),Color(1,1,1,gain))
	c.draw_set_transform(Vector2.ZERO)

static func capacitor(c,p,quiet:bool):
	var spec:Dictionary=p.moves[5]
	var q:=smoothstep(0,spec.start,p.age)
	var fade:=q*(1.-smoothstep(1.,10.,float(p.age-spec.start)))
	if fade<=0.:return
	var age:=float(p.age)
	if c.cinematic and c.cinematic.phase==&"stop":age+=c.cinematic.age*.45
	var angle:=0. if quiet else age*.055
	var radius:=19.+q*(13. if quiet else 20.)+3.*sin(age*.24)
	var at:=Vector2(p.x-p.face*6,246+p.y)
	var matrix:=Transform2D(angle*p.face,Vector2(p.face,1),0.,at)
	draw_cell(c,matrix,2,Rect2(-radius,-radius,2*radius,2*radius),fade*(.52 if quiet else .91))

static func discharge(c,local:Transform2D,p,frame:int,tip:Vector2,quiet:bool):
	var strong:bool=p.move in [4,5]
	var spec:Dictionary=p.moves[p.move]
	var t:int=p.age-spec.start
	var gain:=1.-smoothstep(0.,5.,float(t-spec.active+1))
	var anchor:=Armor.cuff(frame)
	var distance:=tip.distance_to(anchor)
	var axis:=local*Transform2D((tip-anchor).angle(),anchor)
	var w:=distance+11.
	var h:=minf(18.+float(strong)*11.,distance*.7)
	if p.move==5:h+=7.+2.5*sin(t*1.3)
	if quiet:gain*=.64
	if strong:
		# The point on the painted lance is at 96% of its width.
		draw_cell(c,axis,3,Rect2(-7,-h*.64,w+8.,h*1.25),gain*(.7 if p.move==4 else .94))
	if not quiet or not strong:
		draw_cell(c,axis,0,Rect2(-3,-h*.50,w,h),gain*(.91 if strong else .76))

static func strike(c,p,frame:int,local:Transform2D,tip:Vector2,heel:Vector2,tint:Color):
	var quiet:bool=c.hud.reduced or not GameInput.flash or not MobileDisplay.options.trails
	var fx:bool=not c.debug_suppress_combat_fx and not c.duel.result
	if frame>=48:
		if fx:discharge(c,local,p,frame,tip,quiet)
		if frame in [50,51]:piston(c,local,Armor.ankle(frame),heel,tint,true)
		piston(c,local,Armor.cuff(frame),tip,tint)
	elif fx and p.move in [4,5] and p.age<p.moves[p.move].start:
		var q:=smoothstep(0.,float(p.moves[p.move].start),float(p.age))
		var center:=Vector2(1,-32) if frame==40 else Vector2(15,-29) if frame==23 else Vector2(-7,-24)
		var radius:=4.+(10. if p.move==5 else 5.)*q
		draw_cell(c,local*Transform2D(float(p.age)*.17,center),2,Rect2(-radius,-radius,radius*2,radius*2),q*.85)
		if not quiet:draw_cell(c,local,1,Rect2(center-Vector2(11,6),Vector2(16,12)),q)

static func impact(c,event:Dictionary,age:int,quiet:bool):
	var life:=6. if quiet or event.move==5 else 9.
	if age>=life:return
	var t:=age/life
	var at:=Vector2(event.conductor)+Vector2(0,280)
	var height:=(24. if event.move in [1,2] else 34.)*(.72+.36*sin(PI*t))
	var size:=Vector2(height*1.4,height)
	var sweep:=Transform2D(0.,Vector2(event.side,1.),0.,at)
	draw_cell(c,sweep,1,Rect2(-size*Vector2(.68,.51),size),(1.-smoothstep(.12,1.,t))*(.79 if quiet else 1.))
