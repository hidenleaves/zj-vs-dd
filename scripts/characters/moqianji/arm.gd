extends RefCounted
# 60 Hz. [cel, exposure, ground-relative x offset, upward elevation].
# Coordinate origin is anatomical; #09 to #14 are anchored on the brass palm.
const NAMES = ["探步冲拳","拧肩顶肘","倒撑轮踢","双轨崩拳","拔地冲天"]
const OPEN = [[0,8,0],[32,5,0],[33,10,-1],[34,7,-3],[35,5,0],[1,4,0]]
const IDLE = [[1,16,0],[31,9,0],[1,11,0],[35,9,0],[6,7,0],[35,6,0],[1,14,0],[0,11,0],[32,9,0],[0,12,0]]
const BLOWS = [
	[[1,2,0],[2,2,0],[3,2,8],[4,3,17],[5,3,11],[6,3,14]],
	[[35,3,13],[36,3,17],[37,3,21],[38,4,35],[36,2,33],[40,3,33]],
	[[8,3,35],[9,3,39],[10,3,34],[11,3,36],[12,3,37],[13,3,40],[14,3,39],[15,3,49]],
	[[16,4,54],[17,3,53],[19,2,69],[20,10,66],[22,3,66],[23,3,60]],
	[[24,3,57],[39,3,67],[25,3,75],[40,3,95],[26,2,108],[41,2,123],[27,3,123],[28,3,138,13],[42,3,140,22],[42,2,140,15],[30,4,128],[43,4,130],[31,4,130],[1,4,130]]
]
# Wrist shifts while the barrel and rear foot remain fixed.
const RAIL = [0,9,23,31,35,34,30,22,11,2]
const ACTIVE = [6,9,9,12,14]
const CONTACT = [Vector2(69,-69),Vector2(54,-68),Vector2(103,-68),Vector2(84,-66),Vector2(70,-99)]
const HIT_STOP = [3,4,4,6,7]
const PUSH = [5,50,42,10,78]

const LIGHTS = ["zj_light_1","zj_light_2","zj_heavy_1","boxer_heavy_2","zj_heavy_2"]


static func exposure(track:Array)->int:
	var n:=0
	for key in track:n+=key[1]
	return n

static func sample(track:Array,t:int)->Array:
	for key in track:
		if t<key[1]:
			return [key[0],key[2],key[3] if key.size()>3 else 0,t]
		t-=key[1]
	return [track[-1][0],track[-1][2],0,0]

static func get_pose(phase:int,t:int)->Array:
	if phase==-2:return sample(OPEN,t)
	if phase==-1:return sample(IDLE,t%exposure(IDLE))
	return sample(BLOWS[phase],t)

static func rail(pose:Array)->int:
	return RAIL[pose[3]] if pose[0]==20 else 0

static func contact(phase:int,pose:Array)->Vector2:
	return Vector2(pose[1]+rail(pose),-pose[2])+CONTACT[phase]
