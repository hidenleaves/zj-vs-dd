extends RefCounted
## 砚秋墨迹与笔触。

const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const INK_FRAMES = preload("res://assets/characters/yanqiu/Yanqiu.tres")
const INK_ART = preload("res://assets/arena/ink.png")


static func _brush(c:CanvasItem, row:int, frame:int, center:Vector2, size:Vector2, face:int, alpha:=1.0):
	var cell:=INK_ART.get_size()/4
	var src:=Rect2(Vector2(clampi(frame,0,3),row)*cell+Vector2(8,6),cell-Vector2(16,12))
	var rect:=Rect2(center-size/2,size)
	rect.size.x*=face
	c.draw_texture_rect_region(INK_ART,rect,src,Color(1,1,1,alpha))


static func ink(c: CanvasItem,p,debug: bool) -> void:
	var boxes := [Pixels.ink_strip(p)]
	if not p.ink.is_empty():
		var mark: Dictionary = p.ink
		var feet := Vector2(mark.x,280)
		var elapsed:int = mark.age-mark.strike
		var active:=elapsed>=0 and elapsed<3
		var tex := INK_FRAMES.get_frame_texture("attack_2" if mark.face>0 else "attack_2_left",2 if active else 0)
		var tint:=Color(0.32,0.97,0.9,0.28 if mark.swapped else 0.61)
		c.draw_texture(tex,feet-Vector2(48,66),tint)
		var tip := feet+Vector2(mark.face*p.moves[8].reach,0)
		if elapsed<0:
			c.draw_line(feet,tip,Color("63dcd9"),2)
			if elapsed>=-6: c.draw_line(tip,tip+Vector2(0,-10),Color("ffbc83"),3)
		if not mark.swapped:
			_brush(c,2,(mark.age/5)%4,feet,Vector2(48,14),mark.face,0.8)
		# Keep the sweep readable through hit-stop after contact consumes the hitbox.
		if active:
			_brush(c,1,elapsed+1,(feet+tip)/2-Vector2(0,31),Vector2(p.moves[8].reach,50),mark.face)
			if debug: boxes.append(p.ink_box())
	if p.state==p.State.ATTACK and p.move==8 and not p.ink.is_empty():
		for at in [p.x,p.ink.x] if p.ink.swapped else [p.x]:
			_brush(c,2,(p.age-1)/3,Vector2(at,251),Vector2(78,78),p.face,0.74)
	for j in boxes.size():
		var r:=Rect2(boxes[j])
		if not r.has_area(): continue
		r.position.y+=280
		var direction:int = p.face if j==0 else p.ink.face
		var row:int = 0 if j==1 or p.move in [1,6] else 3 if p.move==5 else 1
		var age:int = p.age-p.moves[p.move].start if j==0 else p.ink.age-p.ink.strike
		var h:float = [32,58,0,94][row]
		if j==0: _brush(c,row,age%4 if row==3 else age+1,r.get_center(),Vector2(r.size.x,h),direction)
		if debug: c.draw_rect(r,Color.RED,false)
