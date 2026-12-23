extends Button
const ComicPalette = preload("res://scripts/presentation/manga.gd")
var symbol:int
var caption:String
var active:=0.0
const PAPER:=ComicPalette.PAPER
const INK:=ComicPalette.INK
const JADE:=ComicPalette.CYAN

func _ready() -> void:
	flat=true
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())

func _process(delta:float) -> void:
	var v:=move_toward(active,1 if is_hovered() or has_focus() else 0,delta*8)
	if symbol<4: size.x=(88 if MobileDisplay.uses_touch() else 80)+6*v
	if v!=active:
		active=v
		queue_redraw()

func _draw() -> void:
	var side:=symbol<4
	var px:=12 if MobileDisplay.uses_touch() else 10
	var w:float=size.x
	var h:=size.y
	var color:=PAPER.lerp(JADE,active)
	var pts:=PackedVector2Array([Vector2(4,0),Vector2(w,0),Vector2(w-4,h),Vector2(0,h)])
	draw_set_transform(Vector2(1,2))
	draw_colored_polygon(pts,Color(INK,.55))
	draw_set_transform(Vector2(0,1 if button_pressed else 0))
	draw_colored_polygon(pts,Color(INK.lerp(ComicPalette.NAVY,active),.90+.10*active))
	draw_line(pts[0],pts[1],Color(ComicPalette.GOLD,.24+.66*active),.85,true)
	if active>0:
		draw_line(pts[1],pts[2],Color(ComicPalette.GOLD,active),1.5,true)
	draw_line(pts[0],pts[3],JADE if side else color,1.4,true)
	draw_line(pts[2],pts[3],Color(color,0.32+0.6*active),0.8,true)
	if side:
		draw_string(get_theme_font("font"),Vector2(29+3*active,h/2+4),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	elif not side:
		draw_string(get_theme_font("font"),Vector2(20,h/2+3.5),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	var s:=1.0 if side else 0.72
	draw_set_transform(Vector2(15 if side else 11,h/2),0,Vector2.ONE*s)
	match symbol:
		0:
			draw_polyline([Vector2(-5,-6),Vector2(5,-6),Vector2(4,1),Vector2(0,4),Vector2(-4,1),Vector2(-5,-6)],color,1.45,true)
			for i in [-1,1]:
				draw_polyline([Vector2(5*i,-4),Vector2(8*i,-4),Vector2(7*i,0),Vector2(4*i,1)],color,1.2,true)
			draw_line(Vector2(0,4),Vector2(0,7),color,1.5)
			draw_line(Vector2(-4,7),Vector2(4,7),color,1.5)
		1:
			for i in [-1,1]:
				draw_polyline([Vector2(0,6),Vector2(i*7,4),Vector2(i*7,-6),Vector2(0,-4),Vector2(0,6)],color,1.35,true)
		2:
			draw_rect(Rect2(-8,-5,16,11),color,false,1.3)
			for i in 5: draw_circle(Vector2(-6+i*3,-2),0.8,color)
			draw_line(Vector2(-4,2),Vector2(4,2),color,1.5)
		3:
			for i in 4: draw_rect(Rect2(-7+i*4,2-i*3,2.4,4+i*3),color)
		4:
			draw_colored_polygon([Vector2(-8,-3),Vector2(-5,-3),Vector2(0,-7),Vector2(0,7),Vector2(-5,3),Vector2(-8,3)],color)
			for r in [4,8]: draw_arc(Vector2.ZERO,r,-0.87,0.87,12,color,1.5,true)
		5:
			draw_circle(Vector2.ZERO,5.6,color,false,2,true)
			for i in 8:
				var n:=Vector2.from_angle(i*PI/4)
				draw_line(n*5,n*8,color,2.5,true)
		6:
			draw_arc(Vector2.ZERO,7,-1.03,4.17,26,color,2,true)
			draw_line(Vector2(0,-9),Vector2(0,1),color,2,true)
	draw_set_transform(Vector2.ZERO)
