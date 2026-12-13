extends RefCounted

# Frames are one-based. A zero link ends a chain.
const TABLE := {
	1: {start=4, active=3, end=18, damage=6, stun=14, push=3, reach=49, link=2, pause=3},
	2: {start=5, active=3, end=21, damage=8, stun=16, push=4, reach=57, link=3, pause=4},
	3: {start=7, active=4, end=31, damage=12, stun=20, push=36, reach=66, link=0, pause=6},
	4: {start=10, active=5, end=39, damage=18, stun=23, push=50, reach=99, link=0, pause=7},
	5: {start=13, active=6, end=47, damage=16, hits=2, interval=3, knockdown=true, stun=26, push=64, reach=124, link=0, pause=9},
	6: {start=4, active=6, end=22, damage=9, stun=13, push=20, reach=55, link=0, pause=4}
}

# DD trades startup speed for reach and a launching skill.
static func profile(kind: int, spirit := false) -> Dictionary:
	var data := TABLE.duplicate(true)
	if spirit:
		data[1] = {start=5,active=3,end=19,damage=5,stun=16,push=3,reach=53,link=2,pause=3}
		data[2] = {start=6,active=3,end=24,damage=6,stun=33,push=5,reach=61,link=3,pause=5}
		data[3] = {start=12,active=5,end=30,damage=7,stun=17,push=4,reach=150,link=7,pause=5,launch=-11}
		data[5] = {start=16,active=72,end=103,damage=4,hits=8,interval=9,stun=11,push=32,reach=240,link=0,pause=0,knockdown=true}
		data[7] = {start=7,active=6,end=29,damage=10,stun=18,push=45,reach=50,link=0,pause=6,knockdown=true}
		data[8] = {start=11,active=6,end=38,damage=8,stun=14,push=24,reach=220,link=0,pause=4}
	elif kind:
		for id in data:
			data[id].start += 2
			data[id].reach += 13
			data[id].damage += 2
			data[id].end += 3
		data[4].merge({launch=-13,push=12,damage=14,end=24},true)
	return data
