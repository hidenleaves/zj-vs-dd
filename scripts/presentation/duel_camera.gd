extends RefCounted
## Screen-space framing for the versus modes only. The two anchors are the
## players' real feet and the extents include an unscaled name tag.
const Clock=preload("res://scripts/combat/bout_clock.gd")
const Motion=preload("res://scripts/characters/xuanling/motion.gd")
const BoxerMotion=preload("res://scripts/characters/boxer/motion.gd")
const Spear=preload("res://scripts/characters/yanchi/rules.gd")
const InkHD=preload("res://scripts/presentation/ink_hd.gd")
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
	if p.kind==7 and not p.umbrella.is_empty():
		var phase:int=p.umbrella.phase
		if phase==0:rise+=28.
		elif phase==1:rise+=28.*(1.-smoothstep(0.,12.,p.umbrella.shift))
		elif phase==3:rise+=28.*smoothstep(13.,25.,p.umbrella.shift)
	if p.kind==3 and a.costumes[i]!=null:
		rise+=a.costumes[i].skip_height()
		if Engine.has_meta(&"hd_action_sheets"):rise+=InkHD.lift(a.costumes[i])
	if p.kind==6 and p.state==p.State.ATTACK:
		if p.move==4:
			rise+=29.*smoothstep(6.,13.,p.age)*(1.-smoothstep(28.,38.,p.age))
		elif p.move==5 and p.confirmed:
			var t:=Spear.combo_time(p)
			rise+=21.*smoothstep(12.,18.,t)*(1.-smoothstep(30.,38.,t))
			rise+=26.*smoothstep(42.,50.,t)*(1.-smoothstep(57.,65.,t))
			rise+=29.*smoothstep(82.,91.,t)*(1.-smoothstep(103.,112.,t))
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

# Screen-space lead and framing only. Both the combat and the local replay
# sample the same confirmed sequence, with no timers that run through a stall.
static func _spear_shot(a)->Vector3:
	if a.hud.reduced or a.record_mode_override=="tutorial" or not a.cinematic.is_empty():return Vector3.ZERO
	for p in a.players:
		if p.kind!=6 or p.state!=p.State.ATTACK or p.move!=5 or not p.confirmed:continue
		if not a.get_node("/root/GameInput").shake or a.debug_suppress_combat_fx:return Vector3.ZERO
		var t:=Spear.combo_time(p)
		var leap:=smoothstep(1.,9.,t)*(1.-smoothstep(10.,16.,t))
		var thrust:=smoothstep(10.,15.,t)*(1.-smoothstep(16.,27.,t))
		var wheel:=smoothstep(20.,44.,t)*(1.-smoothstep(54.,76.,t))
		var lift:=smoothstep(71.,90.,t)*(1.-smoothstep(93.,99.,t))
		var slam:=smoothstep(94.,99.,t)*(1.-smoothstep(100.,112.,t))
		var pan:float=p.face*(-22.*leap+20.*thrust+15.*sin((t-22)*.088)*wheel-11.*lift)
		var tilt:=11.*leap+10.*wheel-21.*lift-8.*slam
		return Vector3(pan,tilt,-.21*leap+.15*thrust+.21*wheel-.22*lift+.12*slam)
	return Vector3.ZERO

static func frame(a,shake:Vector2,accent:=0.):
	# Two simultaneous awakenings keep both silhouettes inside the frame.
	var cast:bool=not a.cinematic.is_empty() and a.cinematic.get("awakening",0)!=3 and not a.hud.reduced
	var x0:=pose(a,0)
	var x1:=pose(a,1)
	var left:=minf(x0,x1)
	var right:=maxf(x0,x1)
	var highest:=minf(215.+a.players[0].y-tag_lift(a,0),215.+a.players[1].y-tag_lift(a,1))
	# Open up the shot during the jump rather than snapping on the teleport.
	for p in a.players:
		if p.kind==6 and p.state==p.State.ATTACK and p.move==4 and p.age<13:
			var apex:float=215.+p.aim_y-124.-29.
			highest=lerpf(highest,minf(highest,apex),smoothstep(3.,13.,p.age))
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
	var intro=a.get("battle_intro")
	# A late commit may jump straight from the solo to the input barrier.
	if intro and intro.hud and (intro.active or intro.armed):
		_entrance(a,intro,left,right,highest,low,top,minf(target,safe))
		return
	var z:=float(a.camera_zoom)
	var shot:=_spear_shot(a)
	var requested:=minf(target+shot.z,safe)
	if cast:
		_cast(a,requested,left,right,highest,low,top)
		return
	var amount:=.19 if requested<z else .076
	var before:=z
	if shot!=Vector3.ZERO:amount=.27 if requested<z else .205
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
	if shot!=Vector3.ZERO:
		# Correct the lens pivot before easing so zoom does not pan from the corner.
		a.camera_x-=(z-before)*.5*(left+right)
		a.camera_y-=(z-before)*(.5*(a.players[0].y+a.players[1].y)+250.)
		tx=clampf(tx+shot.x,xmin,xmax)
		ty=clampf(ty+shot.y,ymin,ymax)
	# A catch-up limit prevents a preceding letterbox shot drifting past the action.
	a.camera_zoom=z
	a.camera_x=clampf(lerpf(a.camera_x,tx,.19),xmin,xmax)
	a.camera_y=clampf(lerpf(a.camera_y,ty,.23),ymin,ymax)
	a.scale=Vector2.ONE*z
	a.position=Vector2(roundf(clampf(a.camera_x+shake.x,EDGE-3.-left*z,643.-EDGE-right*z)),
			roundf(clampf(a.camera_y+shake.y,ymin-1.,ymax+2.)))

