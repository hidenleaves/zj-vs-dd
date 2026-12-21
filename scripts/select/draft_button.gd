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
	accessibility_name=title+" "+subtitle
	mouse_default_cursor_shape=Control.CURSOR_ARROW if inactive else Control.CURSOR_POINTING_HAND
	queue_redraw()


func _draw() -> void:
	var w:=size.x
	var h:=size.y
	var hover:=not disabled and (is_hovered() or has_focus())
	var edge:=PAPER if hover else ComicPalette.GOLD if confirmed else tint if active else tint.darkened(.32)
	var base:=tint if active else ComicPalette.NAVY if not hover else Color("1e3c51")
	var border:=PackedVector2Array([Vector2(3,0),Vector2(w,0),Vector2(w-3,h),Vector2(0,h),Vector2(3,0)])
	draw_colored_polygon(border.slice(0,4),base)
	draw_polyline(border,edge,1.5 if active or hover else 1.0,true)
	if confirmed or active:
		draw_line(Vector2(1,h-1),Vector2(w-3,h-1),ComicPalette.GOLD if confirmed else PAPER,2.)
	elif picture==null and character_id<0 and detail=="空位":
		draw_line(Vector2(6,4),Vector2(13,4),edge,1.)
	var fg:=INK if active else PAPER
	if picture:
		draw_texture_rect_region(picture,Rect2(4,3,25,h-6),crop)
		draw_string(face,Vector2(30,14),caption,HORIZONTAL_ALIGNMENT_CENTER,w-34,10,INK if active else tint)
		draw_string(face,Vector2(29,27),detail,HORIZONTAL_ALIGNMENT_CENTER,w-31,8 if detail.length()>=4 else 9,fg)
	else:
		if disabled and not active:
			fg=Color("9bb0bb")
		var baseline:=h*.5+4 if detail.is_empty() else 14.5
		draw_string(face,Vector2(1,baseline),caption,HORIZONTAL_ALIGNMENT_CENTER,w-2,11 if w>50 else 10,fg)
		if not detail.is_empty():
			draw_string(face,Vector2(1,h-6),detail,HORIZONTAL_ALIGNMENT_CENTER,w-2,8,INK if active else tint)
