extends RefCounted
## The art is in the atlas. The simulation supplies only a cell, a pose and the clock.

static func cell(texture:Texture2D, grid:Vector2i, frame:int) -> Rect2:
	var tile := texture.get_size() / Vector2(grid)
	return Rect2(Vector2(frame % grid.x, frame / grid.x) * tile, tile)

static func stamp(canvas:CanvasItem, texture:Texture2D, grid:Vector2i, frame:int,
		rect:Rect2, opacity:=1.0) -> void:
	if opacity <= 0.0:
		return
	canvas.draw_texture_rect_region(texture,rect,cell(texture,grid,frame),Color(1,1,1,opacity),false,true)

static func pose(canvas:CanvasItem, texture:Texture2D, grid:Vector2i, frame:int,
		center:Vector2, size:Vector2, opacity:=1.0, face:=1.0, angle:=0.0) -> void:
	if opacity <= 0.0:
		return
	canvas.draw_set_transform(center,angle,Vector2(face,1))
	stamp(canvas,texture,grid,frame,Rect2(-size*.5,size),opacity)
	canvas.draw_set_transform(Vector2.ZERO)
