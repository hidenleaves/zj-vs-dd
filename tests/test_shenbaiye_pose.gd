extends SceneTree
## Render-only pose audit. Use the painted alpha edge, not a padded atlas rect.
const F = preload("res://scripts/combat/fighter.gd")
const Motion = preload("res://scripts/characters/shenbaiye/motion.gd")
const Rules = Motion.Rules
# Record both actual paint passes, including the separated tassel and
# foreshortened tip during the transition. No display server required.
class Recorder extends "res://scripts/characters/shenbaiye/motion.gd":
	var parts:=[]
	func _stamp(_c:CanvasItem,tex:Texture2D,id:int,at:Vector2,rad:float,size:Vector2,axis:Vector2,alpha:=1.,clip:=1.,top:=1.)->void:
		if tex==weapons and alpha>.01:
			parts.append([id,at*Vector2(facing,1),rad,size,axis,clip,top])

class InkRecorder extends "res://scripts/characters/shenbaiye/silk.gd":
	var marks:=[]
	func _paint(_c:CanvasItem,id:int,at:Vector2,face:int,turn:float,size:Vector2,
			alpha:float,pivot:=MID,part:=Rect2(0,0,1,1))->void:
		if alpha>.015:
			marks.append([id,at*Vector2(face,1),turn,size,pivot,part])

func check_silk()->void:
	var trace:=InkRecorder.new()
	var m:=Motion.new()
	m.silk=trace
	var image:=trace.atlas.get_image()
	check(image.get_size()==Vector2i(576,576),"silk atlas")
	for i in 9:
		var bounds:=image.get_region(Rect2i(i%3*192,i/3*192,192,192)).get_used_rect()
		check(bounds.has_area() and Rect2i(3,3,186,186).encloses(bounds),"silk gutter "+str(i))
	var first:=[]
	for face in [1,-1]:
		var p:=F.new(240)
		p.select(7)
		p.face=face
		p.state=F.State.ATTACK
		var sequence:=[]
		for id in Rules.CHAIN+[6,4]:
			p.move=id
			p.confirmed=false
			for age in range(1,p.moves[id].start+1):
				p.age=age
				m.advance(p)
			trace.marks.clear()
			for rear in [true,false]:trace.attack(null,p,Vector2.ZERO,m.canopy,rear,false)
			check(not trace.marks.is_empty(),"missing attack "+str(id))
			sequence.append(trace.marks.duplicate())
		check(sequence[2][0][1].y>sequence[1][0][1].y+30,"low sweep and upward cut")
		check(sequence[3][0][0]==Motion.Silk.NEEDLE,"closed thrust")
		check(sequence[4].size()==2 and sequence[4][0][5].end.y==sequence[4][1][5].position.y,"wake split")
		check(sequence[5][0][0]==Motion.Silk.FAN,"open finisher")
		if face==1:first=sequence
		else:check(first==sequence,"mirrored umbrella trails")
		for connected in [false,true]:
			p.confirmed=connected
			p.umbrella.target_x=p.x+44*face
			for age in range(12,78):
				p.age=age
				m.advance(p)
				if age not in [20,77]:continue
				trace.marks.clear()
				for rear in [true,false]:trace.attack(null,p,Vector2.ZERO,m.canopy,rear,true)
				check(trace.marks.size()==(2 if connected and age==20 else 0),"confirmed flight only, no low-mode petals")
		var spark:={plum_at=Vector2.ZERO,move=4,strike_index=6,side=face}
		trace.marks.clear()
		trace.impact(null,spark,8,false)
		check(trace.marks.is_empty(),"no stacked flashes between orbit hits")
		spark.strike_index=7
		trace.impact(null,spark,4,false)
		check(trace.marks.back()[0]==Motion.Silk.PLUM,"seventh contact blooms")
		trace.marks.clear()
		trace.impact(null,spark,1,true)
		check(trace.marks.size()==1 and trace.marks[0][0]==Motion.Silk.BURST,"low detail keeps hit core")

var failures:=0
var checks:=0
var edges:={}
var faces:={}
var art:Image

func check(condition:bool, label:String)->void:
	checks+=1
	if condition:return
	if failures<10:printerr("FAIL ",label)
	failures+=1

func edge(cell:int,clip:=1.,top:=1.)->PackedVector2Array:
	var start:=maxi(0,ceili((1.-clip)*188.-.5))
	var end:=mini(188,1+floori(top*188.-.5))
	var key:=[cell,start,end]
	if not edges.has(key):
		var points:=PackedVector2Array()
		var at:=Vector2i(cell%3*192+2,cell/3*192+2)
		for x in 188:
			var high:=188
			var low:=-1
			for y in range(start,end):
				if art.get_pixelv(at+Vector2i(x,y)).a>.5:
					high=mini(high,y)
					low=maxi(low,y)
			if low<0:continue
			for y in [low,high]:points.append((Vector2(x,y)+Vector2(.5,.5))/188.-Vector2(.5,.5))
		edges[key]=points
	return edges[key]

