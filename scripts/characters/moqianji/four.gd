extends RefCounted
# The duel clock consumes hit stop. Only committed ticks advance the sequence.
const Shot=preload("res://scripts/characters/moqianji/feathers.gd")
const NAMES=["千络封阵","青鸢落羽","悟巧乱舞","玄甲撼山","四象归一"]
const BLOCKS=["封阵成功","提前撤出","格挡封阵"]
const TRAP=313.
const CONFIRM=32
const PANEL=175
const REVEAL=205
const FIRE=251
const END=337
const FISTS=[94,105,116]
const LOCKS=[213,219,225,230,235,239]
const RATCHETS=[238,241,244,247]
const RETURN=[Vector2(400,-37),Vector2(113,-43),Vector2(237,-58),Vector2(237,-72),Vector2(57,-188),Vector2(400,-31)]
var bird:=Shot.new()
var t:=0
var delay:=0
var freeze:=0
var elapsed:=0
var playing:=false
var confirmed:=false
var mode:=0
var ape:=true
var hits:Array=[]
var cues:Array=[]
var x:=TRAP
var y:=0.

func begin(response:int,with_ape:bool,play:bool,hold:int=0):
	t=0
	elapsed=0
	delay=hold
	freeze=0
	confirmed=false
	mode=response
	ape=with_ape
	playing=play
	hits.clear()
	cues.clear()
	x=TRAP
	y=0
	bird.reset(0,TRAP,true)
	bird.high_flight=true

func piece(i:int)->bool:
	return i!=1 or ape

func section()->int:
	if not confirmed or t<41:return 0
	if t<88:return 1
	if t<126:return 2
	if t<PANEL:return 3
	return 4

func _sound(n:String,v:float,p:float):
	cues.append([n,v,p])

func _mark(tag:String,at:Vector2,freeze_ticks:int=0):
	hits.append([tag,t,at,Vector2(x,y-61.)])
	freeze=freeze_ticks

func _movement():
	if not confirmed:
		if mode==1:x=TRAP+113.*smoothstep(15,31,t)
		return
	if t<94:x=bird.x
	if t>=94 and t<146:
		x=TRAP+14. if not ape else TRAP+14.+8.*smoothstep(94,100,t)+8.*smoothstep(105,112,t)+8.*smoothstep(116,124,t)
	if t>=146:
		var s:=smoothstep(146.,167.,t)
		x=lerpf(351. if ape else 327.,366.,s)
		y=-112.*(1.-pow(1.-clampf((t-146.)/22.,0.,1.),2.))
		if t>=168 and t<271:
			var sway:=sin((t-168.)*.146)*(1.-smoothstep(230,251,t))
			y=-112.+4.*sway
			x+=1.8*sway
	if t>=271:
		var u:=clampf((t-271.)/28.,0.,1.)
		x=366.+66.*(1.-pow(1.-u,2.))
		y=lerpf(-112.,0.,u)-4.*u*(1.-u)*53.

func _collide():
	var caught:=absf(x-TRAP)<54.
	if mode==2 and caught:
		_sound("guard_light_1",-7.,.94)
		freeze=4
	elif caught:
		confirmed=true
		_mark("封阵",Vector2(x,-47.),4)
		_sound("lock",-9.,.86)
		_sound("steel",-16.,1.4)
	else:_sound("swing",-16.,.9)

func step():
	cues.clear()
	elapsed+=1
	if not playing:return
	if delay>0:
		delay-=1
		return
	if freeze>0:
		freeze-=1
		return
	t+=1
	_movement()
	if t==4:_sound("charged",-13.,1.14)
	if t==10:_sound("catch_fan",-12.,1.35)
	if t==18:_sound("leap",-15.,1.28)
	if t==23:_sound("land",-9.,1.25)
	if t==CONFIRM:_collide()
	if not confirmed:
		if t==71:playing=false
		return
	if t>=32 and t<140:
		var n:=bird.impacts.size()
		bird.step()
		cues.append_array(bird.cues)
		if n<bird.impacts.size():_mark("羽刃",bird.impacts[-1][1])
	if ape:
		if t==72:_sound("leap",-10.,1.09)
		if t==90:_sound("flurry",-13.,1.0)
		if t in FISTS:
			var index:=FISTS.find(t)
			_mark("悟巧",Vector2(x-20.,[-59.,-44.,-79.][index]),2 if index<2 else 3)
			_sound("boxer_heavy_2" if index==2 else "zj_light_2",-8.,1.3-index*.19)
	else:
		if t==95:_sound("steel",-14.,1.17)
		if t==105:_sound("lock",-9.,.94)
	if t==121:_sound("wind",-13.,1.21)
	if t==130:_sound("land",-6.,.77)
	if t==140:_sound("swing",-9.,.72)
	if t==146:
		_mark("撼山",Vector2(x-17.,-30.),6)
		_sound("attack_heavy",-10.,1.35)
		_sound("boxer_heavy_2",-6.,.76)
	if t==162:_sound("vortex",-16.,1.3)
	if t==PANEL:_sound("dash_air",-11.,.88)
	if t==186:_sound("lock",-8.,1.2)
	if t==195:_sound("steel",-12.,1.46)
	if t==REVEAL:_sound("wind",-16.,1.24)
	var part:=LOCKS.find(t)
	if part>=0 and piece(part):_sound("lock" if part%2==0 else "guard_light_1",-11.,1.23-.07*part)
	if t==221:_sound("vortex",-13.,1.16)
	if t==233:_sound("charged",-11.,1.04)
	if t in RATCHETS:
		_sound("lock",-15.,1.08+.16*RATCHETS.find(t))
		freeze=2
	if t==FIRE:_sound("burst",-6.,.9)
	if t==255 or t==262 or t==271:
		_mark("机关炮",Vector2(x,y-61.),5 if t==271 else 1)
		if t==255:_sound("fury",-10.,1.19)
		if t==271:_sound("finisher",-7.,.88)
	if t==285:_sound("steel",-16.,.84)
	if t==299:_sound("land",-8.,.88)
	if ape and t==293:_sound("catch_fan",-16.,.97)
	if ape and t==313:_sound("land",-14.,1.09)
	if t==310:_sound("lock",-16.,1.27)
	if t==END:playing=false
