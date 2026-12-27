extends RefCounted
## Ground-only drawing overrides. Body playback, contacts and weapon ownership
## stay with the ordinary fighter and its attached fan.
const SHEET := "res://assets/characters/xuanyi/ground_art.png"
static var sheet:Texture2D
# Cell, actual grip pixel, fan axis, leaf state, projected width.
const PULL_KNEE := [
	[0,98,41,-36., "closed",1.], [1,98,41,-31., "closed",1.]
]
const LIFT := [
	[2,98,43,-17., "closed",1.], [3,87,61,14., "closed",1.],
	[4,65,57,75., "closed",1.], [5,55,34,129., "closed",1.],
	[6,73,13,174., "half",.43], [7,94,5,222., "half",.77]
]
# Reverse the same wrist without briefly jumping back to the low follow-through.
const TRAIL := [
	[24,159,44,24., "open",.99],[25,155,49,29., "open",.97],
	[26,150,54,26., "open",.94],[27,146,56,19., "open",.89],
	[28,144,51,12., "open",.85],[29,142,43,3., "open",.80],
	[30,137,30,-10., "open",.79],
]
const LOWER := [
	[12,109,22,-15., "open",.97],
	[13,109,28,-23., "open",.92],
	[14,109,34,-33., "open",.90],
	[15,111,38,-45., "open",.83],
]
const REST := [
	[17,106,49,3., "closed",1.], [18,110,45,-12., "half",.36],
	[19,111,42,-28., "half",.70], [20,112,40,-45., "open",.67],
	[21,111,39,-56., "open",.77],
]
const STOP := [
	[8,83,63,23., "closed",1.],[9,99,56,21., "closed",1.],
	[16,100,57,14., "closed",1.],[10,104,50,2., "closed",1.],
	[11,107,47,-9., "half",.33],[18,110,45,-22., "half",.60],
	[19,111,42,-35., "open",.56],[20,112,40,-46., "open",.69],
]
static func track(art,p)->void:
	if p.kind!=4:return
	var s:Dictionary=art.extra_state
	var next:="other"
	if p.state==p.State.FREE and p.grounded:next="moving" if p.moving else "idle"
	elif p.state in [p.State.GUARD,p.State.BLOCK]:next="guard"
	elif p.state==p.State.ATTACK:next="move%d"%p.move
	var old:String=s.get("fan_previous","other")
	if next=="idle":
		if old!="idle":
			s.fan_tail=old
			s.fan_tick=0
		else:
			s.fan_tick=int(s.get("fan_tick",0))+1
	else:
		s.fan_tail=""
		s.fan_tick=0
	if next=="move3" and old!="move3":
		s.fan_chain=old=="move2"
	s.fan_previous=next

static func sample(art,p,clips:Dictionary)->void:
	if p.kind!=4 or not p.fan.is_empty():return
	var s:Dictionary=art.extra_state
	var row:Array=[]
	if p.state==p.State.ATTACK:
		if p.move==2 and p.age in [4,5,6]:
			# The extended contact drawing holds with the existing hit stop.
			art.frame=p.age
			art.current=clips.attack_2[art.frame]
			return
		elif p.move==2 and p.age in [7,8]:
			row=PULL_KNEE[p.age-7]
		elif p.move==3 and p.age>=1 and p.age<=6 and s.get("fan_chain",false):
			row=LIFT[p.age-1]
		elif p.move==3 and p.age==7 and s.get("fan_chain",false):
			row=[22,111,6,-84.,"open",.60]
		elif p.move==3 and p.age==8 and s.get("fan_chain",false):
			art.current=art.current.duplicate()
			art.current.angle=-37.
			art.current.fan_width=.82
			return
		elif p.move==3 and p.age==9 and s.get("fan_chain",false):
			row=[23,150,25,-10.,"open",.93]
		elif p.move==3 and p.age>=12 and p.age<=18:
			row=TRAIL[p.age-12]
	elif p.state==p.State.FREE and p.grounded and not p.moving and art.clip==&"idle":
		var t:=int(s.get("fan_tick",0))
		match s.get("fan_tail",""):
			"guard":
				if t<LOWER.size():row=LOWER[t]
			"moving":
				if t<STOP.size():row=STOP[t]
			"move1","move2","move3","move5":
				if t<REST.size():row=REST[t]
	if row.is_empty():return
	if sheet==null:sheet=load(SHEET)
	var index:=int(row[0])
	art.extra_atlas=sheet
	art.current=art.current.duplicate()
	art.current.rect=[(index%4)*192,(index/4)*128,192,128]
	art.current.anchor=[96,116]
	art.current.hand=[row[1],row[2]]
	art.current.angle=row[3]
	art.current.fan=row[4]
	art.current.fan_width=row[5]
	art.current.ground_cel=index
	art.frame=index
