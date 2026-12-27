extends "res://scripts/presentation/intro_art.gd"
## Victory is sampled on the committed curtain clock. These are stage doubles
## using the existing full-body and companion sheets, with no attack commands.
const Parasol=preload("res://scripts/presentation/intro_parasol.gd")
const Watch=preload("res://scripts/presentation/victory_watch.gd")
# Each pair is (curtain tick, drawing). Tick 16 is the first solo exposure.
const THANKS:=[
	0,15, 23,14, 29,13, 33,12, 37,35, 42,11, 46,34, 50,33, 55,24, 59,25,
	63,26, 68,27, 72,28, 76,29, 80,30, 85,9, 97,10, 104,31, 110,32,
	118,33, 128,34, 141,11, 151,35, 163,12, 178,35, 194,12, 205,35]
const CALL:=[
	0,0, 25,1, 33,0, 42,16, 51,17, 58,18, 65,19, 74,22, 79,20,
	84,21, 90,22, 104,21, 113,20, 126,21, 135,22, 147,21, 161,20, 173,21,
	186,22, 197,21]
const FUR:=[
	0,0, 26,1, 39,2, 43,3, 50,4, 55,5, 60,6, 64,7, 68,8, 71,9,
	74,11, 77,16, 81,17, 87,18, 96,13, 106,18, 117,12, 131,14,
	140,16, 151,16, 168,14, 176,16, 197,16]
const SALUTE:=[
	0,15, 25,35, 32,30, 38,29, 43,28, 49,12, 55,24, 62,9, 69,25,
	74,10, 82,26, 89,11, 96,27, 105,11, 111,26, 118,10, 124,25,
	130,9, 137,24, 143,28, 149,29, 154,30, 161,31, 169,32, 181,33, 194,32, 203,33]
const ANSWER:=[
	0,0, 31,1, 38,8, 45,36, 49,37, 55,38, 60,39, 66,40, 73,41,
	79,42, 84,43, 88,44, 92,45, 96,46, 102,45, 110,47, 117,9,
	124,47, 132,45, 138,44, 144,43, 151,42, 158,41, 165,40, 172,41,
	183,40, 198,41]
const REPAIR:=[
	0,15, 24,0, 31,16, 36,1, 40,17, 45,2, 54,18, 59,3, 65,4, 72,19,
	77,5, 83,20, 93,21, 99,5, 106,19, 112,4, 120,3, 126,18, 132,2,
	141,17, 149,1, 156,16, 161,35, 166,34, 171,24, 176,9, 181,25, 186,10, 192,26, 197,11, 204,27]
var parasol_time:=0
var watch:Watch


func _init(key:String,p):
	super(key,p)
	echo="curtain"
	duel_pair=key=="qingya"
	if key=="yanchi":
		watch=Watch.new()
		sheet=watch.tex


func region()->Rect2:
	if watch:return Rect2(Watch.PHOTO+Watch.CROP.position,Watch.CROP.size)
	return super()


func close(p,pose,t:int):
	age=t
	match id:
		"boxer":frame=Fighters._cel(THANKS,t)
		"qingya":frame=Fighters._cel(Blades.VICTORY_Q,t)
		"xuanyi":frame=Fighters._cel(Blades.VICTORY_X,t)
		"xuanling":frame=Fighters._cel(CALL,t)
		"yanchi":frame=27
		"moqianji":_partner(p,t)
		"shenbaiye":
			# Bailu slowly parts her free hand and inclines her head. Hold the
			# bowed drawing through the line, and return to the carried parasol.
			parasol_time=125-roundi(64.*smoothstep(16.,46.,t))+roundi(13.*smoothstep(46.,75.,t))+roundi(51.*smoothstep(91.,151.,t))
			frame=Parasol.cel(parasol_time)
			pose._weapon_origin=Vector2(p.x,280+p.y)
	if not p.has_meta(&"intro_art"):p.set_meta(&"intro_art",self)


static func night(pose,t:int):
	# Her hand, case and sword are sampled together by the existing night
	# rig. Keep the blade close until the final word, then lower the point.
	pose.actions.rest=roundi(67.*smoothstep(15.,65.,t)+72.*smoothstep(79.,132.,t))


func _partner(p,t:int):
	var w=p.works
	var intact:bool=w.health>0
	frame=Fighters._cel(SALUTE if intact else REPAIR,t)
	# Keep the two silhouettes in conversation. The pilot looks into the
	# stage and Wu Qiao turns to him, independent of their combat positions.
	var gap:=roundi(57.-11.*smoothstep(21.,70.,t)-5.*(smoothstep(79.,89.,t)-smoothstep(106.,121.,t))) if intact else 36
	w.x=p.x+gap*p.face
	w.face=-p.face
	w.y=p.support_y
	p.set_meta(&"intro_ape",Fighters._cel(ANSWER,t) if intact else 10)
	# The seated drawing holds without restoring health or waking the controller.
	if w.bird.state==w.Bird.READY:
		var phase:=clampf((t-17.)/65.,0.,1.)
		w.bird.pos=Vector2i(p.x+p.face*roundi(lerpf(-31.,12.,phase)),p.y-roundi(78.+11.*phase+2.*sin(t*.07)))
		p.set_meta(&"intro_bird",55 if t>=84 else 1)


func _fox(c,p,behind:bool):
	# The fox starts at his shoulder, bounds over his head on the call,
	# looks up from the supporting palm and curls up instead of being fired.
	if behind!=(age<60):return
	var point:=Vector2(-23.,-47.)
	if age<39:
		point.y-=sin((age-16)*.12)
	elif age<57:
		point=point.bezier_interpolate(Vector2(-20,-76),Vector2(21,-83),Vector2(34,-64),(age-39.)/18.)
	elif age<78:
		point=Vector2(34,-64).bezier_interpolate(Vector2(43,-42),Vector2(32,-24),Vector2(19,-18),(age-57.)/21.)
	else:
		var palm:Vector2={20:Vector2(18.5,-15.),21:Vector2(19.,-16.5),22:Vector2(18.5,-19.5)}[frame]
		point=palm
		if age>138:point.y+=.45*sin((age-138.)*.12)
	var k:=Fighters._cel(FUR,age)
	var axis:=Vector2(p.face,1)
	c.draw_set_transform(Vector2(p.x,280+p.y)+point*axis,0.,axis)
	c.draw_texture_rect_region(fox,Rect2(-16,-12,32,24),Rect2(k%4*64,k/4*48,64,48))


func _weapon(c,p,pose,behind:bool,quiet:bool):
	match id:
		"xuanling":_fox(c,p,behind)
		"xuanyi","qingya":Blades.draw(c,p,pose,self,behind,true)
		"shenbaiye":
			if not c.debug_suppress_weapons:
				Fighters.Parasol._parasol(c,pose,Vector2(p.x,280+p.y),parasol_time,frame,behind,quiet)


func paint(c:Node2D,p,pose,skin,quiet:bool)->void:
	c.draw_set_transform(Vector2.ZERO)
	if watch:
		watch.paint(c,p,age,skin)
		return
	_weapon(c,p,pose,true,quiet)
	c.draw_set_transform(Vector2.ZERO)
	if skin:skin.body(c,Color.WHITE)
	else:
		c.draw_set_transform_matrix(transform(p))
		c.draw_texture_rect_region(sheet,DEST,region())
	c.draw_set_transform(Vector2.ZERO)
	_weapon(c,p,pose,false,quiet)
	c.draw_set_transform(Vector2.ZERO)
