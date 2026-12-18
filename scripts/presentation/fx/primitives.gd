extends RefCounted
## 图集切片、光晕与线条。只依赖画布和纹理。

const WHITE := Color("fffbe7")
static var _mist: GradientTexture2D


# Four columns per atlas. Local origin is authored in the source frame.
static func cell(c:CanvasItem,tex:Texture2D,index:int,size:Vector2,origin:Vector2,at:Vector2,scale:Vector2,opacity:float,angle:=0.0) -> void:
	if opacity<=0: return
	var src:=Rect2(Vector2(index%4,index/4)*size,size)
	c.draw_set_transform(at.round(),angle,scale)
	c.draw_texture_rect_region(tex,Rect2(-origin,size),src,Color(1,1,1,opacity))
	c.draw_set_transform(Vector2.ZERO)


static func stamp(c: CanvasItem, tex: Texture2D, cell: int, at: Vector2, size: Vector2, alpha: float, angle:=0.0) -> void:
	var cols := tex.get_width()/128
	c.draw_set_transform(at.round(),angle)
	c.draw_texture_rect_region(tex,Rect2(-size/2,size),Rect2(cell%cols*128,cell/cols*128,128,128),Color(Color.WHITE,clampf(alpha,0,1)))
	c.draw_set_transform(Vector2.ZERO)


static func streak(c: CanvasItem, a: Vector2,b: Vector2, width: float, color: Color) -> void:
	if a.distance_squared_to(b)<1 or width<0.05:
		return
	var axis := (b-a).normalized().orthogonal()*width
	var mid := a.lerp(b,0.73)
	c.draw_colored_polygon(PackedVector2Array([a,mid+axis,b,mid-axis]),color)


static func halo(c: CanvasItem, at: Vector2, radius: Vector2, ink: Color, strength: float) -> void:
	if strength < 0.005:
		return
	if _mist == null:
		_mist = GradientTexture2D.new()
		_mist.width = 192
		_mist.height = 192
		_mist.fill = GradientTexture2D.FILL_RADIAL
		_mist.fill_from = Vector2(0.5,0.5)
		_mist.fill_to = Vector2(1,0.5)
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0,0.22,0.55,1])
		ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.72),Color(1,1,1,0.24),Color(1,1,1,0)])
		_mist.gradient = ramp
	c.draw_texture_rect(_mist,Rect2(at-radius,2*radius),false,Color(ink,strength))


static func facet(c: CanvasItem, pts: PackedVector2Array, ink: Color, alpha: float) -> void:
	c.draw_colored_polygon(pts,Color(ink,alpha))


static func sparkle(c: CanvasItem, at: Vector2, r: float, hue: Color, a: float) -> void:
	halo(c,at,Vector2.ONE*r*2,hue,a*0.65)
	var u := Vector2.UP*r
	var v := Vector2.RIGHT*r*0.67
	facet(c,[at-u,at+v*0.16,at+u,at-v*0.16],WHITE,a)
	facet(c,[at-v,at+u*0.08,at+v,at-u*0.08],WHITE,a)
