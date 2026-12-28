extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
## Optional art adapter. All public drawing methods are display-only.
const D=preload("yanchi_hands.gd")
static var pages:Dictionary={}
static var overlays:Dictionary={}
static var lance:CanvasTexture
static var folder:String=""

# Calibrated to existing age boundaries. Rows contain only display cells.
const NORMAL:={
	1:[108,109,111,113,114,114,115,115,116,116,117,117,118,118,107,107,107,107],
	2:[130,120,122,156,159,127,128,128,127,127,129,129,157,157,158,158,117,118,118,107,107],
	3:[130,133,134,135,159,160,161,162,136,137,138,138,139,139,140,140,141,141,142,142,131,131,131],
	7:[141,144,145,167,168,169,170,171,171,172,172,173,173,174,174,152,152,153,153,163,163,164,164,165,165,166,166,179,180,181],
}
# Grip to butt in world units. Actual blade remains a fixed 69 units long.
const SHAFT:=[11,10,9,8.5,8,8.5,10.8,13.6,12,10.5,10.5,11,9.5,7,6,5,6.5,6.5,6,5,14.5,18,10.5,10,11,9.5,8.2,7,5.5,3,3.5,5,6.5,8,9,10,11,10,9,8,9.5,11.5,15.2,19,11.5,10.5,10,10.5,5,6,8,8.75,7,3.6,3.3,3.1,10,10.5,10.8,11,9,6.8,3.9,5,4.1,7,7,10.3,10.5,10.5,10.5,10.5,10,10.5,11,11.5]
static func slot(p,m)->int:
	if not Engine.has_meta("hd_action_sheets") or p.kind!=6 or m==null:return -1
	if p.has_meta(&"intro_art"):return -1
	if m.hd_leg.guard_cel>=0 and p.state in [p.State.GUARD,p.State.BLOCK,p.State.FREE]:return m.hd_leg.guard_cel
	if p.state==p.State.ATTACK and p.move in NORMAL:
		var seq:Array=NORMAL[p.move]
		return seq[clampi(p.age-1,0,seq.size()-1)]
	if p.state not in [p.State.FREE,p.State.DASH]:return -1
	if m.hd_leg.cel>=0:return m.hd_leg.cel
	if p.state==p.State.FREE and p.grounded and not p.moving and m.frame>=104 and m.frame<=109:
		if m.hd_leg.idle_rejoin>=0:return m.hd_leg.idle_rejoin/4
		return posmod(m.time,48)/4
	return -1

static func _file(basename:String)->String:
	if folder.is_empty():folder=Sheets.ROOT+"/YanchiHD/"
	return folder+basename+".png"

static func _smooth(source:ImageTexture)->CanvasTexture:
	var out=CanvasTexture.new()
	out.diffuse_texture=source
	out.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return out

static func page(n:int)->Texture2D:
	var id:=D.bank(n)
	if not pages.has(id):
		var src:=Sheets.image(_file(["idle_atlas","r2/stride_atlas","r4/transition_atlas","r3/brake_atlas","r4/pivot_atlas","airdash/up_atlas","airdash/land_atlas","airdash/dash_atlas","airdash2/foot_atlas","chain/jab_atlas","chain/sweep_atlas","chain/lift_atlas","chain/pierce_atlas","chain2/settle_atlas","chain2/stridep_atlas","reset20","guard/raise_atlas","guard/recoil_atlas"][id]))
		assert(src and src.get_size()==D.size_of(n)*Vector2i(4,[3,4,3,3,4,3,2,4,2,3,3,3,3,3,2,2,3,2][id]))
		src.generate_mipmaps()
		var tex:=ImageTexture.create_from_image(src)
		pages[id]=tex
		overlays[id]=_smooth(tex)
		Sheets.track(pages[id],pages,[id],Sheets.joint,overlays)
	Sheets.use(pages[id])
	return pages[id]

static func prepare(skin,light,p,i:int,stage:int,m,feet:Vector2,trial_images:Array,surfaces:Array=[])->bool:
	if m!=null and Engine.has_meta("hd_action_sheets"):m.hd_leg.surfaces=surfaces
	var n:=slot(p,m)
	if n<0:return false
	var sheet:=page(n)
	if sheet not in trial_images:trial_images.append(sheet)
	var transform:=Transform2D(0.,Vector2(m.display_side(p),1.),0.,feet)
	skin.prepare(light,sheet,D.source(n),D.dest(n),transform,p,i,stage)
	return true

static func body(c:CanvasItem,n:int,feet:Vector2,side:int,tint:=Color.WHITE)->void:
	page(n)
	c.draw_set_transform(feet,0.,Vector2(side,1.))
	c.draw_texture_rect_region(overlays[D.bank(n)],D.dest(n),D.source(n),tint)
	c.draw_set_transform(Vector2.ZERO)

static func weapon(c:CanvasItem,n:int,feet:Vector2,side:int,rear:=false)->void:
	if n<0:return
	var behind:=n in [120,121,122,123,155,156]
	if rear and not behind:return
	if not lance:
		var src:=Sheets.image(_file("lance"))
		src.generate_mipmaps()
		lance=_smooth(ImageTexture.create_from_image(src))
	var a:=D.grip(n)
	var b:=D.grip(n,true)
	var dir:=(b-a).normalized()
	var scale:=Vector2(side,1.)
	var unit:=69./2093.
	var butt:float=11.5 if n<12 else [11.5,11.,10.5,10.,9.5][n-30] if n in [30,31,32,33,34] else 9.5 if n<35 else 10.5
	if n>=183:butt=11.5
	elif n>=107:butt=SHAFT[n-107]
	c.draw_set_transform(feet+a*scale,dir.angle()*side,scale)
	var length:float=69.
	if n>=53 and n<63:
		# Front-view projection keeps the staff in both hands while the blade
		# passes toward the camera. Supplied art remains full size and whole.
		length=[69.,65.,52.,27.,25.,24.,28.,47.,60.,69.][n-53]
		butt=length*.16
	var xunit:=length/2093.
	var area:=Rect2(Vector2(-butt-21.*xunit,-118.*unit),Vector2(2128*xunit,352*unit))
	if behind and not rear:
		# The hands and free lengths stay visible on either player layer.
		var cut:=a.distance_to(b)
		for region:Rect2 in [Rect2(area.position,Vector2(-area.position.x+1.,area.size.y)),Rect2(Vector2(cut-1.,area.position.y),Vector2(area.end.x-cut+1.,area.size.y))]:
			c.draw_texture_rect_region(lance,region,Rect2((region.position-area.position)/Vector2(xunit,unit),region.size/Vector2(xunit,unit)))
	else:c.draw_texture_rect(lance,area,false)
	if rear:
		c.draw_set_transform(Vector2.ZERO)
		return
	page(n)
	c.draw_set_transform(feet,0.,scale)
	# Use only the original painted knuckles, at their unmodified positions.
	# Axes, mask and body share a single facing-local pivot.
	for hand in [a,b]:
		var radius:=Vector2(14.,12.) if hand==a else Vector2(12.,12.)
		radius*=D.ratio(n)/5.8 if n>=12 else 1.
		var box:=Rect2(hand-radius/D.ratio(n),radius*2./D.ratio(n))
		var origin:=D.source(n).position+Vector2(D.foot(n))+box.position*D.ratio(n)
		c.draw_texture_rect_region(overlays[D.bank(n)],box,Rect2(origin,radius*2.))
	c.draw_set_transform(Vector2.ZERO)