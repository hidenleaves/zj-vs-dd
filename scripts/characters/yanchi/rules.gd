extends "res://scripts/characters/base_rules.gd"

static func configure(data:Dictionary)->void:
	data[1].reach=62
	data[2].reach=65
	data[3]={start=6,active=4,end=23,damage=5,stun=17,push=3,reach=68,link=7,pause=4}
	data[7]={start=7,active=4,end=30,damage=8,stun=21,push=40,reach=72,link=0,pause=5}
	data[4]={start=20,active=6,end=41,damage=17,stun=23,push=48,reach=58,knockdown=true,link=0,pause=7}
	data[5]={start=13,active=51,end=79,damage=8,hits=4,interval=16,stun=22,push=56,reach=67,knockdown=true,link=0,pause=4,cinematic=true}
	data[8]={start=14,active=6,end=38,damage=12,stun=19,push=32,reach=124,link=0,pause=5,cooldown=78}

static func on_begin(p,id:int,_connected:bool)->void:
	p.spear_counter=id==8 and p.command==p.GUARD_RANGED

static func on_attack(p,_spec:Dictionary)->void:
	if p.move==8 and p.spear_counter:
		if p.age<=6:p.x=clampi(p.x-6*p.face,32,p.right_wall)
		elif p.age in [11,12,13,14]:p.x=clampi(p.x+10*p.face,32,p.right_wall)
	elif p.move==7 and p.age in [5,6,7]:
		p.x=clampi(p.x+4*p.face,32,p.right_wall)
	elif p.move==4:
		if p.age==3:
			p.grounded=false
			p.vy=-12
		if p.age==13:
			p.x=clampi(p.aim_x-p.face*42,32,p.right_wall)
			p.y=p.aim_y-104
			p.grounded=false
			p.vy=10
		if p.age==18:p.vy=18
	elif p.move==5 and p.age==18 and not p.confirmed:
		p.age=69

static func choreograph(p,b)->void:
	if p.move!=5 or not p.confirmed or b.state!=b.State.STUN or p.age>64:return
	var t:int=p.age-(p.last_hit-(p.hits-1)*16)
	var height:=mini(86,t*8)
	b.juggled=false # Keep only the captured target eligible for the next spear hit.
	b.grounded=false
	b.y=b.support_y-height
	b.vy=0
	if t>=10:
		p.grounded=false
		p.y=b.y
		p.vy=0
		var distance:=clampi(108-(t-10)*10,38,108) if t<18 else 40
		p.x=clampi(b.x-p.face*distance,32,p.right_wall)
	if t>=48:
		b.vy=19
		p.vy=12

static func strike(p,spec:Dictionary)->Rect2i:
	if p.move==5:
		if p.hits>0 and not p.confirmed:return Rect2i()
		if p.hits==0 and p.age>16:return Rect2i()
		if p.hits>0:return Rect2i(p.x-76,p.y-100,152,146)
	if p.move==4:return Rect2i(p.x-15,p.y-38,73,65) if p.face>0 else Rect2i(p.x-58,p.y-38,73,65)
	if p.move==8 and p.spear_counter:return Rect2i(p.x if p.face>0 else p.x-72,p.y-45,72,36)
	return default_strike(p,spec)
