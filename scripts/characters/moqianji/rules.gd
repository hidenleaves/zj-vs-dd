extends "res://scripts/characters/base_rules.gd"
const Arm=preload("res://scripts/characters/moqianji/arm.gd")
const BASIC_ENERGY:=8
const Spider=preload("res://scripts/characters/moqianji/spider.gd")
const CHAIN=[1,2,3,7,10]

static func configure(data:Dictionary):
	for i in 5:
		var at:int=Arm.ACTIVE[i]+1
		var run:int=Arm.exposure(Arm.BLOWS[i])
		data[CHAIN[i]]={start=at,active=3,end=run+3,damage=0,hit_energy=BASIC_ENERGY,stun=[18,20,26,27,19][i],push=[3,10,12,9,35][i],reach=[40,36,55,63,44][i],link=CHAIN[i+1] if i<4 else 0,link_start=run-1,link_end=run+3,pause=Arm.HIT_STOP[i]}
	data[10].launch=-9
	data[6]={start=4,active=8,end=19,damage=7,hit_energy=BASIC_ENERGY,stun=14,push=15,reach=51,link=0,pause=4}
	data[4]={start=Spider.DEPLOY,active=1,end=32,damage=Spider.DAMAGE,stun=Spider.STUN,push=0,reach=Spider.MAX_RUN+Spider.SILK,link=0,pause=5}
	data[5]={start=32,active=1,end=337,damage=3,stun=55,push=0,reach=178,link=0,pause=4,cinematic=false}
	# The gesture recovers before the independently simulated blast. Reach is its radius.
	data[8]={start=10,active=1,end=24,damage=20,stun=25,push=35,reach=preload("res://scripts/characters/moqianji/bird.gd").BLAST_RADIUS,link=0,pause=6,cooldown=0}
	data[11]={start=17,active=1,end=24,damage=0,stun=0,push=0,reach=0,link=0,pause=0}

static func on_begin(p,id:int,_connected:bool):
	if id==5:
		p.rig.trap_y=p.aim_y
		p.rig.trap=clampi(p.x+p.face*clampi((p.aim_x-p.x)*p.face,40,178),26,p.right_wall+6)
		p.moves[5].end=337

static func on_attack(p,_spec:Dictionary):
	if p.move in CHAIN:
		var i:int=CHAIN.find(p.move)
		var dir:int=(p.aim_x-p.x)*p.face
		if p.age<=p.moves[p.move].start:
			var speed:int=[3,2,1,2,3][i]
			p.x=clampi(p.x+p.face*clampi(dir-40,0,speed),32,p.right_wall)
	if p.move==5 and p.age==33 and not p.confirmed:p.moves[5].end=71

static func strike(p,spec:Dictionary)->Rect2i:
	if p.move==5:return Rect2i(int(p.rig.trap)-28,p.rig.trap_y-32,56,34)
	if p.move in [4,8,11]:return Rect2i()
	if p.move==6:return Rect2i(p.x if p.face==1 else p.x-51,p.y-40,51,34)
	var span:int=spec.reach
	var high:int=53 if p.move==10 else 43
	return Rect2i(p.x if p.face==1 else p.x-span,p.y-high,span,29)