# A shared wide shot between gestures avoids racing across an empty stage.
# Absolute committed time makes a caught-up client land on the exact same shot.
# end of push, start of return, magnification, gesture beat (local tick).
const DEFAULT_LENS:=Vector4(38.,101.,2.46,60.)
const ENTRY_LENS:={
	0:Vector4(51.,111.,2.29,77.), 1:Vector4(35.,110.,2.51,56.),
	3:Vector4(47.,98.,2.28,53.), 4:Vector4(58.,106.,2.55,84.),
	5:Vector4(41.,103.,2.5,65.), 6:Vector4(38.,112.,2.2,44.),
	7:Vector4(52.,105.,2.35,80.), 8:Vector4(32.,112.,2.08,49.),
	9:Vector4(39.,104.,2.44,86.),
}

static func _entrance(a,intro,left:float,right:float,high:float,low:float,top:float,wide:float):
	var shot=intro.cast
	var at:=float(intro.frame)
	var mid:=(left+right)*.5
	var bounds:=_horizontal(a,left,right,wide)
	var x:=clampf(320.-mid*wide,bounds.x,bounds.y)
	var y:=clampf(_baseline(a,wide),top-high*wide,FLOOR-low*wide)
	var z:=wide
	if intro.active and not a.hud.reduced:
		# The final, shared reply stays on both faces. On wide venues never
		# trade the outside fighter's silhouette for a stronger push.
		# A lone replacement speaks with the fighter still on stage.
		# Hold the two-shot so the opening speaker is never offscreen.
		var paired:bool=shot.sword_relay()
		var shared:=at if paired else at-Clock.ENTRANCE
		if not shot.bond.is_empty() and shared>=0.:
			var span:=maxf(1.,right-left)
			var room:=minf(510./span,(FLOOR-top)/maxf(1.,low-high))
			var length:float=intro.duration if paired else Clock.BOND_TICKS
			var u:=smoothstep(0.,32.,shared)*(1.-smoothstep(length-41.,length-7.,shared))
			z=lerpf(wide,maxf(wide,minf(1.39,room)),u)
			bounds=_horizontal(a,left,right,z)
			x=clampf(320.-mid*z,bounds.x,bounds.y)
			y=clampf(_baseline(a,z)-13.*u,top-high*z,FLOOR-low*z)
		for side in 2:
			if paired:break
			var begin:int=shot.first_tick(side)
			if begin<0:continue
			var t:=at-begin
			var actor=a.players[side]
			# Key the push to the signature gesture, keeping both feet visible
			# during the long weapon pass and the mechanical partner's step.
			var lens:Vector4=ENTRY_LENS.get(9 if actor.spirit else actor.kind,DEFAULT_LENS)
			var push:=smoothstep(-6.,lens.x,t)
			var release:=smoothstep(lens.y,float(shot.LENGTH+5),t)
			var weight:=push*(1.-release)
			if weight<=0.:continue
			# Aim at the stage mark, not at an off-screen entrance actor.
			# Leave room in front of the eyes for the sword, fan and brush.
			# The automaton's bird needs extra space above the pilot.
			var drift:=smoothstep(24.,105.,t)
			var close:=lens.z
			var crest:=lens.w
			var peak:=smoothstep(crest-23.,crest,t)*(1.-smoothstep(crest+4.,crest+29.,t))
			close+=peak*(.16 if actor.kind in [4,5] else .09)
			if actor.kind==6:
				close-=.25*(smoothstep(42.,67.,t)-smoothstep(86.,109.,t))
			elif actor.kind==1:
				close-=.16*smoothstep(71.,104.,t)
			elif actor.works:
				close-=.16*smoothstep(68.,96.,t)
			var lead:=53.-drift*7.
			if actor.works:lead+=19.*smoothstep(74.,101.,t)
			if actor.kind==4:lead-=11.*peak
			var focus:float=320.-actor.face*lead
			var floor_y:=294. if actor.works else 278. if actor.kind in [3,6,7] else 264.
			if actor.spirit:
				# The fox crest and both ears must clear the top subtitle on touch.
				floor_y+=(23. if intro.touch_play else 8.)*smoothstep(22.,50.,t)*(1.-smoothstep(68.,91.,t))
			elif actor.kind==6:
				# Give the arc above the ponytail breathing room as the
				# grounded mark gives way to the one-handed wrist turn.
				floor_y+=(34. if intro.touch_play else 20.)*smoothstep(44.,63.,t)*(1.-smoothstep(90.,108.,t))
			elif actor.kind==3:
				# Follow the painted crane's wingbeat over the floating brush.
				floor_y+=(34. if intro.touch_play else 18.)*smoothstep(19.,47.,t)*(1.-smoothstep(70.,97.,t))
			var tx:=clampf(focus-actor.x*close,640.-(actor.right_wall+32.)*close,0.)
			var ty:=clampf(floor_y-(280.+actor.y)*close,360.-360.*close,0.)
			z=lerpf(wide,close,weight)
			x=lerpf(x,tx,weight)
			y=lerpf(y,ty,weight)
			break
	a.camera_zoom=z
	a.camera_x=x
	a.camera_y=y
	a.position=Vector2(roundf(x),roundf(y))
	a.scale=Vector2.ONE*z


