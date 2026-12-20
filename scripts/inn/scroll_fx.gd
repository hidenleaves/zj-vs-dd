extends RefCounted
## Visual effects are transparent, isolated sprites. Coordinates are in canvas units.
## Only allocate the sheets on first use by an adventure scene.
const WASH="res://assets/inn/scroll/"
static func glyph(c:CanvasItem,id:int,at:Vector2,size:float,opacity:=1.,angle:=0.,side:=1.,combat:=false,tint:=Color.WHITE):
	if size<1. or opacity<=.002:return
	var name="flashes" if combat else "omens"
	var tag="scroll_"+name
	if not c.has_meta(tag):c.set_meta(tag,load(WASH+name+".webp"))
	var cell=128 if combat else 96
	c.draw_set_transform(at.round(),angle,Vector2(side,1))
	c.draw_texture_rect_region(c.get_meta(tag),Rect2(-size*.5,-size*.5,size,size),Rect2(id%4*cell,id/4*cell,cell,cell),Color(tint,clampf(opacity,0,1)))
	c.draw_set_transform(Vector2.ZERO)