func inspect(m,p,label:String)->void:
	var old:Dictionary=p.umbrella.duplicate(true)
	m.advance(p)
	var c=m.canopy
	var tag:=label+" "+str([p.face,p.move,p.age,m.frame,c.cell])
	check(old==p.umbrella,"read only "+tag)
	check(m.contact_texture().region.end.y<=560 and m.texture().region.end.y<=2016,"contact vs art "+tag)
	m.parts.clear()
	m.draw_weapon(null,Vector2.ZERO,p,true)
	var near_shoulder:bool=m.frame>=224 and m.frame<=231 and c.cell==7 and c.rear
	if near_shoulder:
		check(m.parts.size()==1 and m.parts[0][0]==7,"only silk behind head "+tag)
	m.draw_weapon(null,Vector2.ZERO,p,false)
	if near_shoulder:
		check(m.parts.size()==4 and m.parts[1][0]==15 and m.parts[2][0]==16,"visible shoulder shaft and tassel "+tag)
	var grip_count:=0
	for part in m.parts:
		var anchor:Vector2=part[1]
		var bottom:float=-999.
		for pt in edge(part[0],part[5],part[6]):
			var local:Vector2=(pt+Vector2(.5,.5)-part[4])*part[3]
			bottom=maxf(bottom,anchor.y+local.rotated(part[2]).y)
		check(bottom+p.y<=p.support_y+.5,"part below floor "+tag+" id="+str(part[0])+" y="+str(bottom+p.y))
		if part[0]==4 and part[6]<.99:
			var guard:Vector2=m._grip()+Vector2.UP.rotated(part[2])*Motion.SwordPose.GUARD
			check(guard.distance_to(anchor)<.01,"blade/guard gap "+tag)
		elif part[0] in [4,15] and not m.orbit:
			grip_count+=1
			check(m._grip().distance_to(anchor)<.01,"grip slipped "+tag)
	if not m.orbit:check(grip_count==1,"exactly one held weapon "+tag)
	if m.night or m.transition>=9:return
	faces[c.cell]=true
	var position:Vector2=m._world(Vector2.ZERO,c.center)
	check(position.x==c.center.x*p.face and position.y==c.center.y,"reflected "+tag)
	if not c.airborne:
		check(c.hand.is_equal_approx(m._grip()),"anchored "+tag)
		var cap:Vector2=c.center+Vector2.UP.rotated(c.tilt)*c.size.y*.5
		check(absf(cap.distance_to(c.heel)-Motion.Canopy.ROD)<.01,"shaft stretched "+tag)
		check(absf(cap.distance_to(c.hand)+c.slide-Motion.Canopy.ROD)<.01,"grip outside shaft "+tag)
		check(c.distance-c.size.y*.5>=3.99,"silk over gripping hand "+tag)
		check(absf((c.hub-c.hand).cross(cap-c.hand))<.01,"shaft off axis "+tag)

func sword_sequence(side:int)->void:
	var p:=F.new(240)
	p.select(7)
	p.face=side
	p.umbrella.phase=Rules.Phase.YELAN
	Rules._profile(p.moves,true)
	var m:=Recorder.new()
	inspect(m,p,"night")
	p.state=F.State.GUARD
	for t in 8:inspect(m,p,"cross")
	check(m.sword.cross==1. and m.sword.shift_front,"case in front on guard")
	p.state=F.State.FREE
	for t in 8:inspect(m,p,"release")
	check(m.sword.cross==0. and not m.sword.shift_front,"return case")
	p.state=F.State.ATTACK
	for id in Rules.CHAIN+[4,5,6,8]:
		p.move=id
		var spec:Dictionary=p.moves[id]
		var previous_tip:Vector2=m._grip()+Vector2.UP.rotated(m.angle)*45.
		for t in range(1,spec.end+1):
			p.age=t
			p.confirmed=t>=spec.start
			p.y=-1 if id==11 and t<=8 else 0
			p.grounded=p.y==0
			inspect(m,p,"night strike")
			var tip:Vector2=m._grip()+Vector2.UP.rotated(m.angle)*45.
			check(previous_tip.distance_to(tip)<42.,"blade jump "+str([id,t,previous_tip.distance_to(tip)]))
			previous_tip=tip
			if id==3 and t==4:
				check(m.sword.punch==1.,"scabbard contact")
				check(m.sword.mouth.distance_to(Vector2(14,-37))<.1,"front hand holds the mouth")
			if id==3 and t==8:
				check(absf(m.angle-PI*.5)<.05,"second contact is a level thrust")
				check(m.sword.punch<.5,"case clears blade before thrust")
			if id==3 and t==10:check(m.sword.punch==0.,"case on belt")
			if id==4 and t==54:check(m.frame==207,"no final shadow replay")
	for state in [F.State.STUN,F.State.KO,F.State.DOWN,F.State.RISE]:
		p.state=state
		for i in range(10,0,-1):
			p.lock=i
			inspect(m,p,"night fall")

