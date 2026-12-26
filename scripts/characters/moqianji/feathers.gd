extends RefCounted
# Fixed-tick animation and flight, in logical pixels facing right. The view alone mirrors.
enum Response { STILL, STEP_IN, GUARD }
const RESPONSE_NAMES = ["正面命中","抢入翼下","架臂格挡"]
const LOCK = 12
const RELEASE = [34,41,52]
const AIM_Y = [-69.,-37.,-76.]
const SPEED = [18.,19.,21.]
const LAUNCH = [Vector2(8,10),Vector2(17,13),Vector2(20,12)]
const STEPS = [0,5,10,14,19,23,28,32,35,39,43,46,48,50,52,57,65,70,80,90]
const POSE = [0,1,2,3,4,5,6,7,8,9,8,7,6,7,8,9,10,11,0,11]
const ROOT = [0,1,-5,5,7,5,0,-1,2,1,0,0]
const PALM = [Vector2(6,-53),Vector2(14,-64),Vector2(-26,-36),Vector2(41,-63),
	Vector2(45,-87),Vector2(45,-103),Vector2(43,-114),Vector2(49,-105),
	Vector2(56,-77),Vector2(49,-41),Vector2(-6,-58),Vector2(-9,-47)]
# x, y are the center of the jade chest latch. The crest and tips move relative to it.
const PATH = [[14,57,-77,.11],[16,59,-81,.18],[18,59,-81,.19],[21,67,-111,.225],
	[24,76,-146,.28],[27,91,-175,.33],[30,110,-194,.38],[33,128,-202,.39],
	[36,141,-197,.39],[39,147,-201,.39],[41,152,-197,.39],[45,157,-201,.39],
	[49,162,-207,.40],[52,166,-198,.40],[55,178,-196,.40],[61,217,-190,.39],
	[68,296,-198,.38],[78,445,-217,.35],[89,745,-253,.33]]
const WINGS = [[0,0],[19,1],[21,2],[23,3],[25,4],[27,5],[29,6],[30,7],[32,8],
	[34,10],[36,6],[37,7],[39,8],[41,10],[43,6],[45,7],[47,3],[49,8],[51,9],
	[52,10],[55,6],[57,7],[60,11],[64,9],[67,10],[70,6],[73,7],[76,3],[80,4],[84,5],[87,6]]
var t:=0
var delay:=0
var elapsed:=0
var mode:=0
var start_x:=350.
var aim_x:=0.
var x:=0.
var shift:=0.
var forward:=0.
var stunned:=0
var pause:=0
var playing:=false
var missiles:Array=[]
var impacts:Array=[]
var cues:Array=[]
var count:=0
var blocked:=0
var fallen:=0
var locked:=false
var started_dash:=-1
var high_flight:=false

func reset(response:int,dist:float,play:bool,wait:int=0):
	mode=response
	start_x=dist
	x=dist
	aim_x=0.
	t=0
	elapsed=0
	delay=wait
	shift=0.
	forward=0.
	stunned=0
	pause=0
	count=0
	blocked=0
	fallen=0
	locked=false
	started_dash=-1
	missiles.clear()
	impacts.clear()
	cues.clear()
	playing=play

func cel()->int:
	for i in range(STEPS.size()-1,-1,-1):
		if t>=STEPS[i]:return POSE[i]
	return 0

func palm()->Vector2:
	var slot=cel()
	return Vector2(ROOT[slot],0)+PALM[slot]

func eagle()->Array:
	if t<14 or t>=89:return []
	var n:=0
	while n<PATH.size()-2 and PATH[n+1][0]<=t:n+=1
	var a=PATH[n]
	var b=PATH[n+1]
	var f:float=float(t-a[0])/(b[0]-a[0])
	var wing:=0
	for key in WINGS:
		if t<key[0]:break
		wing=key[1]
	var loc:=Vector2(a[1],a[2]).lerp(Vector2(b[1],b[2]),f)
	if high_flight:
		# Leave a lane for Wuqiao. All three launches use the real raised wing origin.
		loc.y-=49.*smoothstep(36.,52.,t)
		if t>55:loc.x=178.+2.*(t-55.)
	return [wing,loc,lerpf(a[3],b[3],f)]

