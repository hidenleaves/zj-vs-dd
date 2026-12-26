extends Node2D
# A private idle pose, never attached to a running duel.
const Duel = preload("res://scripts/combat/duel.gd")
const Weapons = preload("res://scripts/presentation/equipped_weapons.gd")
const FOX = preload("res://assets/characters/xuanling/hd/idle.png")
const BOXER_IDLE := [preload("res://assets/characters/boxer/hd/idle.png"),
		preload("res://assets/characters/boxer/left/hd/idle.png")]
const BOT = preload("res://assets/arena/robot.webp")
const Roster = preload("res://scripts/characters/roster.gd")
# This order is for the lobby rotation only. The lobby uses Chinese aliases.
const ORDER := Roster.LOBBY_ORDER
const ALIASES := {"zj":"机甲"}


func display_title() -> String:
	var id:String=Roster.IDS[ORDER[slot]]
	return ALIASES.get(id,Roster.CHARACTER_NAMES[id])


var fighter := Duel.Fighter.new(320)
var motion
var slot := -1
var tick := 0

func show_slot(index:int, face:int) -> void:
	if slot==index and fighter.face==face: return
	slot=index
	var card:int=ORDER[index]
	fighter.select(Roster.KINDS[card],card==Roster.SPIRIT_SLOT)
	fighter.face=face
	fighter.visual_facing=face
	motion=Duel.motion_for(fighter)
	texture_filter=TEXTURE_FILTER_NEAREST
	_physics_process(0)

func _physics_process(_delta:float) -> void:
	if not visible or slot<0: return
	tick+=1
	if motion!=null: motion.advance(fighter)
	queue_redraw()

func _draw() -> void:
	if slot<0: return
	if slot==0:
		var frame:int=motion.frame%16
		draw_set_transform(Vector2.ZERO,0,Vector2(fighter.face,1))
		draw_texture_rect_region(FOX,Rect2(-40,-58,80,64),Rect2(frame%4*320,frame/4*256,320,256))
	elif motion==null:
		var frame:=Duel.Pixels.robot_frame(fighter,tick)
		draw_set_transform(Vector2.ZERO,0,Vector2(fighter.face,1))
		draw_texture_rect_region(BOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),Color("7dfff8"))
	elif fighter.kind == 1:
		# Use the same two idle sheets as combat without loading the whole move set.
		var cell := (motion.texture() as AtlasTexture).region
		draw_texture_rect_region(BOXER_IDLE[int(fighter.face < 0)], Rect2(-40, -58, 80, 64),
				Rect2(cell.position * 2, cell.size * 2))
	elif fighter.kind==8:
		draw_set_transform(motion.visual_offset,0,Vector2(fighter.face,1)*motion.pose_scale)
		draw_texture(motion.texture(),-motion.anchor)
	elif fighter.kind==7:
		motion.draw_weapon(self,Vector2.ZERO,fighter,true)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(motion.texture(),motion.body_rect(Vector2.ZERO),false)
		motion.draw_weapon(self,Vector2.ZERO,fighter,false)
	elif fighter.kind in [4,5]:
		var art=motion.drawing_pose(fighter)
		var feet:Vector2=art.visual_offset
		var face:=float(art.facing_scale(art.facing))
		var k:=float(art.pose_scale)
		Weapons.draw_behind(self,fighter,art,feet,0,face,k,Color.WHITE)
		draw_set_transform(feet,0,Vector2(face*k,k))
		draw_texture(art.texture(),-art.anchor)
		draw_set_transform(Vector2.ZERO)
		Weapons.draw_front(self,fighter,art,feet,0,face,k,Color.WHITE)
	else:
		var pivot:=Vector2(72,89) if fighter.kind==6 else Vector2(motion.pivot()) if fighter.kind==3 else Vector2(40,58)
		if fighter.kind==2 and motion.using_sheet: pivot=Vector2(120,96)
		draw_texture(motion.texture(),-pivot)
		if fighter.kind == 3:
			preload("res://scripts/presentation/fx/ink.gd").brush(self,fighter,motion,Vector2.ZERO)
