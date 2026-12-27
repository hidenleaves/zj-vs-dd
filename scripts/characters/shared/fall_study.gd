extends RefCounted
## Side-on impact poses only. Contact and launch remain on CharacterAtlasMotion.
const SHEET:=preload("res://assets/characters/fall_study.png")
# Loss of balance, palm landing, hip settling, roll through shoulder, rest.
const COLLAPSE:=[0,1,1,1,2,2,2,3,3,4,4,4,5,5,6,6,7,8,8,9,9,10,10,10,11,11,11,11,11,11]
const LAND_Q:=[4,4,5,6,6,7,8,9,10,10,11]
const LAND_X:=[2,3,4,4,5,6,7,8,9,10,11]
const STAND:=[10,9,8,7,6,5,4,3,2,1]
# The point of the sheath follows the upper back, not the extended hand.
# The last polygon in each row restores the sleeve in front of the mount.
const Q:=[
	[97,61,80,34,-67.,[[84,31],[95,31],[97,45],[90,58],[101,64],[91,75],[70,81],[78,51]]],
	[97,46,75,34,-76.,[[80,32],[91,34],[94,48],[101,54],[85,68],[67,79],[69,61]]],
	[88,60,71,46,-88.,[[74,43],[88,43],[91,57],[94,63],[84,73],[62,88],[64,70]]],
	[57,112,67,57,-104.,[[71,55],[84,59],[74,84],[64,115],[44,115],[56,91],[56,78]]],
	[58,113,66,60,-111.,[[70,60],[83,62],[73,89],[63,115],[46,115],[55,98],[53,81]]],
	[59,112,63,67,-121.,[[69,62],[82,68],[76,89],[65,115],[48,115],[58,91],[53,83]]],
	[59,111,60,73,-132.,[[62,49],[86,49],[85,72],[77,92],[65,115],[48,115],[55,93],[57,75],[63,65]]],
	[72,111,58,79,-144.,[[56,55],[78,55],[84,78],[79,91],[68,102],[79,115],[55,115],[51,101],[61,79]]],
	[79,111,57,83,-154.,[[54,55],[83,55],[87,84],[78,100],[88,115],[55,115],[52,107],[56,84]]],
	[92,112,55,90,-161.,[[52,63],[78,63],[87,88],[80,103],[101,115],[62,115],[57,108],[53,89]]],
	[97,112,54,98,-170.,[[45,72],[76,72],[88,91],[88,102],[109,115],[64,115],[55,107],[48,95]]],
	[109,112,46,101,-177.,[[37,84],[75,84],[84,96],[98,102],[113,115],[62,115],[45,111],[40,101]]]
]
# Real palm positions, not the tips of the fingers. The free hand braces.
const X:=[
	[108,35,-29.],[109,32,-23.],[101,43,-18.],[107,56,-13.],
	[113,67,-10.],[109,63,-9.],[117,76,-8.],[117,81,-7.],
	[112,83,-6.],[108,91,-5.],[107,94,-4.],[107,95,-3.]
]

static func track(art,p)->void:
	var s:Dictionary=art.extra_state
	if p.state==p.State.RISE:
		s.fall_release=-1
	elif p.state==p.State.FREE and p.grounded and not p.moving and s.has("fall_release"):
		s.fall_release+=1
		if s.fall_release>6:s.erase("fall_release")
	else:
		s.erase("fall_release")
	var fallen:bool=p.state==p.State.KO or p.state==p.State.DOWN or (p.state==p.State.STUN and p.fallen)
	if not fallen:
		s.erase("fall_land")
	elif not p.grounded:
		s.fall_land=-1
	elif s.has("fall_land"):
		s.fall_land=mini(int(s.fall_land)+1,12)

static func sample(art,p,clips:Dictionary)->void:
	var s:Dictionary=art.extra_state
	var q:bool=p.kind==5
	var n:=-1
	if p.state==p.State.RISE:
		n=STAND[clampi(10-p.lock,0,9)]
	elif p.state==p.State.KO or p.state==p.State.DOWN or (p.state==p.State.STUN and p.fallen):
		if not p.grounded:
			if p.state==p.State.KO:
				art.clip=&"down"
				art.frame=1 if q else 0
				art.current=clips.down[art.frame]
			if not q:
				# The raised hand keeps the fan, freeing the low arm for the floor.
				art.current=art.current.duplicate()
				art.current.hand=[110,57]
				art.current.fan="closed"
				art.current.angle=lerpf(18.,-17.,smoothstep(-10.,13.,float(p.vy)))
			return
		if s.has("fall_land"):
			var steps:=LAND_Q if q else LAND_X
			n=steps[clampi(s.fall_land,0,steps.size()-1)]
		elif p.state==p.State.KO:
			n=COLLAPSE[clampi(p.KO_FALL_FRAMES-p.lock,0,COLLAPSE.size()-1)]
		elif p.state==p.State.STUN:
			n=clampi(4-p.lock,0,3)
		else:
			n=11 if p.health<1 else clampi(4+18-p.lock,4,11)
	elif art.clip==&"idle" and s.has("fall_release"):
		var k:int=s.fall_release
		if k==0:n=0
		elif not q and p.fan.is_empty():
			# The ribs reopen over six live, cancellable idle ticks.
			art.current=art.current.duplicate()
			art.current.angle=lerpf(-29.,float(art.current.angle),smoothstep(0.,6.,float(k)))
			art.current.fan="closed" if k==1 else "half" if k<5 else "open"
			art.current.fan_width=[1.,1.,.34,.59,.85,.59,.73][k]
	if n<0:return
	var cell:=n if q else n+12
	var row:Array=Q[n] if q else X[n]
	var pose:Dictionary={"hand":[row[0],row[1]],"rect":[cell%6*192,cell/6*128,192,128],
			"anchor":[96,116],"angle":0.,"fall_cel":n}
	if q:
		pose.back=[row[2],row[3]]
		pose.sheath_angle=row[4]
		pose.near_arm=row[5]
		pose.visual_sword="sheathed"
	else:
		pose.angle=row[2]
		pose.fan="closed"
		pose.fan_width=1.
	art.extra_atlas=SHEET
	art.frame=n
	art.current=pose
	art.visual_offset=Vector2.ZERO