extends RefCounted
## Screen-space framing for the versus modes only. The two anchors are the
## players' real feet and the extents include an unscaled name tag.
const Motion=preload("res://scripts/characters/xuanling/motion.gd")
const BoxerMotion=preload("res://scripts/characters/boxer/motion.gd")
const TOP:=64.
const FLOOR:=296.
const EDGE:=32.
const MAX_ZOOM:=1.48
const CAST_ZOOM:=1.55

static func pose(a,i:int)->float:
	var p=a.players[i]
	if p.kind==1 and a.costumes[i]!=null:
		return float(BoxerMotion.battle_x(p))
	return float(Motion.pose_x(p) if a.costumes[i]!=null else p.x)

static func _horizontal(a,left:float,right:float,z:float)->Vector2:
	# Let the outside architecture enter the shot when both fighters are near
	# one wall. Ease back to symmetric framing on very large height differences.
	var world:float=a.players[0].right_wall+32.
	var mid:=(left+right)*.5
	var extra:=0.
	if not a.hud.reduced and a.record_mode_override!="tutorial":
		extra=96.*smoothstep(74.,200.,320.-minf(mid,world-mid))*(1.-smoothstep(96.,288.,right-left))
		extra*=smoothstep(0.,43.,a.duel.tick)*smoothstep(.73,1.,z)
	var width:=640.-world*z
	var near:=width*.5 if width>0. else width
	var far:=width*.5 if width>0. else 0.
	var xmin:=maxf(EDGE-left*z,near-extra)
	return Vector2(xmin,maxf(xmin,minf(640.-EDGE-right*z,far+extra)))

static func tag_lift(a,i:int)->float:
	var p=a.players[i]
	var rise:=0.
	if p.kind==3 and a.costumes[i]!=null:
		rise+=a.costumes[i].skip_height()
	if p.state==p.State.ATTACK and p.move==5:
		if p.kind==2:rise+=22.*smoothstep(1,7,p.age)*(1.-smoothstep(11,17,p.age))
		elif p.spirit:rise+=21.*smoothstep(1,15,p.age)*(1.-smoothstep(88,103,p.age))
	var other=a.players[1-i]
	if other.spirit and other.state==other.State.ATTACK and other.move==5 and absi(other.x-p.x)<260:
		rise+=22.*smoothstep(10,22,other.age)*(1.-smoothstep(87,99,other.age))
	return rise

static func _baseline(a,z:float)->float:
	# Raise the camera with a shared rooftop, not with every jump. Use the
	# lower of the two takeoff points until either fighter starts to fall.
	var ground:=280.-280.*z
	if a.hud.reduced or a.record_mode_override=="tutorial":return ground
	var height:=minf(-maxf(a.players[0].support_y,a.players[0].y),
			-maxf(a.players[1].support_y,a.players[1].y))
	# Reserve a strip of visible floor below the fighters. Ease the
	# lift out on shared ledges, which already have space beneath the feet.
	var lift:=23.*smoothstep(0.,43.,float(a.duel.tick))*(1.-smoothstep(0.,72.,height))
	return minf(34.+maxf(0.,ground),ground-lift+maxf(0.,height*z-24.)*smoothstep(24.,72.,height))

static func frame(a,shake:Vector2,accent:=0.):
	var cast:bool=not a.cinematic.is_empty() and not a.hud.reduced
	var x0:=pose(a,0)
	var x1:=pose(a,1)
	var left:=minf(x0,x1)
	var right:=maxf(x0,x1)
	var highest:=minf(215.+a.players[0].y-tag_lift(a,0),215.+a.players[1].y-tag_lift(a,1))
	# Retain a piece of the roof even at the apex of two simultaneous jumps.
	var low:=maxf(185.,280.+maxf(a.players[0].y,a.players[1].y))
	var top:=TOP+19.
	if a.record_mode_override=="tutorial":top=94.
	if a.hud.round_mark!="":top=101.
	# Use fixed screen space for the tag so a skyward move cannot shrink it away.
	var safe:=minf((640.-2.*EDGE)/maxf(1.,right-left),(FLOOR-top)/maxf(1.,low-highest))
	var target:=1.
	if not a.hud.reduced and a.record_mode_override!="tutorial":
		var closeness:=1.-smoothstep(112.,462.,right-left)
		target+=(MAX_ZOOM-1.+accent)*closeness*smoothstep(0.,43.,float(a.duel.tick))
	var z:=float(a.camera_zoom)
	var requested:=minf(target,safe)
	if cast:
		_cast(a,requested,left,right,highest,low,top)
		return
	var amount:=.19 if requested<z else .076
	z=lerpf(z,requested,amount)
	if absf(z-requested)<.001:z=requested
	z=minf(z,safe)
	var bounds:=_horizontal(a,left,right,z)
	var xmin:=bounds.x
	var xmax:=bounds.y
	var ymin:=top-highest*z
	var ymax:=FLOOR-low*z
	var tx:=clampf(320.-(left+right)*.5*z,xmin,xmax)
	var baseline:=_baseline(a,z)
	var ty:=clampf(baseline,ymin,ymax)
	# A catch-up limit prevents a preceding letterbox shot drifting past the action.
	a.camera_zoom=z
	a.camera_x=clampf(lerpf(a.camera_x,tx,.19),xmin,xmax)
	a.camera_y=clampf(lerpf(a.camera_y,ty,.23),ymin,ymax)
	a.scale=Vector2.ONE*z
	a.position=Vector2(roundf(clampf(a.camera_x+shake.x,EDGE-3.-left*z,643.-EDGE-right*z)),
			roundf(clampf(a.camera_y+shake.y,ymin-1.,ymax+2.)))

static func cast_x(actor_x:float,z:float,wall:float=608.)->float:
	return clampf(320.-actor_x*z,640.-(wall+108.)*z,76.*z)

static func _cast(a,wide:float,left:float,right:float,high:float,low:float,top:float):
	# Dramatic close-up with a bounded side extension at each wall.
	var actor:int=a.cinematic.player
	var p=a.players[actor]
	var z:=move_toward(float(a.camera_zoom),CAST_ZOOM,.045)
	var tx:=cast_x(pose(a,actor),z,p.right_wall)
	var ty:float=180.-(250.+p.y)*z
	var remain:int=a.cinematic.total-a.cinematic.age
	if a.cinematic.phase==&"stop" and remain<=16:
		# Release to the two-player shot during the end of the actual hold. Never
		# defer the move until the active frame, including for a wall cast.
		var normal_x:=320.-(left+right)*.5*wide
		var bounds:=_horizontal(a,left,right,wide)
		normal_x=clampf(normal_x,bounds.x,bounds.y)
		var normal_y:=clampf(_baseline(a,wide),top-high*wide,FLOOR-low*wide)
		var f:=smoothstep(1.,16.,remain)
		var tight_x:=cast_x(pose(a,actor),CAST_ZOOM,p.right_wall)
		var tight_y:float=180.-(250.+p.y)*CAST_ZOOM
		z=lerpf(wide,CAST_ZOOM,f)
		a.camera_x=lerpf(normal_x,tight_x,f)
		a.camera_y=lerpf(normal_y,tight_y,f)
	else:
		a.camera_x=move_toward(float(a.camera_x),tx,24.)
		a.camera_y=move_toward(float(a.camera_y),ty,24.)
	a.camera_zoom=z
	a.position=Vector2(roundi(a.camera_x),roundi(a.camera_y))
	a.scale=Vector2.ONE*z
