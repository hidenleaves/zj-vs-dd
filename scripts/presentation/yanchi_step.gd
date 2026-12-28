extends RefCounted
# Display-only state. Signed drawings in the queue encode their facing.
# The original motion.frame, sprite, texture(), facing and simulation remain
# untouched. All input changes are sampled before advancing this local queue.
var cel:=-1
var face:=0
var wanted:=0
var phase:=2
var painting:Array[int]=[]
const ROTATE:=[54,55,56,57,58,59,60,61,62,-53]
const STRIDE:=[30,31,32,33,34]

func add(values:Array,side:int)->void:
	for n in values:painting.append(n*side)

func lead(last:int)->int:
	if last>=12 and last<=29:
		var t:=last-12
		if t>=5 and t<=13:return -1
	return 1

func decelerate(last:int,dir:int,turn:bool)->void:
	# Resolve the passing phase before choosing which boot takes the weight.
	var t:=last-12
	if lead(last)==1:
		if t in [14,15,16,17]:add([13],dir)
		add([35,36,37,38],dir)
	else:
		if t in [5,6,7,8]:add([22],dir)
		add([47,48,49,50],dir)
	if turn:
		# Let the free boot clear the ground and replant before turning.
		add([175,176,177,178],dir)
		add(ROTATE,dir)
		add([32,31,30],-dir)
	else:
		if lead(last)==1:add([39,40,41,42,43,44,45,46],dir)
		else:add([39,40,41,51,52,45,46],dir)

# All entries below are HD drawing numbers only. Grounding and velocity come
# directly from the current simulation tick, including drops and platforms.
const AIR:=[31,64,65,65,66,66,67,67,68,68,69,69,69,69,70,70,70,71,71,71,72,72,72,73,73,74,74,74]
const FORWARD:=[83,84,85,86,87,100,101]
# The highest point comes before the extended rear boot begins to descend.
const BACK:=[91,92,93,103,104,105,97]
# The previous, mirrored plant has to land under the same world-space boot.
# Running advances three units per step. The two support drawings alternate
# near/far after a facing change. Do not play a stationary turn under motion.
const FLIP:=[21,22,26,25,24,23,23,22,21,12,13,17,16,15,14,14,13,12]
var surfaces:Array=[]
var off_edge:=0
func landing(p,raw:int)->int:
	if p.vy<=0:return raw
	var gap:int=-p.y
	for edge in surfaces:
		if p.x>edge.x_from and p.x<edge.x_to and p.y<edge.y:
			gap=mini(gap,int(edge.y)-p.y)
	for ticks in range(1,5):
		if gap<=p.vy*ticks+ticks*(ticks-1)/2:return maxi(raw,75-ticks)
	return raw

func free_after(c:int,p,axis:int)->void:
	painting.clear()
	phase=2
	wanted=axis
	face=p.face
	if c==101:c=89
	if axis==0:
		if c<75:add([75,76,77,78,79,80,81,82],face)
		elif c<91:add([102,80,81,82],face)
		else:add([98],face)
	elif axis==face:
		if c<75:add([75,76,77,33,34],face)
		elif c<91:add([102,34],face)
		else:add([98,31,32,33,34],face)
	else:
		if c<75:add([75,76,53],face)
		elif c<91:add([102,53],face)
		else:add([98,31,32,53],face)
		add(ROTATE,face)
		add([33,34],axis)

# Visual-only guard. An input change always cuts off recovery immediately.
var guard_cel:=-1
var stance:=0
var tension:=0
var was_blocking:=false
var old_lock:=0
const SET:=[183,184,185,186]
const BREATHE:=[187,188,189,190,189,188]
const EASE:=[194,193,192,191]
const BRUNT:=[196,197,198,198,199,200,201,202,195]
const PARRY:=[196,197,199,200,201,195]
var short_block:=false
var idle_rejoin:=-1
func _guard(p)->void:
	guard_cel=-1
	if p.state!=p.State.FREE or not p.grounded or p.moving or p.has_meta(&"intro_art") or not Engine.has_meta("hd_action_sheets"):idle_rejoin=-1
	if Engine.has_meta("hd_action_sheets") and p.kind==6 and not p.has_meta(&"intro_art"):
		if p.state==p.State.BLOCK:
			stance=4
			tension=tension+1 if was_blocking and p.lock<=old_lock else 0
			if tension==0:short_block=p.lock<=6
			old_lock=p.lock
			was_blocking=true
			var seq:Array=PARRY if short_block else BRUNT
			guard_cel=seq[mini(tension,seq.size()-1)]
			return
		if p.state==p.State.GUARD:
			tension=tension+1 if stance>=4 and not was_blocking else 0
			was_blocking=false
			stance=mini(4,stance+1)
			guard_cel=SET[stance-1] if tension==0 else BREATHE[((tension-1)/3)%BREATHE.size()]
			return
		if stance>0 and p.state==p.State.FREE and p.grounded and not p.moving:
			stance-=1
			was_blocking=false
			tension=0
			guard_cel=EASE[stance]
			# Resume from the idle with matching hands, not an arbitrary high point.
			if stance==0:idle_rejoin=43
			return
		if idle_rejoin>=0:idle_rejoin=(idle_rejoin+1)%48
	stance=0
	tension=0
	was_blocking=false
func sample(p)->void:
	_guard(p)
	if not Engine.has_meta("hd_action_sheets") or p.state not in [p.State.FREE,p.State.DASH]:
		cel=-1
		off_edge=0
		wanted=0
		face=0
		painting.clear()
		return
	if not p.grounded or p.state==p.State.DASH:
		painting.clear()
		wanted=0
		face=p.face
		if p.state==p.State.DASH:
			var t:=clampi(6-p.dash,0,6)
			if p.grounded:
				off_edge=0
				cel=FORWARD[t] if p.direction==p.face else BACK[t]
			elif p.direction==p.face:
				off_edge=1
				cel=[83,84,85,86,87,99,99][t]
			else:
				off_edge=-1
				cel=[91,92,93,103,104,104,104][t]
		elif off_edge!=0 and p.vy>0:
			cel=landing(p,73 if p.vy<8 else 74)
		else:
			off_edge=0
			var t:=clampi(p.vy+13,0,AIR.size()-1)
			if t==0 and cel>=12 and cel<=29:cel=64
			else:cel=landing(p,AIR[t])
		return
	if off_edge!=0:
		cel=74
		off_edge=0
	if face==0:face=p.face
	var next:int=p.visual_facing if p.moving else 0
	if (cel>=63 and cel<=74) or (cel>=83 and cel<=89) or (cel>=91 and cel<=97) or cel==101:
		free_after(cel,p,next)
	elif next!=wanted:
		var previous:=wanted
		wanted=next
		painting.clear()
		if next!=0:
			phase=2
			if face!=next:
				face=next
				if cel>=12 and cel<=29:
					phase=FLIP[cel-12]-12
				elif previous!=0 and cel>=30 and cel<=34:
					for n in range(cel+1,35):painting.append(n*face)
				elif previous!=0:phase=2
				else:add(STRIDE,face)
			elif cel>=30 and cel<=34:
				for n in range(cel+1,35):painting.append(n*face)
			else:add(STRIDE,face)
		elif cel in [30,31,32,33,34] and face==p.face:
			for n in range(cel-1,29,-1):painting.append(n*face)
		else:decelerate(cel,face,face!=p.face)
	if not painting.is_empty():
		var item:int=painting.pop_front()
		face=signi(item)
		cel=absi(item)
	elif next!=0:
		face=next
		cel=12+phase
		phase=(phase+1)%18
	else:
		face=p.face
		cel=-1