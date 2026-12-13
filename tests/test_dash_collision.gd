extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")

var checks := 0
var failures := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func run_side(side: int, target_y: int) -> Array:
	var duel=Duel.new()
	var mover=duel.players[side]
	var target=duel.players[1-side]
	mover.select(2)
	target.select(2)
	mover.x=270 if side==0 else 370
	target.x=310 if side==0 else 330
	target.y=target_y
	var crossed=false
	for tick in 24:
		var inputs=[{},{}]
		inputs[side]={axis=1 if side==0 else -1,burst=tick==0}
		duel.advance(inputs)
		if side==0:
			crossed = crossed or mover.x>target.x
		else:
			crossed = crossed or mover.x<target.x
	return [crossed,mover.x,target.x]

func run_simultaneous() -> bool:
	var duel=Duel.new()
	var left=duel.players[0]
	var right=duel.players[1]
	left.select(2)
	right.select(2)
	left.x=270
	right.x=310
	for tick in 24:
		duel.advance([
			{axis=1,burst=tick==0},
			{axis=-1,burst=tick==0},
		])
		if left.x>right.x:
			return true
	return false

func walk_crosses() -> bool:
	var duel=Duel.new()
	var left=duel.players[0]
	var right=duel.players[1]
	left.select(2)
	right.select(2)
	left.x=250
	right.x=280
	for tick in 24:
		duel.advance([{axis=1},{}])
		if left.x>right.x:
			return true
	return false

func _initialize() -> void:
	var right=run_side(0,0)
	check(right[0],"rightward dash crosses a grounded opponent")
	var left=run_side(1,0)
	check(left[0],"leftward dash crosses a grounded opponent")
	var low_air=run_side(0,-24)
	check(low_air[0],"dash crosses a low airborne opponent")
	check(run_simultaneous(),"simultaneous dashes cross")
	check(not walk_crosses(),"normal walking keeps body separation")
	print("DASH_COLLISION checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