func _fire(i:int):
	var pos:Vector2=eagle()[1]+LAUNCH[i]
	var aim:=Vector2(aim_x,AIM_Y[i])
	var v:Vector2=pos.direction_to(aim)*SPEED[i]
	missiles.append({"id":i,"tip":pos,"origin":pos,"v":v,"aim":aim,"born":t})
	cues.append(["knife",-13. if i<2 else -9.,[1.37,1.13,.93][i]])
	if i==2:cues.append(["dash_air",-14.,1.18])

func _collision(k:Dictionary,from:Vector2,to:Vector2)->bool:
	var braced:=mode==Response.GUARD and t>=26
	var facing_edge:=x-(38. if braced else 21.)
	# Always travelling right and down in local space. Sweep the complete path for this tick.
	var d:=to-from
	var top:=-93. if braced else -113.
	var enter:=maxf(0.,maxf((facing_edge-from.x)/d.x,(top-from.y)/d.y))
	var leave:=minf(1.,minf((x+20.-from.x)/d.x,(-4.-from.y)/d.y))
	if enter<=leave:
		var at:=from.lerp(to,enter)
		var twist:float=k.v.angle()
		impacts.append([t,at,k.id,1 if braced else 0,twist])
		if braced:
			blocked+=1
			forward=1.1 if k.id==2 else .45
			cues.append(["guard_light_1",-8.,1.27-.1*k.id])
		else:
			count+=1
			forward=[1.1,1.2,5.4][k.id]
			pause=[0,1,3][k.id]
			stunned=13 if k.id<2 else 19
			cues.append(["zj_light_1" if k.id<2 else "zj_heavy_1",-8.,1.13 if k.id<2 else 1.04])
		return true
	if to.y>=-2.:
		var p:=from.lerp(to,clampf((-2.-from.y)/(to.y-from.y),0.,1.))
		impacts.append([t,p,k.id,2,k.v.angle()])
		fallen+=1
		cues.append(["steel",-19.,1.46-.12*k.id])
		return true
	return false

func step():
	cues.clear()
	elapsed+=1
	if not playing:return
	if delay>0:
		delay-=1
		return
	if pause>0:
		pause-=1
		return
	t+=1
	if t==LOCK:
		aim_x=x
		locked=true
	if t==5:cues.append(["guard_light_1",-14.,1.28])
	if t==14:cues.append(["catch_fan",-13.,1.35])
	if t==20:cues.append(["dash_air",-13.,1.2])
	if t==27 or t==46:cues.append(["swing",-15.,.91])
	if t==60:cues.append(["dash_air",-18.,1.4])
	if t==64:cues.append(["guard_light_1",-16.,1.15])
	if mode==Response.STEP_IN and t==25:
		started_dash=t
		cues.append(["dash_air",-13.,1.29])
	if started_dash>=0:
		var f:=smoothstep(0.,17.,float(t-started_dash))
		x=lerpf(start_x,128.,f)
	else:
		shift+=forward
		forward*=.82
		x=start_x+shift
	stunned=maxi(stunned-1,0)
	for i in range(missiles.size()-1,-1,-1):
		var m=missiles[i]
		var to:Vector2=m.tip+m.v
		if _collision(m,m.tip,to):missiles.remove_at(i)
		else:m.tip=to
	var idx:=RELEASE.find(t)
	if idx>=0:_fire(idx)
	if t>=106:playing=false

func section()->int:
	if t<14:return 0
	if t<28:return 1
	if t<34:return 2
	if t<52:return 3
	if t<67:return 4
	return 5
