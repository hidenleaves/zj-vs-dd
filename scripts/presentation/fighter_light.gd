extends RefCounted
const ZJHD=preload("res://scripts/presentation/zj_hd.gd")
const InkHD=preload("res://scripts/presentation/ink_hd.gd")
const FoxHD=preload("res://scripts/presentation/fox_hd.gd")
const BoxerHD=preload("res://scripts/presentation/boxer_hd.gd")
const Trial=preload("res://scripts/presentation/qingya_hd.gd")
## Read-only visual pass. The source cell, feet and flip are shared by the
## fighter, projected shadow and dash echo. No changes to Duel's contact poses.
const LIGHT := preload("res://scripts/presentation/fighter_light.gdshader")
const FOX_HD := "res://assets/characters/xuanling/Xuanling.tres"
const KEY := [Color("ffc08c"), Color("ffb16c"), Color("e4cdff"),
		Color("d8edff"), Color("fff7d2"), Color("9bf3ff")]
const FILL := [Color("6adfff"), Color("bd9cfb"), Color("869eff"),
		Color("7799ff"), Color("6eebcf"), Color("8c9aff")]
const CORNERS := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
const SHADOW := 2
const ECHO := 3
const BODY := 1

var sheet:Texture2D
var tile:Rect2
var quad:PackedVector2Array
var seat:int
var side:float

static func bind(canvas:Node2D) -> ShaderMaterial:
	var mat := canvas.material as ShaderMaterial
	if canvas.get("chapter_duel") or canvas.get("adventure_battle"):
		if mat and mat.shader==LIGHT:canvas.material=null
		return null
	if canvas.material and (not mat or mat.shader!=LIGHT):return null
	if not mat:
		mat = ShaderMaterial.new()
		mat.shader = LIGHT
		canvas.material=mat
	var stage:=clampi(canvas.duel.map_id,0,KEY.size()-1)
	mat.set_shader_parameter("key_light",KEY[stage])
	mat.set_shader_parameter("fill_light",FILL[stage])
	return mat

static func fox_cell(canvas,motion) -> Texture2D:
	var override_cell := FoxHD.card(motion)
	if override_cell != null:return override_cell
	# Sheet-only attacks have custom drawings, not HD versions of the idle art.
	var resources:Dictionary=canvas.get("match_resources") if canvas.get("match_resources") is Dictionary else {}
	var hd:=resources.get(FOX_HD) as SpriteFrames
	if motion.down_visual>=0:return motion.down_texture(hd)
	if not motion.using_sheet and hd and hd.has_animation(motion.animation) and motion.frame<hd.get_frame_count(motion.animation):
		var frame:=hd.get_frame_texture(motion.animation,motion.frame)
		if frame and frame.get_size()==Vector2(320,256):return frame
	return motion.texture()

func prepare(mat:ShaderMaterial, tex:Texture2D, src:Rect2, dest:Rect2, transform:Transform2D, p, i:int, stage:int) -> void:
	seat=i
	sheet=tex
	tile=src
	if tex is AtlasTexture:
		sheet=tex.atlas
		tile=tex.region
	var use_trial=sheet==Trial.sheet or sheet==Trial.calm or sheet==Trial.runner or sheet==Trial.turning or sheet==Trial.ready or sheet in Trial.images or sheet in preload("res://scripts/presentation/action_sheets.gd").joint or sheet in BoxerHD.images or sheet in FoxHD.images or sheet in InkHD.images or sheet in ZJHD.images
	if use_trial:mat.set_shader_parameter("trial_img" if i==0 else "trial_alt",sheet)
	mat.set_shader_parameter("trial_a" if i==0 else "trial_b",use_trial)
	var scale:Vector2=dest.size*transform.get_scale().abs()/tile.size
	var cell:=Rect2(tile.position/sheet.get_size(),tile.size/sheet.get_size())
	# Rooftop sun, portal, moon and terminal crystal sit near the centre.
	# Pass beneath their light smoothly. Street lanterns instead light the
	# fighter from the nearest wall, and the falls have fixed sunshafts.
	side=clampf(((float(p.right_wall)+32.)*.5-p.x)/116.,-1.,1.)
	if stage==1:side=-side
	if stage==4:side=-1.
	var light:=side * signf(transform.x.x)
	var power:=0.
	if p.state==p.State.ATTACK:
		var move:Dictionary=p.moves[p.move]
		var attack:=float(move.start)
		power=smoothstep(attack-5.,attack,float(p.age))*(1.-smoothstep(attack,attack+8.,float(p.age)))
	elif p.state==p.State.BLOCK:
		power=.68
	mat.set_shader_parameter("cell_a" if i==0 else "cell_b", Vector4(cell.position.x,cell.position.y,cell.size.x,cell.size.y))
	mat.set_shader_parameter("pose_a" if i==0 else "pose_b", Vector4(scale.x,scale.y,light,power))
	for corner in CORNERS:
		quad.append(transform*(dest.position+corner*dest.size))

func _stamp(canvas:Node2D, points:PackedVector2Array, layer:int, tint:Color) -> void:
	# UVs outside the normal source range identify just this quad. The vertex
	# shader remaps them into the real atlas cell before any texture lookup.
	var tag:=Vector2(-8.*(1+seat),-8.*layer)
	var uv:=PackedVector2Array([tag,tag+Vector2.RIGHT,tag+Vector2.ONE,tag+Vector2.DOWN])
	canvas.draw_polygon(points,PackedColorArray([tint]),uv,sheet)

func ground(canvas:Node2D, p, floor_y:float, skip:float, platform:bool) -> void:
	var bounds:=Vector2(-4096.,4096.)
	if platform:
		for ledge in canvas.duel.platforms:
			if ledge.y==floor_y-280. and p.x>=ledge.x_from and p.x<=ledge.x_to:
				bounds=Vector2(ledge.x_from,ledge.x_to)
				break
	canvas.material.set_shader_parameter("floor_a" if seat==0 else "floor_b",bounds)
	var lift:=smoothstep(1.,119.,floor_y-280.-p.y+skip)
	var height:float=280.+p.y-skip
	var length:=.079 if platform else .106
	var shadow:=PackedVector2Array()
	for point in quad:
		var depth:float=height-point.y
		shadow.append(Vector2(lerpf(point.x,p.x,.26*lift)-side*depth*.31,
				floor_y+depth*length*(1.-.27*lift)))
	_stamp(canvas,shadow,SHADOW,Color(1,1,1,.51-.35*lift))
	if p.state==p.State.DASH and p.kind not in [3,4,5] and not canvas.debug_suppress_combat_fx and MobileDisplay.options.trails and not canvas.hud.reduced:
		for n in [2,1]:
			var delta:=Transform2D(0., Vector2(-p.direction*12*n,0))
			_stamp(canvas,delta*quad,ECHO,Color(1,1,1,.24 if n==1 else .115))

func body(canvas:Node2D,tint:Color) -> void:
	canvas.draw_set_transform(Vector2.ZERO)
	_stamp(canvas,quad,BODY,tint)
