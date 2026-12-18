extends RefCounted

# Frames are one-based. A zero link ends a chain.
const TABLE := {
	1: {start=4, active=3, end=18, damage=6, stun=14, push=3, reach=49, link=2, pause=3},
	2: {start=5, active=3, end=21, damage=8, stun=16, push=4, reach=57, link=3, pause=4},
	3: {start=7, active=4, end=31, damage=12, stun=20, push=36, reach=66, link=0, pause=6},
	4: {start=10, active=5, end=39, damage=18, stun=23, push=50, reach=99, link=0, pause=7},
	5: {start=13, active=6, end=47, damage=16, hits=2, interval=3, knockdown=true, stun=26, push=64, reach=124, link=0, pause=9, cinematic=true},
	6: {start=4, active=6, end=22, damage=9, stun=13, push=20, reach=55, link=0, pause=4}
}

# Each fighter owns an independent move table.
static func profile(kind: int, spirit := false) -> Dictionary:
	var data := TABLE.duplicate(true)
	if spirit:
		data[1] = {start=5,active=3,end=19,damage=5,stun=16,push=3,reach=53,link=2,pause=3}
		data[2] = {start=6,active=3,end=24,damage=6,stun=33,push=5,reach=61,link=3,pause=5}
		data[3] = {start=12,active=5,end=30,damage=7,stun=17,push=4,reach=150,link=7,pause=5,launch=-11}
		data[5] = {start=16,active=72,end=103,damage=4,hits=8,interval=9,stun=11,push=32,reach=240,link=0,pause=0,knockdown=true,cinematic=true}
		data[7] = {start=7,active=6,end=29,damage=10,stun=18,push=45,reach=50,link=0,pause=6,knockdown=true}
		data[8] = {start=11,active=6,end=38,damage=8,stun=14,push=24,reach=220,link=0,pause=4}
		data[4]={start=11,active=1,end=23,damage=6,stun=13,push=9,reach=40,link=0,pause=2}
	elif kind==2:
		data[1].reach=68
		data[2].reach=74
		data[3].reach=74
		data[1].end=16
		data[2].end=24
		data[3].end=24
		data[1].link_start=17
		data[1].link_end=18
		data[2].link_start=25
		data[2].link_end=26
		data[1].armor=true
		data[2].armor=true
		data[3].armor=true
		data[8]={start=7,active=24,end=35,damage=8,stun=12,push=10,reach=392,link=0,pause=2}
		data[5]={start=13,active=25,end=40,damage=32,knockdown=true,stun=26,push=64,reach=640,link=0,pause=7,cinematic=true}
	elif kind == 3:
		data[1]={start=5,active=3,end=17,damage=5,stun=15,push=2,reach=54,link=2,pause=3}
		data[2]={start=6,active=4,end=20,damage=7,stun=18,push=3,reach=60,link=3,pause=4}
		data[3]={start=7,active=4,end=29,damage=12,stun=21,push=38,reach=65,link=0,pause=6}
		data[4]={start=9,active=4,end=30,damage=15,stun=22,push=42,reach=59,link=0,pause=5}
		data[5]={start=14,active=10,end=43,damage=16,stun=21,push=54,reach=130,link=0,pause=6,hits=2,interval=7,knockdown=true,cinematic=true}
		data[6]={start=5,active=6,end=22,damage=8,stun=13,push=20,reach=53,link=0,pause=4}
		data[8]={start=30,active=3,end=12,damage=8,stun=11,push=12,reach=76,link=0,pause=3,cooldown=180}
	elif kind == 1:
		for id in data:
			data[id].start += 2
			data[id].reach += 13
			data[id].damage += 2
			data[id].end += 3
		data[1]={start=5,active=3,end=18,damage=5,stun=16,push=1,reach=57,link=2,pause=3}
		data[2]={start=6,active=3,end=21,damage=6,stun=20,push=1,reach=57,link=3,pause=4,launch=-5}
		data[3]={start=6,active=4,end=25,damage=7,stun=19,push=1,reach=62,link=7,pause=4}
		data[7]={start=4,active=20,end=32,damage=3,stun=10,push=39,reach=62,link=0,pause=1,hits=5,interval=4,knockdown=true}
		data[4]={start=4,active=12,end=30,damage=10,stun=23,push=0,reach=52,link=0,pause=3,launch=-11}
		data[9]={start=5,active=6,end=27,damage=12,stun=18,push=38,reach=54,link=0,pause=4,knockdown=true}
		data[5]={start=61,active=28,end=101,damage=42,stun=32,push=70,reach=640,link=0,pause=7,knockdown=true,pierce=true,cinematic=false}
	elif kind == 4:
		# 赤宸公子·玄一：扇术中距离压制，技能可多段命中，旋扇掷出后沿空中弧线返回。
		data[1]={start=4,active=3,end=17,damage=6,stun=14,push=4,reach=58,link=2,pause=3}
		data[2]={start=5,active=4,end=21,damage=8,stun=16,push=6,reach=64,link=3,pause=4}
		data[3]={start=7,active=5,end=31,damage=12,stun=21,push=36,reach=74,link=0,pause=5}
		data[4]={start=10,active=12,end=39,damage=6,hits=3,interval=4,stun=13,push=10,reach=178,link=0,pause=3}
		data[5]={start=14,active=58,end=86,damage=8,hits=5,interval=12,knockdown=true,stun=16,push=30,reach=248,link=0,pause=4,cinematic=true}
		data[6]={start=4,active=6,end=22,damage=9,stun=14,push=18,reach=62,link=0,pause=4}
		data[8]={start=7,active=16,end=33,damage=14,stun=60,fixed_stun=true,push=34,reach=294,link=0,pause=5,cooldown=72}
	elif kind == 5:
		# 青崖剑使：三段连击积累剑意，风回斩消耗剑意强化；剑诀锁定落点后召下巨剑。
		data[1]={start=4,active=3,end=16,damage=6,stun=14,push=3,reach=60,link=2,pause=3}
		data[2]={start=5,active=3,end=20,damage=8,stun=16,push=4,reach=68,link=3,pause=4}
		data[3]={start=7,active=4,end=29,damage=12,stun=20,push=34,reach=78,link=0,pause=5}
		data[4]={start=9,active=6,end=32,damage=18,stun=23,push=46,reach=122,link=0,pause=6}
		data[5]={start=13,active=62,end=90,damage=10,hits=5,interval=12,knockdown=true,stun=16,push=28,reach=246,link=0,pause=4,cinematic=true}
		data[6]={start=4,active=6,end=22,damage=9,stun=14,push=18,reach=64,link=0,pause=4}
		data[8]={start=18,active=5,end=32,damage=14,stun=22,push=36,reach=640,link=0,pause=5,cooldown=54}
	return data