# Check motion events in both facings. The grip may sit half a pixel
# outside a sleeve, but it must never be in empty space away from the hand.
func check_new_art(source:Image,m)->void:
	check(source.get_size()==Vector2i(2016,2016),"14 by 18 combat sheet")
	check(Motion.ActionCels.GRIPS.size()+64==252,"one grip for each additional cel")
	for i in range(128,252):
		m.frame=i
		var origin:=Vector2i(m._region(i).position)
		var center:=origin+Vector2i(m.pivot()+m._grip())
		var found:=false
		for x in range(-2,3):
			for y in range(-2,3):
				if source.get_pixelv(center+Vector2i(x,y)).a>.5:found=true
		check(found,"empty grip "+str(i))

func travel(side:int,red:bool)->void:
	var p:=F.new(240)
	p.select(7)
	p.face=side
	if red:
		p.umbrella.phase=Rules.Phase.YELAN
		Rules._profile(p.moves,true)
	var m:=Recorder.new()
	var offset:=8 if red else 0
	var seen:={}
	for t in 156:
		m.advance(p)
		seen[m.frame]=true
		check(m.frame>=128+offset and m.frame<136+offset,"idle palette")
	check(seen.size()==8,"full gesture")
	for sense in [1,-1]:
		var last_tip_y:float=m.sword.previous_hand.y-cos(m.sword.direction)*Motion.SwordPose.BLADE
		p.moving=true
		var period:=16 if red else 20
		var order:=[]
		for t in period+2:
			p.x+=side*sense
			inspect(m,p,"footwork")
			if red:
				var reach:=Motion.SwordPose.GUARD+(Motion.SwordPose.BLADE-Motion.SwordPose.GUARD)*m.sword.projection
				var tip_y:float=m._grip().y-cos(m.sword.direction)*reach
				check(absf(tip_y-last_tip_y)<=7.01,"sword start step")
				if t>=9:
					check(tip_y<=-13. and tip_y>=-22. if sense>0 else tip_y<=-48. and tip_y>=-58.,"running blade height")
				last_tip_y=tip_y
			if t>=2 and (order.is_empty() or order.back()!=m.frame):order.append(m.frame)
		check(order.size()==8,"eight strides")
		for i in order.size():check(order[i]==(144 if sense>0 else 224)+offset+i,"stride order")
		p.moving=false
		for t in 6:
			m.advance(p)
			if red:
				var reach:=Motion.SwordPose.GUARD+(Motion.SwordPose.BLADE-Motion.SwordPose.GUARD)*m.sword.projection
				var tip_y:float=m._grip().y-cos(m.sword.direction)*reach
				check(absf(tip_y-last_tip_y)<=7.01,"sword brake step")
				last_tip_y=tip_y
			check((m.frame==128+offset)==(t==5),"brake then stand")

func collapse(side:int,red:bool)->void:
	var p:=F.new(240)
	p.select(7)
	p.face=side
	if red:
		p.umbrella.phase=Rules.Phase.YELAN
		Rules._profile(p.moves,true)
	var m:=Recorder.new()
	var first:=246 if red else 240
	var used:={}
	p.fallen=true
	p.state=F.State.STUN
	p.lock=4
	p.ko_held=true
	for t in 13:
		inspect(m,p,"held for finisher")
		check(m.frame<240,"no early fall")
	p.ko_held=false
	p.grounded=false
	p.y=-32
	for t in 6:
		inspect(m,p,"launched")
		check(m.frame<240,"no airborne sitting")
	p.grounded=true
	p.y=0
	for state in [F.State.DOWN,F.State.RISE]:
		p.state=state
		for t in range(18 if state==F.State.DOWN else 10,0,-1):
			p.lock=t
			inspect(m,p,"land and rise")
			if m.frame>=240:used[m.frame]=true
			if state==F.State.DOWN and t<=5:check(m.frame==first+3,"at rest")
	check(used.size()==6,"full recoil and recovery")

