extends RefCounted
## One per entering stand-in. The source page, prop pass and stage shadow
## all use the same authored drawing. Never retain a fighter or mutate a rig.
const Roster=preload("res://scripts/characters/roster.gd")
const Fighters=preload("res://scripts/presentation/intro_fighters.gd")
const Blades=preload("res://scripts/presentation/intro_blades.gd")
const DEST:=Rect2(-44,-66,88,72)
const CELL:=Vector2(176,144)
const PIVOT:=Vector2(88,132)
const ECHO_SPAN:=preload("res://scripts/combat/bout_clock.gd").BOND_TICKS
var duel_pair:=false
var answer:=false
var relay_pair:=false
var id:String
var home:Vector2i
var grounded:bool
var sheet:Texture2D
var fox:Texture2D
var vow:Texture2D
var frame:=-1
var age:=-1
var echo:=""
var offset:=Vector2.ZERO
var part:Script
var current:Dictionary
var anchor:=PIVOT
var is_atlas_motion:=false
var _entry_tex:=AtlasTexture.new()
func texture()->Texture2D:
	_entry_tex.atlas=sheet
	_entry_tex.region=region()
	_entry_tex.filter_clip=true
	return _entry_tex


func _init(key:String,p):
	id=key
	is_atlas_motion=key in ["qingya","xuanyi"]
	home=Vector2i(p.x,p.y)
	grounded=p.grounded
	part=Blades if key in ["xuanyi","qingya","yanqiu","yanchi"] else Fighters
	sheet=load(Roster.ENTRY_ROOT%key+"arrival.png")
	if key=="xuanling":
		fox=load(Roster.ENTRY_ROOT%key+"ashuang.png")
		vow=load(Roster.ENTRY_ROOT%key+"vow.png")


func rest(p)->void:
	p.x=home.x
	p.y=home.y
	p.grounded=grounded
	offset=Vector2.ZERO


func wait_for_bell(p,remaining:int)->void:
	# Only the two neutral hand drawings. No talisman, pet or active cue.
	age=-1
	frame=int(remaining>=53 and remaining<94)
	if not p.has_meta(&"intro_art"):p.set_meta(&"intro_art",self)


func sample(p,pose,t:int,shared:int)->void:
	# Both sides react in the same wide shot. A replacement is the only
	# arrival, but the fighter on stage responds with their own hands.
	echo=""
	if shared>=0 and shared<ECHO_SPAN:
		t=shared
		echo=p.get_meta(&"intro_bond","")
	age=t
	frame=-1
	if t>=0:part.apply(self,p,pose)
	if frame>=0:
		if not p.has_meta(&"intro_art"):p.set_meta(&"intro_art",self)
	elif p.has_meta(&"intro_art"):p.remove_meta(&"intro_art")


func region()->Rect2:
	var columns:=sheet.get_width()/int(CELL.x)
	return Rect2(Vector2(frame%columns,frame/columns)*CELL,CELL)


func transform(p)->Transform2D:
	var axis:=Vector2(p.face,1)
	return Transform2D(0.,axis,0.,Vector2(p.x,280+p.y)+offset*axis)


func paint(c:Node2D,p,pose,skin,quiet:bool)->void:
	c.draw_set_transform(Vector2.ZERO)
	part.draw(c,p,pose,self,true,quiet)
	if skin:skin.body(c,Color.WHITE)
	else:
		c.draw_set_transform_matrix(transform(p))
		c.draw_texture_rect_region(sheet,DEST,region())
	c.draw_set_transform(Vector2.ZERO)
	part.draw(c,p,pose,self,false,quiet)
	c.draw_set_transform(Vector2.ZERO)
