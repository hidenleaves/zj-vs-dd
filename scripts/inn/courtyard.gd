extends RefCounted
## A tea service on the exploration stage. Use elapsed dialogue time for
## the gesture and the regular scene clock only for wind. No duel timing.
const People=preload("villagers.gd")
const POUR=[[0,2],[1,3],[2,2],[3,12],[4,2],[1,2],[5,13]]
const TAKE=[[0,2],[1,2],[2,2],[3,1],[6,1],[7,2],[8,1],[4,1],[5,3]]

static func grove(c,cam:float,t:float,tint:Color,fight:bool):
	var x=905.-cam
	if x>652.:return
	var dress=c.world.dress
	var base=Rect2(x,97.,268.,151.)
	c.draw_texture_rect(dress.layer("oldplum"),base,false,tint*Color(.91,.86,.92))
	if fight:
		clearing(c,cam)
		return
	for j in 6:
		var f=fposmod(t*.26+j*.19,1.)
		var p=Vector2(x+23+j*10-76.*f+12.*sin(6.*f+j),119.+f*137.)
		dress.motes(c,13,p,7.+j%3,j+f*6.,Color(1.,.83,.81,.79*sin(PI*f)))

static func tea(c,x:float):
	# Sitting to the right leaves the courier free to approach the vacant
	# side of the table. The actor can stand only once the player chooses
	# the challenge. Walking away leaves him waiting, rather than fighting.
	var close=c.r.get("reading",[])
	var challenging=c.mode=="talk" and not close.is_empty() and close[0]=="challenge"
	var coming=c.mode=="arrival"
	var t=c.elapsed
	var idx=0
	var column="waiting"
	if challenging:
		column="risefan"
		idx=People.sample(TAKE,t if close[1]==0 else 2.,false)
	elif coming:
		idx=People.sample(POUR,t,false)
	elif c.r.flags.has("meeting"):
		column="risefan"
	var dress=c.world.dress
	var at=Vector2(roundf(x)+21,255.)
	c.draw_set_transform(at,0.,Vector2(1.,.19))
	c.draw_circle(Vector2(-6,0),26,Color("13092188"))
	c.draw_circle(Vector2(-31,4),21,Color("1309218c"))
	c.draw_set_transform(Vector2.ZERO)
	var area=Rect2(at-Vector2(48.,69.),Vector2(96.,72.))
	var src=Rect2(idx%3*192,idx/3*144,192,144)
	var sheet=dress.sheet(column)
	c.draw_texture_rect_region(sheet,Rect2(area.position-Vector2(.5,.5),area.size),src,c.world.rim())
	c.draw_texture_rect_region(sheet,area,src,c.world.light())
	dress.stamp(c,"waymarks",8,at+Vector2(-30,3),40.,Color(.91,.78,.86))
	if column=="risefan":piece(dress,c,1,at+Vector2(-43,-14),11.,Color(1.,.81,.85))
	if coming and idx==3:
		c.draw_line(at+Vector2(-25.5,-24),at+Vector2(-25.5,-19),Color(1.,.81,.43,.83),.75)
		dress.halo(c,at+Vector2(-25,-18),9,Color(1.,.79,.4,.53))
		dress.stamp(c,"weather",14,at+Vector2(-26,-17+fposmod(t*14.,3.)),7)

static func piece(dress,c,idx:int,base:Vector2,width:float,hue:Color):
	var src=Rect2(idx%3*64,idx/3*64,64,64)
	var dst=Rect2((base-Vector2(width*.5,width)).round(),Vector2(width,width))
	c.draw_texture_rect_region(dress.sheet("service"),dst,src,hue)

static func clearing(c,cam:float):
	var b=c.bridge
	if not is_instance_valid(b) or not b.get("arena"):return
	var dress=c.world.dress
	var t=b.arena.duel.tick
	var back=smoothstep(0.,27.,t)
	var at=Vector2(919.-cam,255.)
	var hue=Color(.91,.78,.86).lerp(Color(.38,.34,.46),back)
	piece(dress,c,0,at+Vector2(6,-1),18.,hue)
	dress.stamp(c,"waymarks",8,at+Vector2(-30,3),40.,hue)
	var pot=at+Vector2(-43,-14)
	if b.spill<0:
		piece(dress,c,1,pot,11.,hue)
		return
	var elapsed=t-b.spill
	var land=at+Vector2(-72,4)
	if elapsed<14:
		var u=elapsed/14.
		var p=pot.lerp(land,u)-Vector2(0,32.*u*(1.-u))
		piece(dress,c,2,p,17.,hue*1.29)
	else:
		var frame=3 if elapsed<19 else 4 if elapsed<25 else 5
		var lit=(1.-smoothstep(17.,30.,elapsed))*.62
		piece(dress,c,frame,land,22.+(frame-3)*3.,hue.lerp(Color.WHITE,lit))
