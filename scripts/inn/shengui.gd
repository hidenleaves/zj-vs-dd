extends RefCounted
# One sheet, feet at (48,69). Offsets never move the collision body.
const DIR="res://assets/inn/folio/shengui"
var sheet=load(DIR+"_pose.webp")
var white_crane:Texture2D

# A sampled VisualPose owns this AtlasTexture. The next sample resets its
# atlas. Neither the shared display source nor ContactAtlas is modified.
func outfit(pose):
	if pose.character_id!="xuanyi":return
	if not white_crane:white_crane=load("res://assets/inn/scroll/white_crane.webp")
	var region_view=pose.texture() as AtlasTexture
	region_view.atlas=white_crane
var badge=load(DIR+"_badge.webp")
const Post=preload("postmark.gd")
var encounter:=""
var sentry=preload("sentry.gd").new()
var stray=preload("stray.gd").new()

static func echo_tint(id:String,light:Color)->Color:
	if id=="guard":return Color(.37,.35,.56)
	return light

static func eyes(c,id:String,at:Vector2,face:int,tick:int):
	var side=Vector2(face,1)
	var base=at+(Vector2(4,-48) if id=="guard" else Vector2(5,-46))*side
	var glow=.82+.17*sin(tick*.04)
	c.draw_line(base,base+side*Vector2(5.,1.),Color(1.,.16,.16,glow),1.35)
var stage_tint=Color.WHITE
var stage_rim=Color("ffc15c67")
const Motion=preload("res://scripts/characters/xuanling/motion.gd")
var is_atlas_motion=true
var anchor=Vector2(48,69)
var pose_scale=1.
var visual_offset=Vector2.ZERO
var facing=1
var region=AtlasTexture.new()
var current=16
func texture():return region
func facing_scale(side):return side

var state_time:=0
var last_state:=-1
var walked:=0.
var previous_x:=0.

func advance(p):
	if last_state!=p.state:
		state_time=0
		last_state=p.state
	else:state_time+=1
	if p.moving:walked+=absf(p.x-previous_x)
	previous_x=p.x
	facing=p.visual_facing
	current=choose(p)
	visual_offset.x=0.
	if p.state==p.State.ATTACK and p.move!=5:
		var spec=p.moves[p.move]
		var reach=10 if p.move in [1,4,7,9] else 6
		visual_offset.x=facing*roundf(reach*smoothstep(0,spec.start,p.age)*(1.-smoothstep(spec.start+spec.active,spec.end,p.age)))
	region.atlas=sheet
	region.region=Rect2(current%4*96,current/4*72,96,72)

# High-density display only. texture() still exposes the original collision mask.
var display=load("res://assets/inn/scroll/hero.webp")
var quiet=load("res://assets/inn/scroll/repose.webp")
var journey:Texture2D
var flight:Texture2D
func sheet_for(index:int):
	if index>=88:
		if not flight:flight=load("res://assets/inn/scroll/flight.webp")
		return flight
	if index>=64:
		if not journey:journey=load("res://assets/inn/scroll/journey.webp")
		return journey
	return quiet if index>=48 else display

static func rect_for(index:int)->Rect2:
	var frame=index-(88 if index>=88 else 64 if index>=64 else 48 if index>=48 else 0)
	return Rect2(frame%4*192,frame/4*144,192,144)

func pose(canvas,feet:Vector2,face:int,index:int,tint:Color,rim:Color):
	var atlas=sheet_for(index)
	var src=rect_for(index)
	if index in [75,79]:feet.y-=4.
	canvas.draw_set_transform(feet.round(),0,Vector2(face,1))
	canvas.draw_texture_rect_region(atlas,Rect2(-48.5,-69.5,96,72),src,Color(rim,rim.a*.76))
	canvas.draw_texture_rect_region(atlas,Rect2(-48,-69,96,72),src,tint)
	canvas.draw_set_transform(Vector2.ZERO)

