extends Button
const ComicPalette = preload("res://scripts/presentation/manga.gd")
## A stable, reusable roster control. Commands have no portrait. Drawing only
## updates on a configuration or pointer change, never by polling the room.
const INK:=ComicPalette.INK
const PAPER:=ComicPalette.PAPER
var caption: String
var detail: String
var tint:Color
var face:Font
var picture:Texture2D
var crop:Rect2
var character_id:=-1
var active:=false
var confirmed:=false
var rendering_key:=[]
var style_updates:=0


func build(rect:Rect2,heading:Font,hue:Color,callback:Callable) -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position=rect.position
	size=rect.size
	face=heading
	tint=hue
	focus_mode=Control.FOCUS_ALL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var empty:=StyleBoxEmpty.new()
	for style in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		add_theme_stylebox_override(style,empty)
	pressed.connect(callback)
	for changed in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
		changed.connect(queue_redraw)


func show_slot(title:String,subtitle:String,selected:bool,locked:bool,inactive:bool,
		portrait:Texture2D=null,region:=Rect2(),id:=-1) -> void:
	var key:=[title,subtitle,selected,locked,inactive,id]
	if rendering_key==key:
		return
	rendering_key=key
	style_updates+=1
	caption=title
	detail=subtitle
	active=selected
	confirmed=locked
	disabled=inactive
	focus_mode=Control.FOCUS_NONE if inactive else Control.FOCUS_ALL
	character_id=id
	picture=portrait
	crop=region
	accessibility_name=(title+" "+subtitle).strip_edges()
	mouse_default_cursor_shape=Control.CURSOR_ARROW if inactive else Control.CURSOR_POINTING_HAND
	queue_redraw()


func _draw() -> void:
	var w:=size.x
	var h:=size.y
	var hover:=not disabled and (is_hovered() or has_focus())
	var edge:=PAPER if hover else ComicPalette.GOLD if confirmed else tint if active else tint.darkened(.32)
	var base:=tint if active else ComicPalette.NAVY if not hover else Color("1e3c51")
	var box:=Rect2(0,0,w,h)
	draw_rect(box.grow(2),Color("241333"))
	draw_rect(box,edge)
	draw_rect(box.grow(-1.5),Color("201636") if not hover else Color("382552"))
	var fg:=PAPER if not disabled else Color("b8adca")
	if h>36:
		var inner:=box.grow(-3)
		if picture:
			draw_texture_rect_region(picture,inner,crop)
		elif active:
			draw_rect(inner,Color(tint,.25))
			ComicPalette.text(self,"＋",0,h*.5+6,18,tint,w,1,800)
		else:
			draw_line(Vector2(w/2-5,h/2),Vector2(w/2+5,h/2),Color(edge,.55),2)
		if active or confirmed:
			draw_rect(box.grow(-1),ComicPalette.GOLD if confirmed else tint,false,2)
		return
	if active or (caption in ["确认","入队"] and not disabled):
		draw_rect(box.grow(-2),tint)
		fg=INK
	ComicPalette.text(self,caption,0,h*.5+4,12,fg,w,1,820)
