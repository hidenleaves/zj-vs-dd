extends RefCounted
## Bell, catch, eye contact and launch. These are drawings on the entry
## actor, never a summon in the duel. All sample times are absolute ticks.
const RING:=53
const EMERGE:=Vector2(3,-76)
const REST:=Vector2(-23,-47)
const PALM:=Vector2(18.5,-15)
const BODY:=[0,0, 8,1, 15,2, 23,3, 31,4, 39,5, 47,6, 53,7, 59,8,
	66,9, 72,10, 76,16, 79,17, 82,18, 86,22, 90,20, 93,21, 96,22,
	99,23, 103,24, 106,25, 109,26, 112,27, 116,28, 120,29, 124,30, 128,31]
const FOX:=[RING,2, 55,3, 57,4, 61,5, 65,6, 69,7, 73,8, 76,9, 80,10,
	84,11, 87,12, 89,13, 90,16, 93,17, 97,18, 100,19, 104,15,
	110,11, 114,10, 119,9, 122,8, 125,1, 129,0]

# Both orientations use the same silent beat. A-Shuang reacts before
# Xuanling, who extends a protective sleeve between the fox and the fan.
const SHIELD:=[0,32, 18,33, 25,34, 30,35, 36,36, 41,37, 45,38, 49,39,
	54,40, 62,41, 68,42, 73,43, 81,44, 90,45, 100,46, 109,47]
const WARN:=[0,0, 4,1, 7,2, 10,20, 16,3, 19,4, 22,21, 27,22, 30,23,
	34,24, 38,25, 42,26, 46,27, 55,28, 61,27, 68,28, 74,29, 78,30,
	82,31, 87,19, 90,15, 95,11, 99,10, 104,9, 108,8, 111,1, 116,0]
# Every alert drawing rests on row 38 in its own 64x48 cell.
const GROUND:=Vector2(29.,-7.)


static func _cel(keys:Array,t:int)->int:
	for i in range(keys.size()-2,-1,-2):
		if t>=keys[i]:return keys[i+1]
	return keys[1]


static func apply(art,p,_pose)->void:
	var t:int=art.age
	if art.echo=="tea":
		art.frame=_cel(SHIELD,t)
		return
	art.frame=_cel(BODY,t)
	var u:=clampf((t-48.)/21.,0.,1.)
	var rise:=roundi(24.*u*(1.-u))
	p.y=art.home.y-rise
	p.grounded=rise==0


static func fox_point(t:int)->Vector2:
	if t<=RING:return EMERGE
	if t<62:
		return EMERGE.bezier_interpolate(Vector2(9,-80),Vector2(19,-80),Vector2(27,-77),(t-RING)/float(62-RING))
	if t<77:
		return Vector2(27,-77).bezier_interpolate(Vector2(49,-70),Vector2(53,-46),Vector2(39,-36),(t-62)/15.)
	if t<87:
		return Vector2(39,-36).bezier_interpolate(Vector2(31,-29),Vector2(25,-22),Vector2(20,-18),(t-77)/10.)
	# Follow the supporting palm. The paws move on the page as the kit
	# sits upright to look back, then compresses both hind legs.
	if t<90:return Vector2(20,-18).lerp(PALM,smoothstep(87.,90.,t))
	if t<93:return PALM
	if t<96:return Vector2(19,-16.5)
	if t<99:return Vector2(18.5,-19.5)
	if t<100:return Vector2(19,-22)
	if t<103:return Vector2(19.5,-21)
	if t<117:
		return Vector2(20,-24.5).bezier_interpolate(Vector2(30,-53),Vector2(26,-73),Vector2(-1,-70),(t-103)/14.)
	return Vector2(-1,-70).bezier_interpolate(Vector2(-26,-64),Vector2(-26,-52),REST,clampf((t-117)/13.,0.,1.))


static func warning_point(t:int)->Vector2:
	# Pass above the scarf rather than through the face. The companion
	# stays on the floor while her tail flares; her paws are the anchors.
	if t<=4:return REST
	if t<17:return REST.bezier_interpolate(Vector2(-15,-67),Vector2(-6,-72),Vector2(18,-64),(t-4)/13.)
	if t<27:return Vector2(18,-64).bezier_interpolate(Vector2(36,-57),Vector2(32,-30),GROUND,(t-17)/10.)
	if t<90:return GROUND
	if t<105:return GROUND.bezier_interpolate(Vector2(36,-43),Vector2(30,-76),Vector2(-1,-68),(t-90)/15.)
	return Vector2(-1,-68).bezier_interpolate(Vector2(-22,-64),Vector2(-27,-50),REST,clampf((t-105)/11.,0.,1.))


static func fox_opacity(t:int)->float:
	return smoothstep(RING-1.,RING+3.,t)


# A separate painted talisman opens above the brass bell. For the
# low-effects path the physical partner still responds to the bell.
static func _seal(c,p,art,t:int)->void:
	var axis:=Vector2(p.face,1)
	var at:=Vector2(17,-39)
	var size:=.39
	var k:=3
	if t>=39 and t<75:
		var u:=smoothstep(39.,54.,t)
		at=Vector2(13,-10).bezier_interpolate(Vector2(30,-19),Vector2(31,-63),Vector2(3,-72),u)
		at+=Vector2(-6,1)*smoothstep(55.,75.,t)
		size=lerpf(.35,1.05,u)
		k=clampi((t-39)*16/36,0,15)
	elif t<15:
		k=clampi(4-t/3,0,4)
		at.y-=2.*sin(t*.19)
	elif t>=116:
		k=mini(4,(t-116)/3)
		at.y-=2.*sin(t*.19)
	else:return
	c.draw_set_transform(Vector2(p.x,280.+p.y)+at*axis,0.,axis*size)
	c.draw_texture_rect_region(art.vow,Rect2(-20,-20,40,40),Rect2(k%4*80,k/4*80,80,80))
	c.draw_set_transform(Vector2.ZERO)


static func draw(c:Node2D,p,_pose,art,behind:bool,quiet:bool)->void:
	var t:int=art.age
	if t<0:return
	var warning:bool=art.echo=="tea"
	if behind and not quiet and not warning:_seal(c,p,art,t)
	var back:=(t<17 or t>=105) if warning else t>=120
	if behind!=back:return
	var alpha:=1. if warning else fox_opacity(t)
	if alpha<=0.:return
	var k:=_cel(WARN if warning else FOX,t)
	var axis:=Vector2(p.face,1.)
	var center:=warning_point(t) if warning else fox_point(t)
	var at:=Vector2(art.home)+Vector2(0,280)+center*axis
	c.draw_set_transform(at,0.,axis)
	c.draw_texture_rect_region(art.fox,Rect2(-16,-12,32,24),Rect2(k%4*64,k/4*48,64,48),Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)
