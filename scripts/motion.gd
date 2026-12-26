extends RefCounted

var right_wall := 608
var x: int
var y := 0
var vy := 0
var dash := 0
var cooldown := 0
var direction := 1
var moving := false
var grounded := true
var support_y := 0

const DASH_COOLDOWN := 12 # 0.2 s at 60 physics ticks/s
const NO_LANDING := 2147483647

func _init(start: int):
	x = start

func _stride(axis: int) -> int:
	return direction * 10 if dash else axis * 3


func step(axis: int, jump: bool, burst: bool, facing: int, platforms: Array = [], drop := false):
	cooldown = maxi(0, cooldown - 1)
	if grounded and support_y < 0 and not _supported_by_platform(platforms):
		grounded = false
	var ignored := NO_LANDING
	if jump and grounded and dash == 0:
		vy = -14
		grounded = false
	elif burst and cooldown == 0 and grounded:
		dash = 7
		cooldown = DASH_COOLDOWN
		direction = axis if axis else facing
	elif drop and grounded and not burst and dash == 0 and y == support_y and support_y < 0 and _can_drop(platforms):
		# Move beyond the one-pixel landing tolerance in one sweep. A second
		# deck immediately below still participates in the normal floor test.
		ignored = support_y
		grounded = false
		vy = 2
	var dx := _stride(axis)
	x = clampi(x + dx, 32, right_wall)
	moving = dx != 0
	dash = maxi(0, dash - 1)
	if grounded and support_y < 0 and not _supported_by_platform(platforms):
		grounded = false
	if grounded:
		return
	var previous_y := y
	y += vy
	if vy >= 0:
		var landing := _landing_after_fall(previous_y, y, platforms, ignored)
		if landing != NO_LANDING:
			y = landing
			support_y = landing
			vy = 0
			grounded = true
			return
	vy += 1


func _supported_by_platform(platforms: Array) -> bool:
	for platform: Dictionary in platforms:
		if int(platform.y) == support_y \
				and x > int(platform.x_from) and x < int(platform.x_to):
			return true
	return false


func _can_drop(platforms: Array) -> bool:
	# Raised surfaces are one-way by default. A solid span wins at a seam.
	for platform: Dictionary in platforms:
		if int(platform.y) == support_y and x > int(platform.x_from) and x < int(platform.x_to):
			if not platform.get("droppable", true) or platform.get("solid", false):
				return false
	return true


func _landing_after_fall(previous_y: int, next_y: int, platforms: Array, ignored := NO_LANDING) -> int:
	var landing := NO_LANDING
	if next_y >= 0:
		landing = 0
	for platform: Dictionary in platforms:
		var surface := int(platform.y)
		if ignored != NO_LANDING and surface <= ignored:
			continue
		if surface >= 0 or previous_y > surface + 1 or next_y < surface:
			continue
		if x > int(platform.x_from) and x < int(platform.x_to) and surface < landing:
			landing = surface
	return landing
