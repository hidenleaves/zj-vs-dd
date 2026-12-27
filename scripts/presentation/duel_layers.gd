extends RefCounted
## Per-seat layers are only needed when two identical fighters are on stage.
## They reuse the original render functions and atlas cells. Never duplicate
## the simulation or an entire viewport for an alternate costume.
const Light=preload("res://scripts/presentation/fighter_light.gd")
const Palette=preload("res://scripts/presentation/mirror_palette.gd")
const SHARED=["key_light","fill_light","cell_b","pose_b","floor_b"]

class Sheet extends Node2D:
	const BRIDGE=[&"camera_zoom",&"chapter_lead",&"cinematic",&"costumes",&"debug_boxes",
		&"debug_current_hits",&"debug_history_hits",&"debug_history_ttl",&"debug_suppress_combat_fx",
		&"debug_suppress_weapons",&"duel",&"adventure_battle",&"battle_intro",&"chapter_duel",
		&"venue",&"hud",&"impact_art",&"players",&"sparks"]
	var owner_scene:Node2D
	var page:int
	var paint:Callable
	var frame

	func _get(property:StringName):
		# Do not forward engine properties (visible, material, transform).
		if property in BRIDGE and is_instance_valid(owner_scene):return owner_scene.get(property)
		return null

	func _draw():
		if visible and frame and paint.is_valid():paint.call(self,frame,page)


var panels:Array[Sheet]=[]
var alt:ShaderMaterial
var active:=false
var index:=-1

func install(scene:Node2D,render:Callable):
	if not panels.is_empty():return
	if scene.duel.relay:
		var teams:Array=scene.duel.relay.teams
		if not teams[0].any(func(id):return id in teams[1]):return
	elif Palette.variant_for(scene.duel.players)<0:return
	for n in 7:
		var sheet:=Sheet.new()
		sheet.name=["BackLeft","BackRight","LeadLeft","LeadRight","GearLeft","GearRight","Contact"][n]
		sheet.page=n
		sheet.owner_scene=scene
		sheet.paint=render
		sheet.top_level=true
		sheet.hide()
		scene.add_child(sheet)
		panels.append(sheet)
	alt=ShaderMaterial.new()
	alt.shader=Light.LIGHT


func submit(scene:Node2D,frame,primary:ShaderMaterial)->bool:
	if panels.is_empty():return false
	var players:Array=frame.actors
	var style:=Palette.variant_for(players)
	if style<0 or not primary:
		if active:
			for sheet in panels:
				sheet.hide()
				sheet.frame=null
			index=-1
			active=false
		return false
	if index!=style:
		Palette.configure(alt,style)
		index=style
	for key in SHARED:alt.set_shader_parameter(key,primary.get_shader_parameter(key))
	for sheet in panels:
		sheet.frame=frame
		sheet.global_transform=scene.global_transform
		sheet.material=alt if sheet.page%2==1 else primary
		if not active:sheet.show()
		sheet.queue_redraw()
	active=true
	return true
