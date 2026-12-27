extends Button
## The two cards each represent exactly one seat. A remote card is legible
## but cannot be clicked. Reuse the actual stage paintings as the thumbnails.
const Print=preload("res://scripts/presentation/manga.gd")
const Stages=preload("res://scripts/combat/stage_platforms.gd")
var tint:Color
var title:=""
var location:=""
var photo:Texture2D
var pulse:=0.0
var tween:Tween

func _ready()->void:
	flat=true
	clip_contents=true
	focus_mode=Control.FOCUS_NONE
	for style in [&"normal",&"hover",&"pressed",&"focus",&"hover_pressed",&"disabled"]:
		add_theme_stylebox_override(style,StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func paint(side:int,seat:int,stage:int,picture:Texture2D,active:bool,divided:bool)->void:
	tint=Print.CYAN if side==0 else Print.CORAL
	title="P%d"%[side+1] if seat<0 else "我方" if seat==side else "对方"
	if active:title+=" 投图"
	elif seat==side:title+=" 已投"
	disabled=not active
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
	location=Stages.MAP_NAMES[stage]
	accessibility_name=title+" "+location
	tooltip_text=accessibility_name+(" · 异图等概率抽取" if divided else " · 同图直接进入")
	if photo and photo!=picture and visible and active:
		if tween:tween.kill()
		tween=create_tween()
		tween.tween_method(_flash,1.,0.,.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	photo=picture
	queue_redraw()

func _flash(amount:float)->void:
	pulse=amount
	queue_redraw()

func _draw()->void:
	if not photo:return
	var inside:=Rect2(Vector2.ONE,size-Vector2(2,2))
	var lit:=not disabled and (is_hovered() or has_focus() or button_pressed)
	draw_rect(Rect2(Vector2.ZERO,size),Print.PAPER if lit else tint.lerp(Color.WHITE,pulse))
	draw_rect(inside,Color("0b1227"))
	var h:=inside.size.y
	var w:=size.x-44.
	var region:=photo.get_size()
	var crop:=Vector2(minf(region.x,region.y*w/h),region.y)
	draw_texture_rect_region(photo,Rect2(1,1,w,h),Rect2((region-crop)*.5,crop),Color(1,1,1,.96 if lit else .82))
	Print.skew(self,w-2,1,size.x-w+13,h,Color("1a132e"),-10)
	Print.skew(self,w-3,1,1,h,tint,-10)
	draw_rect(Rect2(size.x-3,1,2,h),tint)
	var start:=size.x-49
	Print.text(self,title,start,14,9,tint,46.,1,750)
	Print.text(self,location,start-3,30,11,Print.PAPER,50.,1,850)
	if not disabled:
		Print.skew(self,4,h-12,14,12,Color("0b112ade"),-2.)
		Print.text(self,"›",3,h-2,14,Print.PAPER,13,1,900)
	if pulse>0:draw_rect(inside,Color(tint,.3*pulse))