func _initialize():
	check_silk()
	var source:Texture2D=load(Motion.ROOT+"body.png")
	var before:=source.get_image().get_data()
	var m:=Recorder.new()
	check(source.get_image().get_data()==before,"mirror leaves original sheet unchanged")
	check_new_art(source.get_image(),m)
	art=m.weapons.get_image()
	check(art.get_size()==Vector2i(576,1152),"correct atlas")
	for side in [-1,1]:
		travel(side,false)
		travel(side,true)
		collapse(side,false)
		collapse(side,true)
		sword_sequence(side)
		var p:=F.new(240)
		p.select(7)
		p.face=side
		inspect(m,p,"idle")
		check(m.canopy.cell==6 and m.canopy.rear,"open at rest")
		p.moving=true
		for i in 7:inspect(m,p,"run")
		check(m.canopy.cell==9,"partial fold when running")
		p.state=F.State.DASH
		for i in 7:
			p.dash=6-i
			inspect(m,p,"dash")
			if i==3:check(m.canopy.cell==17,"closed through speed peak")
		p.state=F.State.FREE
		p.moving=false
		p.grounded=false
		for i in range(-13,14):
			p.vy=i
			p.y=-100
			inspect(m,p,"jump")
			if i==-10:check(m.canopy.cell==11,"rise")
			if i==11:check(m.canopy.cell==6,"fall")
		p.grounded=true
		p.y=0
		p.vy=0
		p.state=F.State.GUARD
		inspect(m,p,"guard")
		var guard:Vector2=m.canopy.center
		p.state=F.State.BLOCK
		for i in range(9,0,-1):
			p.lock=i
			inspect(m,p,"block")
			if i==8:check(m.canopy.center.y>guard.y and not m.canopy.rear,"absorb low")
		for state in [F.State.STUN,F.State.KO,F.State.DOWN,F.State.RISE]:
			p.state=state
			inspect(m,p,"hurt")
		p.state=F.State.ATTACK
		for id in Rules.CHAIN+[6,4]:
			p.move=id
			p.confirmed=false
			p.umbrella.target_x=p.x+44*side
			if id==6:
				p.grounded=false
				p.y=-52
			else:
				p.grounded=true
				p.y=0
			for t in range(1,p.moves[id].end+1):
				p.age=t
				if id==4 and t==10:p.confirmed=true
				inspect(m,p,"strike")
				if id in Rules.CHAIN and t==p.moves[id].start:
					var hold:float=Motion.Canopy.ROD-m.canopy.slide
					if id in [1,2,3]:check(hold<=34.,"close grip")
					else:check(hold>=44.,"extended grip after step")
				if id==4 and t>=18 and t<=62:
					check(absf(m.canopy.center.x-44.)<=24.01,"compact flight")
				if id==4 and t in [12,76]:
					check(m.canopy.hand.distance_to(m._grip())<4.,"release/catch at palm")
				if id==4 and t==77:check(not m.orbit and m.canopy.cell==6,"catch open")
				if id in [7,10] and t<p.moves[id].start-2 and m.canopy.tilt<.82:
					check(m.canopy.rear,"folded canopy stays behind face")
				check(m.orbit==(id==4 and t>=12 and t<77),"release window")
			if id==4:
				p.confirmed=false
				p.age=22
				inspect(m,p,"guarded flower")
				check(not m.orbit,"no release on block")
		p.state=F.State.GUARD
		for phase in [Rules.Phase.AWAKENING,Rules.Phase.RETURNING]:
			p.umbrella.phase=phase
			var tip:=Vector2.ZERO
			var previous_length:=-1.
			for i in Rules.SHIFT_TICKS:
				p.umbrella.shift=i
				inspect(m,p,"shift")
				var t:=m.transition
				if t==8 or t==9:
					var end:Vector2
					if t==8:
						end=m.canopy.center+Vector2.UP.rotated(m.canopy.tilt)*m.canopy.size.y*.5
					else:
						end=m.sword.mouth+Vector2.DOWN.rotated(m.sword.sheath_angle)*m.sword.sheath_span*(1.-Motion.SwordPose.MOUTH)
					if tip!=Vector2.ZERO:check(tip.distance_to(end)<.05,"folded umbrella and case match")
					tip=end
				if t<9:continue
				var span:float=Motion.SwordPose.BLADE*m.sword.exposed
				if m.sword.projection<1.:
					span=Motion.SwordPose.GUARD+m.sword.projection*(Motion.SwordPose.BLADE-Motion.SwordPose.GUARD)
				if previous_length>0.:check(absf(previous_length-span)<4.,"gradual reveal")
				previous_length=span
				if t<=22:
					var lip:Vector2=m._grip()+Vector2.UP.rotated(m.sword.direction)*span
					check(m.sword.sheathed and lip.distance_to(m.sword.mouth)<.01,"sword clears mouth before turn")
					check(span>=Motion.SwordPose.GUARD,"guard outside case")
	check(faces.size()==10,"all nine views plus closed tip")
	print("SHEN_POSE checks=",checks," faces=",faces.size()," failures=",failures)
	quit(int(failures>0))
