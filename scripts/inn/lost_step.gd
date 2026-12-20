extends RefCounted
## A directional ground shadow. Never move the actor, its contact shadow or
## the camera. The lost step is a local animation, not a persistent quest flag.
var age=3.
var zone=false
var stepped=false
var was_walking=false
var direction=1
var start=0.
var pace=0.
var stride=0
var voice_done=true
var extra=0.
var ahead=false

func advance(c,dt:float):
	var visible=c.r.room=="path" and c.site()=="path" and not c.r.flags.has("shade")
	if not visible:
		zone=false
		age=3.
		stepped=false
		was_walking=false
		return
	var x:float=c.r.x
	if not zone:
		age=3.
		stepped=false
		was_walking=false
	zone=true
	# On a straight run everyone passes this patch of light. A player who
	# investigates by stopping in the light gets the same half-step in place.
	var triggered=not stepped and x>=487. and x<655. and c.walking
	var halted=was_walking and not c.walking and x>275 and x<685.
	if c.grounded and age>1.75 and (halted or triggered):
		age=0.
		stepped=true
		direction=c.face
		start=x
		ahead=triggered
		voice_done=false
	elif c.walking:
		pace=c.gait_phase
		stride=8 if absf(c.speed)>155. else 0
	was_walking=c.walking
	age+=dt
	if age>=.282 and not voice_done and age<1.1:
		voice_done=true
		if c.grounded and absf(x-start)<90.:c.music.cue("step")
	extra=direction*16.*smoothstep(.025,.332,age)*(1.-smoothstep(.84,1.45,age))
	if x<198. and age>1.8:stepped=false

func paint(c,lead,feet:Vector2,face:int,idx:int):
	if not zone or c.mode!="walk" or c.r.flags.has("shade") or c.site()!="path":return
	var amount=smoothstep(164.,274.,c.r.x)*(1.-smoothstep(681.,793.,c.r.x))
	if amount<.001:return
	var side=face
	var opacity=amount*lerpf(.67,.35,clampf((280.-feet.y)*.012,0.,1.))
	if age<1.51 and c.grounded:
		if age<.36:
			idx=64+stride+int(ceil(4.*age/.36)+(c.gait_phase if ahead else pace))%8
			side=direction
		elif age<.91:
			idx=0 if age<.44 else 2
			side=direction if age<.44 else -direction
		else:
			side=-direction
			idx=64+int((age-.91)*9.)%8
	var delta=roundf(extra if age<1.51 and c.grounded else 0.)
	var anchor=Vector2(feet.x+delta,280.)
	# The low western sun projects the silhouette onto the foreground flagstones.
	var ground=Transform2D(Vector2(float(side),0.),Vector2(.91,-.52),anchor)
	var source=lead.sheet_for(idx)
	var src=lead.rect_for(idx)
	c.draw_set_transform_matrix(ground)
	c.draw_texture_rect_region(source,Rect2(-48,-69,96,72),src,Color(.064,.077,.18,opacity))
	c.draw_set_transform(Vector2.ZERO)
