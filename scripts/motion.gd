extends RefCounted

var x: int
var y := 0
var vy := 0
var dash := 0
var cooldown := 0
var direction := 1
var moving := false

func _init(start: int):
	x = start

func step(axis: int, jump: bool, burst: bool, facing: int):
	cooldown = maxi(0, cooldown - 1)
	if jump and y == 0 and dash == 0:
		vy = -14
	elif burst and cooldown == 0 and y == 0:
		dash = 7
		cooldown = 30
		direction = axis if axis else facing
	var dx := direction * 10 if dash else axis * 3
	x = clampi(x + dx, 32, 608)
	moving = dx != 0
	dash = maxi(0, dash - 1)
	y = mini(0, y + vy)
	vy = vy + 1 if y < 0 else 0