func explore(c,feet,face,moving,air,tint,rim):
	var age:float=c.t-c.feedback.started
	var idx=[0,1,2,3,2,1][int(c.t*3)%6]
	if air:idx=flight_pose(c.vy/(334. if c.high_path() else 405.))
	elif c.t-c.feedback.landing<.083:idx=95
	elif moving:
		var phase=int(c.gait_phase)%8
		idx=(72 if absf(c.speed)>155 else 64)+phase
	elif age>=0 and c.feedback.id=="letter" and (c.mode=="talk" or age<.76):
		idx=48+[8,9,9,10,10,11,11,9][mini(7,int(age*6))]
	elif age>=0 and c.feedback.id=="jade" and c.mode=="talk":
		idx=48+[13,14,14,15][mini(3,int(age*6))]
	elif age>=0 and age<2.1 and c.feedback.kind=="bed" and c.mode=="walk":
		idx=48+[1,2,3,4,4,5,5,6,6,7,7,4,3,2,1][mini(14,int(age*7.2))]
	elif age>=0 and age<1.8 and c.feedback.id in ["sunset","silhouette","watch","painting","record","chain","mooring","scar","bell","windbell"]:
		idx=60 if age<1.23 else 61
	elif age>=0 and age<.75 and c.feedback.kind in ["loot","box","fox","gear","stone","echo"]:
		idx=[61,62,62,62,62,61,13,15][int(age*10)]
	elif c.mode=="talk":idx=12 if c.feedback.kind=="npc" else 15
	if c.r.room=="path":c.lost_step.paint(c,self,feet,face,idx)
	pose(c,feet,face,idx,tint,rim)

static func flight_pose(speed:float)->int:
	if speed<-.89:return 88
	if speed<-.66:return 89
	if speed<-.34:return 90
	if speed<-.09:return 91
	if speed<.21:return 92
	if speed<.58:return 93
	return 94

func sound(music,p):
	if p.state==p.State.ATTACK:
		if p.move==5 and p.age==1:music.cue("bell")
		if p.age==p.moves[p.move].start:music.cue("art" if p.move==5 else "jump")
	elif p.moving and p.grounded and state_time%12==0:music.cue("step")

func attack_pose(p):
	var spec=p.moves[p.move]
	var elapsed=p.age-int(spec.start)
	var windup=elapsed<0
	var recovery=elapsed>=int(spec.active)
	if p.move==5:
		if windup:return 44 if p.age<24 else 45 if p.age<47 else 28
		return 46 if not recovery else 47
	if recovery:return 27 if p.move in [3,6,9] and elapsed<spec.active+6 else 23
	match p.move:
		1:return 20 if windup else 21
		2:return 24 if windup else 22
		3:return 24 if windup else 25
		4:return 28 if windup else 30
		9:return 26 if windup else 31
		6:return 9 if windup else 26
		7:return 20 if windup else [21,22,29,22,21][mini(4,elapsed/4)]
	return 20 if windup else 29

func choose(p):
	if p.health<=0 and not p.ko_held:return 40 if p.grounded else 38
	match p.state:
		p.State.ATTACK:return attack_pose(p)
		p.State.GUARD:return 18
		p.State.BLOCK:return 19
		p.State.DASH:return 32+(state_time/3)%4
		p.State.STUN:return 38 if not p.grounded else 36 if state_time<5 else 37
		p.State.DOWN,p.State.KO:return 40 if p.grounded else 39
		p.State.RISE:return 41+mini(2,state_time/4)
	if not p.grounded:return 9 if p.vy<0 else 10
	if p.moving:return 32+int(walked/12.)%4
	return 16 if state_time%72<46 else 17

func battle(c,p,_tick:int):
	var idx=47 if c.duel.result!="" and p.health>0 else current
	# Only the overlay pose changes. Never replace the simulation's source mask.
	if c.duel.result=="":
		if p.state==p.State.ATTACK and p.move==5:
			var elapsed=p.age-p.moves[5].start
			idx=80+(0 if elapsed< -49 else 1 if elapsed< -33 else 2 if elapsed< -17 else 3 if elapsed< -6 else 4 if elapsed<0 else 5 if elapsed<12 else 6 if elapsed<30 else 7)
		elif not p.grounded and p.state==p.State.FREE:
			idx=flight_pose(p.vy/14.)
		elif p.moving and p.grounded and p.state==p.State.FREE:
			idx=72+int(walked/13.)%8
	var feet=Vector2(Motion.pose_x(p),p.y+280)+visual_offset
	var tint=stage_tint.lerp(Color("ffa2a7"),c.chapter_night*.45)
	var rim=Color("ff4869bd") if c.chapter_night>0 else stage_rim
	if p.state==p.State.STUN and state_time<3:tint=Color("ffb7a4")
	var lift=clampf(-p.y/145.,0.,1.)
	c.draw_set_transform(Vector2(Motion.pose_x(p),280.),0.,Vector2(1.,.18))
	c.draw_circle(Vector2.ZERO,22.-7.*lift,Color("160d1b",.58-.28*lift))
	c.draw_set_transform(Vector2.ZERO)
	Post.action(c,p,feet,state_time,idx)
	pose(c,feet,facing,idx,tint,rim)
