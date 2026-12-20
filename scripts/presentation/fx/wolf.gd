extends RefCounted
## 灵狼帧选择和绘制。

const WOLF_ATLAS = preload("res://assets/characters/xuanling/red_wolf/wolf.png")
const WOLF_CELL := Vector2(88,48)


static func wolf_frame(age: int, attack: int) -> int:
	if attack == 0:
		return (age / 3) % 4
	if attack <= 7:
		return 4 + (attack - 1) / 2
	if attack <= 9:
		return 8
	if attack <= 12:
		return 9 if attack == 10 else 10 if attack == 11 else 11
	if attack <= 22:
		return 12 + mini(3, (attack - 13) / 3)
	return 15


static func wolf(c: CanvasItem, w: Dictionary) -> void:
	var phase := mini(12,int(w.attack)+2) if w.attack in range(6,13) else int(w.attack)
	var frame := wolf_frame(w.age,phase)
	var lift := roundi(7.0 * sin(PI * clampf((phase - 7) / 8.0,0,1)))
	var origin := Vector2(w.x,280 + int(w.get("y",0)) - lift)
	var region := Rect2(Vector2(frame % 4,frame / 4) * WOLF_CELL,WOLF_CELL)
	c.draw_set_transform(origin,0,Vector2(w.face,1))
	c.draw_texture_rect_region(WOLF_ATLAS,Rect2(Vector2(-44,-44),WOLF_CELL),region)
	preload("res://scripts/presentation/fx/skill_trails.gd").claw(c,w.attack)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(origin.x-17,origin.y-46,34,5),Color("291429"))
	c.draw_rect(Rect2(origin.x-16,origin.y-45,32*w.hp/30.0,3),Color("ee2847"))
	for j in 3-w.count:
		c.draw_rect(Rect2(origin.x-16+j*6,origin.y-50,4,2),Color("ff8965"))
