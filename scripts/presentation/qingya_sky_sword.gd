extends RefCounted
## Sword art follows the authoritative mark or swept box, including hit stop.
const Paint = preload("res://scripts/presentation/fx/painted.gd")
const MUDRA := preload("res://assets/vfx/painted/fingers.png")
const SEAL := preload("res://assets/vfx/painted/crest.png")
const FLASH := preload("res://assets/vfx/painted/contact.png")
const JIAN := preload("res://assets/vfx/painted/sky.png")
const FLYING := preload("res://assets/vfx/painted/needle.png")


static func draw_seal(c:CanvasItem, m, age:int, tint:Color, effects:bool) -> void:
	# The supplied pose has a closed fist. Keep the cuff and the rest of the pose.
	var tex:Texture2D = m.texture()
	# Only the raised-cuff idle cels match this finger replacement.
	# While returning a guard, draw the entire original sleeve and hand.
	if m.clip!=&"idle":
		c.draw_texture(tex,-m.anchor,tint)
		return
	for box in [Rect2(0,0,112,128), Rect2(112,0,80,24), Rect2(127,24,65,12), Rect2(112,36,80,92)]:
		c.draw_texture_rect_region(tex, Rect2(box.position - m.anchor, box.size), box, tint)
	var wrist := Vector2(119, m.current.back[1]+2) - Vector2(m.anchor)
	c.draw_texture_rect(MUDRA, Rect2(wrist - Vector2(5,17),Vector2(10,21)), false, tint)
	if effects and age > 2 and age < 23:
		var idx := 8 if age < 15 else 9 if age < 19 else 10
		Paint.stamp(c, FLASH, Vector2i(4,4), idx, Rect2(wrist-Vector2(8,24),Vector2(16,16)), .82)


static func draw(c:CanvasItem, p, reduced:bool) -> void:
	var age := int(p.age)
	var floor_pt := Vector2(p.sword_mark) + Vector2(0,280)
	var tip := floor_pt + Vector2(0,p.sky_tip())
	var appear := smoothstep(0,8,age)
	var fade := 1.0 - smoothstep(23,32,age)
	var opacity := appear * fade
	var sign := 1 if age < 8 else 3 if age < 19 else 5 if age < 25 else 7
	var span := 76 if age < 19 else 145 if reduced else 198
	var base := floor_pt - Vector2(0, 9 if sign == 5 else 2)
	Paint.pose(c, SEAL, Vector2i(2,4), sign, base, Vector2(span,span*.31), fade)
	if not reduced and age < 23:
		Paint.pose(c, SEAL, Vector2i(2,4), 3, floor_pt-Vector2(0,126),
				Vector2(132,44), opacity * (1.0-smoothstep(14,23,age)))
	Paint.stamp(c, JIAN, Vector2i.ONE, 0, Rect2(tip-Vector2(52,170), Vector2(104,170)), opacity)
	if age >= 18 and not reduced:
		Paint.pose(c, FLASH, Vector2i(4,4), 12 + mini(3,(age-18)/3), tip,
				Vector2(69,65), fade)


static func flying(c:CanvasItem, p, reduced:bool) -> void:
	var age := int(p.age)
	var elapsed := age - int(p.moves[8].start)
	var face := float(p.face)
	var point:Vector2
	var width:float
	var frame:int
	if elapsed < 0:
		var launch:Rect2i = p.Moves.RULES.qingya.projectile(p,0,true)
		point = Vector2(p.x-face*16,launch.get_center().y+280)
		frame = mini(3,age/4)
		width = 54.0
	else:
		var box:Rect2i = p.strike()
		if not box.has_area() or (p.contact and age > p.last_hit):
			return
		point = Vector2(box.end.x if face>0 else box.position.x, box.get_center().y+280)
		width = box.size.x
		frame = 4 + (elapsed/2)%2
	# The painted hilt and point are at 4% and 95% of each cell respectively.
	var size := Vector2(width/.91,16 if elapsed<0 else 22)
	var center := point - Vector2(face * size.x * .45, 0)
	Paint.pose(c, FLYING, Vector2i(1,6), frame, center, size,
			smoothstep(0,4,age) * (.85 if reduced else 1.0), face)
