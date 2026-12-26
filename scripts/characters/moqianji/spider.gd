extends RefCounted
## 千络 · 一只蜘蛛只喷一次。所有位置均为战斗坐标，时停不推进。
const TAG := "千络 · 缚足"
const THROW := 5
const LAND := 12
const DEPLOY := 19
const AIM := 24
const SPIT := 25
const CATCH := 31
const END := 43
const RUN := 7
const LEAD := 32
const MAX_RUN := LEAD + RUN * (AIM - LAND)
const SILK := 84
const STUN := 120
const DAMAGE := 10
var t := 0
var pos := Vector2i.ZERO
var launch := Vector2i.ZERO
var face := 1
var target := Vector2i.ZERO
var bound_until := 0
var caught := false
var running := false
var debris := 0
const CORE_HEIGHT := 40
const SHATTER := 14

func snapshot() -> Array:
	return [t,pos,launch,face,target,bound_until,caught,running,debris]

func mouth() -> Vector2i:
	return pos + Vector2i(face*11,-9)

func cancel() -> void:
	t=0
	running=false
	caught=false

func exposed() -> bool:
	return t>=THROW and t<=CATCH

func hull() -> Rect2i:
	return Rect2i(pos-Vector2i(20,27),Vector2i(40,27))

func core() -> Rect2i:
	# The raised jade spool is also a target for shoulder-height shots.
	return Rect2i(pos-Vector2i(8,CORE_HEIGHT+8),Vector2i(16,21))

func _touches(box:Rect2i) -> bool:
	return box.has_area() and (box.intersects(hull()) or (t>=LAND and box.intersects(core())))

func _break(cues:Array) -> void:
	cancel()
	debris=SHATTER
	cues.append(["steel",-7.,1.45])

func check_ranged(q,cues:Array) -> void:
	if not exposed():return
	# Check the active hit shapes, never the button or the caster's nominal reach.
	if q.move==8 and not q.contact and _touches(q.strike()):
		_break(cues)
		return
	if q.ink.is_empty():return
	var pool:Rect2i=q.ink_box()
	if not pool.has_area():return
	if _touches(pool):
		_break(cues)
		return
	if q.ink.swapped and q.ink.age>=q.ink.again:
		var ribbon:PackedVector2Array=q.Moves.RULES.yanqiu.stroke(q.ink)
		for i in range(1,ribbon.size()):
			for area in [hull(),core()] if t>=LAND else [hull()]:
				var nearest:=Geometry2D.get_closest_point_to_segment(Vector2(area.get_center()),ribbon[i-1],ribbon[i])
				if Rect2(area).grow(6.).has_point(nearest):
					_break(cues)
					return

func check_blast(at:Vector2i,radius:int,cues:Array) -> void:
	if not exposed():return
	for box in [hull(),core()] if t>=LAND else [hull()]:
		var point:=Vector2i(clampi(at.x,box.position.x,box.end.x),clampi(at.y,box.position.y,box.end.y))
		if at.distance_squared_to(point)<=radius*radius:
			_break(cues)
			return

# Follow the surface the caster is standing on. Stop at its edge, never
# teleport to the target's platform or track behind the original facing.
func _ahead(d,p,desired:int) -> int:
	var limit:=clampi(desired,18,p.right_wall+14)
	if launch.y==0:return limit
	for deck in d.platforms:
		if deck.y==launch.y and pos.x>deck.x_from and pos.x<deck.x_to:
			return clampi(limit,deck.x_from+1,deck.x_to-1)
	return pos.x

func advance(d,p,q,cues:Array) -> void:
	debris=maxi(0,debris-1)
	var casting:bool=p.state==p.State.ATTACK and p.move==4
	running=false
	if casting and p.age==THROW:
		debris=0
		t=THROW
		face=p.face
		launch=Vector2i(p.x,p.y)
		pos=launch
		target=launch
		caught=false
		cues.append(["leap",-13.,1.4])
	elif t==0:return
	elif t>=END or (t<DEPLOY and not casting):
		cancel()
		return
	else:t+=1
	if t<=LAND:
		var k:=t-THROW
		var n:=LAND-THROW
		pos.x=_ahead(d,p,launch.x+face*(12+(LEAD-12)*k/n))
		pos.y=launch.y-24*(n-k)/n-4*23*k*(n-k)/(n*n)
		if t==LAND:cues.append(["steel",-15.,1.34])
	elif t<=AIM:
		var speed:=clampi((q.x-pos.x)*face-42,0,RUN)
		var next:=_ahead(d,p,pos.x+face*speed)
		running=next!=pos.x
		pos.x=next
		if t==AIM:
			# Fix the point before firing. Crossing, jumping and dashing still work.
			target=Vector2i(pos.x+face*clampi((q.x-pos.x)*face,12,SILK),pos.y-23)
			cues.append(["lock",-11.,1.29])
	elif t==SPIT:
		cues.append(["swing",-12.,1.45])
	elif t==CATCH:
		caught=q.state!=q.State.DASH and (q.x-pos.x)*face>0 and Rect2i(target-Vector2i(6,6),Vector2i(12,12)).intersects(q.hurt())

func keep_hold(q,tick:int) -> void:
	if bound_until<=tick or q.health<=0 or q.state!=q.State.STUN:
		bound_until=0
		return
	# A light follow-up must not replace the remaining bind with its shorter stun.
	q.lock=maxi(q.lock,bound_until-tick)
	if q.grounded:q.recoil=0
