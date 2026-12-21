extends RefCounted
## Typography, paper print and ink geometry shared by duel screens.
## The Noto variable font's lowest weight is not legible at game scale.
const BASE=preload("res://assets/fonts/NotoSansSC-VF.ttf")
const INK=Color("0b1426")
const NAVY=Color("182940")
const PAPER=Color("fff3db")
const DIM=Color("b6c9d6")
const CYAN=Color("52e4ce")
const CORAL=Color("ff795f")
const GOLD=Color("efbf75")
static var fonts:Dictionary={}

static func face(weight:=620)->FontVariation:
	if fonts.has(weight):return fonts[weight]
	var font:=FontVariation.new()
	font.base_font=BASE
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):weight}
	fonts[weight]=font
	return font

static func theme_for(parent:Control,weight:=620):
	var theme:=Theme.new()
	theme.default_font=face(weight)
	theme.default_font_size=12
	parent.theme=theme

static func size_for(s:String,width:float,px:int,weight:=620,min_px:=8)->int:
	var f=face(weight)
	if width<1:return px
	var n=px
	while n>min_px and f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>width:n-=1
	return n

static func text(c:CanvasItem,s:String,x:float,y:float,px:int,col:Color=PAPER,w:float=-1,align:int=0,weight:=620):
	var f:=face(weight)
	var actual:=size_for(s,w,px,weight)
	c.draw_string(f,Vector2(roundf(x),roundf(y)),s,align,w,actual,col)

static func skew(c:CanvasItem,x:float,y:float,w:float,h:float,col:Color,dx:float=-6.,border:Color=Color.TRANSPARENT,stroke:=1.):
	if w<=0 or h<=0:return
	var pts:=PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w+dx,y+h),Vector2(x+dx,y+h)])
	c.draw_colored_polygon(pts,col)
	if border.a>0:
		pts.append(pts[0])
		c.draw_polyline(pts,border,stroke,true)

static func tone(c:CanvasItem,at:Vector2,cols:int,rows:int,col:Color,pitch:=5.):
	for row in rows:
		for x in cols:
			var p=at+Vector2((x+.5*(row%2))*pitch,row*pitch)
			c.draw_rect(Rect2(p,Vector2.ONE*(1.4 if row<rows/2 else 1.)),col)

static func key(c:CanvasItem,t:String,r:Rect2,accent:Color,held:=false):
	var bg=accent if held else Color("233450")
	skew(c,r.position.x+2,r.position.y,r.size.x-1,r.size.y,bg,-3.)
	skew(c,r.position.x-1,r.end.y-1,r.size.x-1,1,accent,-.3)
	text(c,t,r.position.x,r.end.y-4,12 if t.length()<2 else 10,INK if held else PAPER,r.size.x,1,760)

static func popup(menu:PopupMenu):
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("101e32")
	panel.border_color=GOLD
	panel.shadow_color=Color("050d1ccc")
	panel.shadow_size=4
	panel.set_border_width_all(1)
	panel.set_content_margin_all(4.)
	var hover:=StyleBoxFlat.new()
	hover.bg_color=Color("233e4b")
	hover.border_color=CYAN
	hover.border_width_left=3
	menu.add_theme_stylebox_override("panel",panel)
	menu.add_theme_stylebox_override("hover",hover)
	menu.add_theme_color_override("font_color",PAPER)
	menu.add_theme_color_override("font_hover_color",CYAN)
	menu.add_theme_font_override("font",face(680))
	menu.add_theme_font_size_override("font_size",12)
	menu.add_theme_constant_override("v_separation",5)

static func button(btn:Button,normal:Color=NAVY,focus:Color=CYAN,px:=13):
	btn.add_theme_font_override("font",face(760))
	btn.add_theme_font_size_override("font_size",px)
	btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for key in ["normal","focus","hover","pressed","hover_pressed","disabled"]:
		var s:=StyleBoxFlat.new()
		var on=key not in ["normal","disabled"]
		s.bg_color=GOLD if key in ["pressed","hover_pressed"] else focus if on else normal
		s.skew=Vector2(-.083,0)
		s.border_color=PAPER if on else Color("61758a")
		s.set_border_width_all(1)
		s.set_content_margin_all(1.)
		s.border_width_bottom=2 if on else 1
		s.border_width_left=3 if on else 1
		s.shadow_size=1 if key=="pressed" else 2
		s.shadow_offset=Vector2(2.,2.)
		s.shadow_color=Color("041023a8")
		btn.add_theme_stylebox_override(key,s)
		btn.add_theme_color_override("font_color" if key=="normal" else "font_"+key+"_color", INK if on or normal.get_luminance()>.48 else PAPER)
	btn.add_theme_color_override("font_disabled_color",Color("a0afbf"))

static func volume(slider:HSlider):
	slider.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for style in ["slider","grabber_area","grabber_area_highlight"]:
		var fill:=StyleBoxFlat.new()
		fill.bg_color=Color("2a405e") if style=="slider" else Color("2daeb7") if style=="grabber_area" else CYAN
		fill.skew=Vector2(-.19,0.)
		fill.content_margin_top=3
		fill.content_margin_bottom=3
		fill.border_width_bottom=1
		fill.border_color=Color("0d1829")
		slider.add_theme_stylebox_override(style,fill)
	for state in ["grabber","grabber_highlight"]:
		var texture:=GradientTexture2D.new()
		texture.width=10
		texture.height=14
		texture.fill_to=Vector2(0,1)
		var ink:=Gradient.new()
		var face_color:=PAPER if state=="grabber" else GOLD
		ink.offsets=PackedFloat32Array([0.,.16,.68,.82,1.])
		ink.colors=PackedColorArray([Color.WHITE,face_color,face_color,face_color.darkened(.18),INK])
		ink.interpolation_mode=Gradient.GRADIENT_INTERPOLATE_CONSTANT
		texture.gradient=ink
		slider.add_theme_icon_override(state,texture)
