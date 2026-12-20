extends RefCounted
## Shen Gui's paper-and-knot effects. The moving letter shares the strike's
## world position, so it cannot drift during hit stop, facing changes or zoom.
const TEX="res://assets/inn/scroll/postmark.webp"
static func stamp(c:CanvasItem,id:int,at:Vector2,size:float,opacity=1.,face=1,angle=0.):
	if size<1. or opacity<.01:return
	if not c.has_meta("postmark"):c.set_meta("postmark",load(TEX))
	var dim=Vector2.ONE*size
	c.draw_set_transform(at.round(),angle*face,Vector2(face,1))
	c.draw_texture_rect_region(c.get_meta("postmark"),Rect2(-dim*.5,dim),Rect2(id%4*96,id/4*96,96,96),Color(1.25,1.12,1.,clampf(opacity,0.,1.)))
	c.draw_set_transform(Vector2.ZERO)

# Local palm / boot endpoints measured on the visible 192 x 144 frames.
const CONTACT={21:Vector2(25,-41),22:Vector2(34,-38),25:Vector2(34,-7),26:Vector2(38,-18),29:Vector2(28,-39),30:Vector2(14,-56),31:Vector2(23,-6)}
static func action(c,p,feet:Vector2,age:int,pose:int):
	if c.debug_suppress_combat_fx or c.duel.result!="":return
	var side=p.face
	var low=c.hud.reduced or not c.get_node("/root/GameInput").flash
	if p.state==p.State.DASH and age<12 and not low:
		stamp(c,3,feet+Vector2(-side*31,-20),42.,.78*(1.-age/12.),side)
		return
	if p.state!=p.State.ATTACK:return
	var spec=p.moves[p.move]
	var elapsed=p.age-spec.start
	if p.move==5 and elapsed<0:
		var u=clampf(float(p.age)/spec.start,0.,1.)
		var clasp=[Vector2(11,-28),Vector2(9,-37),Vector2(12,-33),Vector2(4,-38),Vector2(18,-35)][clampi(pose-80,0,4)]
		var point=feet+Vector2(side*clasp.x,clasp.y)
		if not low:stamp(c,12,point,14.+4.*u,sin(PI*u)*.82,side,sin(TAU*u)*.32)
		if u>.44:stamp(c,14 if u<.82 else 8,point,17.+5.*u,smoothstep(.44,.79,u),side,-.29*(1.-u))
		return
	var hit=Rect2(p.strike())
	if not hit.has_area():return
	var at=hit.get_center()+Vector2(0,280)
	if p.move==5:
		var wing=9 if (elapsed/3)%2==0 else 10
		if not low:
			for i in [2,1]:
				if elapsed<i:continue
				stamp(c,11,at-Vector2(side*i*21.,sin(elapsed*.56+i)*4.),36.-i*5.,.46/i,side,.1*i)
		stamp(c,wing,at,55.,1.,side)
		return
	var raised=p.move in [2,4,9]
	var offset=elapsed%4 if p.move==7 else elapsed
	var span=4 if p.move==7 else spec.active
	var progress=clampf(float(offset)/maxi(1,span-1),0.,1.)
	var frame=mini(3,floori(progress*3.+.5))
	var size=31. if p.move in [1,7] else 40. if raised else 36.
	if low:size*=.84
	if CONTACT.has(pose):
		var point:Vector2=CONTACT[pose]
		at=feet+Vector2(side*(point.x+lerpf(.5,5.,progress)),point.y)
		if raised:
			at.y+=lerpf(4.,-3.,progress)*(-1. if p.move==9 else 1.)
			if p.move==9:at.y-=7.
		elif pose==25:at.y-=2.
	else:at.x+=side*(hit.size.x*.5-size*.48)
	stamp(c,frame+(4 if raised else 0),at,size*(.76+.24*sin(PI*progress)),1.-progress*.27,side,.83 if p.move==9 else .16 if pose==25 else -.08)

# A common visual anchor from the victory stamp through to the card reveal.
static func seal(c:CanvasItem,t:float):
	stamp(c,15,Vector2(320,139.-68.*smoothstep(0.,1.,t)),66.-36.*t,1.-smoothstep(.12,1.,t))

# This layer only consumes the immutable contact. The hand on Shen Gui's
# blocked pose is slightly in front of the face even on a very deep contact.
static func brace(c,hit:Dictionary,age:int,low:bool):
	var target=1-int(hit.source)
	var perfect=hit.get("perfect",false)
	var counter=hit.get("guard_breakback",false)
	if target==1 and hit.get("weapon_guard",false) and not perfect:return
	var actor=c.players[target]
	var face=-int(hit.side)
	var feet=Vector2(preload("res://scripts/characters/xuanling/motion.gd").pose_x(actor),actor.y+280)
	var point=Vector2(hit.pos)+Vector2(0,280)
	if target==0:
		point=feet+Vector2(19*face,-34)
	else:
		point.x=feet.x+face*clampf((point.x-feet.x)*face,12.,27.)
		point.y=clampf(point.y,feet.y-41.,feet.y-19.)
	if not c.has_meta("ink_guard"):c.set_meta("ink_guard",load("res://assets/inn/scroll/talisman.webp"))
	var sheet=c.get_meta("ink_guard")
	var alpha=1.-smoothstep(6.,14.,age)
	var frame=0 if age<2 else 1 if age<6 else 2 if age<10 else 3
	var dist=float(age)/14.
	var peak=sin(dist*PI)
	var size=26.+peak*9. if perfect else 19.+peak*8.
	if low:size*=.78
	var place=point+Vector2(face*(1.+dist*4.),-3.*dist)
	var row=3 if counter else 1 if perfect else 0
	var ink=Color(1.38,1.27,1.12,alpha*(.72 if low else .96))
	c.draw_set_transform(place.round(),0.,Vector2(face,1))
	c.draw_texture_rect_region(sheet,Rect2(-size*.45,-size*.52,size,size),Rect2(frame*96,row*96,96,96),ink)
	if perfect and not low:
		var light=14.+peak*5.
		c.draw_texture_rect_region(sheet,Rect2(-light*.5,-light*.5,light,light),Rect2(frame*96,192,96,96),Color(1.4,1.45,1.35,alpha))
	c.draw_set_transform(Vector2.ZERO)
	if not perfect:return
	if not c.has_meta("ink_word"):c.set_meta("ink_word",load("res://assets/inn/letters/FushengBrush.ttf"))
	var font=c.get_meta("ink_word")
	var label="截招" if counter else "巧御"
	var pos=(feet+Vector2(-18-6*face,-65 if low else -63.-6.*smoothstep(0.,9.,age))).round()
	pos.x=clampf(pos.x,3.,601.)
	c.draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_CENTER,36,14,3,Color("12162a",alpha))
	c.draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_CENTER,36,14,Color("ffcf84" if counter else "a3ffe0",alpha))
