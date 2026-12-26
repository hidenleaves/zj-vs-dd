extends RefCounted
## One clock per seat. Neither the camera nor render-frame interpolation drives contacts.
enum { READY, DIVE, BROKEN, REPAIR }
const LOCK := 10
const REPAIR_TICKS := 180
const LIFT := REPAIR_TICKS - 24
const BLAST_RADIUS := 38
const BURST_TICKS := 20
const CIRCLE := [0, 17, 33, 49, 63, 76, 86, 93, 98, 100, 98, 93, 86, 76, 63, 49, 33, 17]

var state := READY
var t := 0
var pos := Vector2i.ZERO
var face := 1
var orbit_side := 0
var velocity := Vector2i.ZERO
var target := Vector2i.ZERO
var origin := Vector2i.ZERO
var flight_ticks := 0
var burst := 0
var burst_at := Vector2i.ZERO
var burst_face := 1

func snapshot() -> Array:
	return [state,t,pos,face,orbit_side,velocity,target,origin,flight_ticks,burst,burst_at,burst_face]

func can_order() -> bool:
	return state == READY or state == BROKEN

# Quantized ellipse with the same phase on both sides. The centre follows the pilot.
func _wave(clock:int) -> int:
	var k := (clock / 4) % 36
	var a:int = CIRCLE[k % 18] * (1 if k < 18 else -1)
	var b:int = CIRCLE[(k+1) % 18] * (1 if (k+1) % 36 < 18 else -1)
	return a + (b-a) * (clock % 4) / 4

func orbit(p, clock:int) -> Vector2i:
	var dx := _wave(clock + 36) * 46 / 100
	var side:int = orbit_side if orbit_side else p.face
	return Vector2i(clampi(p.x - side * dx, 18, p.right_wall+14), p.y - 101 - _wave(clock) / 10)

func launch(p, clock:int) -> void:
	state = DIVE
	t = 0
	face = p.face
	origin = orbit(p, clock)
	pos = origin
	velocity = Vector2i.ZERO

func refit() -> void:
	state = REPAIR
	t = 0

func cancel_dive() -> void:
	if state == DIVE:
		state = BROKEN
		t = 0

func overlaps(q) -> bool:
	if q.state == q.State.DASH: return false
	var box:Rect2i = q.hurt()
	if not box.has_area(): return false
	var closest := Vector2i(clampi(burst_at.x,box.position.x,box.end.x),clampi(burst_at.y,box.position.y,box.end.y))
	return (closest-burst_at).length_squared() <= BLAST_RADIUS * BLAST_RADIUS

# Returns true on exactly one tick even if the target escaped or guarded.
func advance(p, q, clock:int, cues:Array) -> bool:
	burst = maxi(0,burst-1)
	if state == BROKEN: return false
	t += 1
	var last := pos
	match state:
		READY:
			face = p.face
			pos = orbit(p,clock)
		DIVE:
			if t <= LOCK:
				if t == 1: cues.append(["catch_fan",-12.,1.28])
				target = Vector2i(q.x,q.y-20)
				pos = origin + Vector2i(face*t, -t*(20-t)/5)
				if t == LOCK:
					origin = pos
					flight_ticks = 24 + mini(16,absi(q.x-p.x)/32)
					cues.append(["swing",-10.,1.33])
			else:
				var step := t-LOCK
				# Accelerate into the locked point, with an arched descent.
				var n := flight_ticks
				var delta := target-origin
				pos = origin + delta * (step*(n+step)) / (2*n*n)
				pos.y -= 84*step*(n-step)/(n*n)
				if step == n:
					burst = BURST_TICKS
					burst_at = target
					burst_face = face
					state = BROKEN
					t = 0
					cues.append(["burst",-6.,.78])
					return true
		REPAIR:
			face = p.face
			pos = Vector2i(clampi(p.x+face*28,14,p.right_wall+18),p.y-24)
			if t == 1: cues.append(["charged",-14.,1.18])
			if t in [48,83,123]: cues.append(["lock",-12.,.83+t*.003])
			if t > LIFT:
				if t == LIFT+1: cues.append(["catch_fan",-10.,1.24])
				var k := t-LIFT
				var goal := orbit(p,clock)
				pos += (goal-pos) * (k*k*(72-2*k)) / (24*24*24)
				pos.y -= 64*k*(24-k)/(24*24)
			if t == REPAIR_TICKS:
				state = READY
				t = 0
				cues.append(["lock",-11.,1.48])
	velocity = pos-last
	return false