static func cast_x(actor_x:float,z:float,wall:float=608.)->float:
	return clampf(320.-actor_x*z,640.-(wall+108.)*z,76.*z)

static func _cast(a,wide:float,left:float,right:float,high:float,low:float,top:float):
	# Dramatic close-up with a bounded side extension at each wall.
	var actor:int=a.cinematic.player
	var p=a.players[actor]
	# An automatic draw can catch an opponent anywhere in an air arc.
	# Fit the higher silhouette below the HUD and leave both feet in shot.
	var draw:bool=a.cinematic.has("awakening")
	var close:=CAST_ZOOM
	if draw:
		close=minf(close,minf((FLOOR+18.-top)/maxf(1.,low-high),(640.-2.*EDGE)/maxf(1.,right-left)))
	var z:=move_toward(float(a.camera_zoom),close,.045)
	var remain:int=a.cinematic.total-a.cinematic.age
	var releasing:bool=a.cinematic.phase==&"stop" and remain<=16
	if releasing:z=close
	var tx:=cast_x(pose(a,actor),z,p.right_wall)
	var ty:float=180.-(250.+p.y)*z
	if draw:
		z=minf(z,close)
		tx=clampf(cast_x(pose(a,actor),z,p.right_wall),EDGE-left*z,640.-EDGE-right*z)
		ty=clampf(180.-(250.+p.y)*z,top-high*z,FLOOR+18.-low*z)
	if releasing:
		# Release to the two-player shot during the end of the actual hold. Never
		# defer the move until the active frame, including for a wall cast.
		var normal_x:=320.-(left+right)*.5*wide
		var bounds:=_horizontal(a,left,right,wide)
		normal_x=clampf(normal_x,bounds.x,bounds.y)
		var normal_y:=clampf(_baseline(a,wide),top-high*wide,FLOOR-low*wide)
		var f:=smoothstep(1.,16.,remain)
		z=lerpf(wide,close,f)
		a.camera_x=lerpf(normal_x,tx,f)
		a.camera_y=lerpf(normal_y,ty,f)
	else:
		a.camera_x=move_toward(float(a.camera_x),tx,24.)
		a.camera_y=move_toward(float(a.camera_y),ty,24.)
		if draw:
			a.camera_x=clampf(a.camera_x,EDGE-left*z,640.-EDGE-right*z)
			a.camera_y=clampf(a.camera_y,top-high*z,FLOOR+18.-low*z)
	a.camera_zoom=z
	a.position=Vector2(roundi(a.camera_x),roundi(a.camera_y))
	a.scale=Vector2.ONE*z
