extends "res://scripts/presentation/duel_hud.gd"
## Adventure only. Ordinary arena HUD is never modified.
var bridge
const JADE=Color("73e4c0")
const CINNABAR=Color("ff7762")
const GOLD=Color("f5ce87")
const LACQUER=Color("101521ee")
const TITLES={spar="拳术师",shade="无面客",fox="玄铃",trial="守夜残影",guard="无相守卫",monk="镇殿机关",boss="玄一"}

const INN_FONT=preload("res://assets/fonts/NotoSansSC-VF.ttf")
var lettering=FontVariation.new()
func label(s:String,x:float,y:float,size_px:int,c:Color=PAPER,span:int=-1)->void:
	if lettering.base_font==null:
		lettering.base_font=INN_FONT
		lettering.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):660}
	draw_string(lettering,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if span>0 else HORIZONTAL_ALIGNMENT_LEFT,span,size_px,c)

func _badge(i:int,p):
	var r:=Rect2(20 if not i else 584,14,36,34)
	match p.kind:
		1:boxer_icon(self,i,r)
		2:nar_icon(self,i,r)
		3:ink_icon(self,i,r)
		4:xuanyi_icon(self,i,r)
		5:qingya_icon(self,i,r)
		_:
			if p.spirit:draw_texture_rect_region(HERO_PORTRAITS[i],r,Rect2(130 if i==0 else 114,31,76,72))
			else:draw_texture_rect_region(BOT,r,Rect2(397,195,32,31),PAPER)

func _side(i:int):
	var p=duel.players[i]
	var hue:=JADE if not i else CINNABAR
	var maximum:float=100. if not i else float(bridge.FOES[bridge.id][2])
	var hp:=clampf(float(p.health)/maximum,0.,1.)
	draw_set_transform(Vector2(640*i,0),0,Vector2(1-2*i,1))
	bar(19,10,277,39,-8,LACQUER)
	bar(15,49,227,4,-4,LACQUER)
	bar(19,10,264,1,0,GOLD)
	bar(13,48,217,1,0,Color("876441"))
	bar(20,12,43,37,-8,GOLD)
	bar(21,13,41,35,-8,INK)
	bar(65,29,216,10,-3,Color("413342"))
	bar(65,29,216*clampf(trail[i]/maximum,0.,1.),10,-3,PAPER)
	bar(65,29,216*hp,10,-3,hue.darkened(.31))
	bar(65,29,216*hp,6,-2,hue)
	bar(65,29,216*hp,1,0,PAPER)
	for n in range(1,10):bar(65+n*21.6,35,1,4,-1,INK)
	for n in 2:
		bar(61+n*88,42,85,4,-1,Color("423543"))
		bar(61+n*88,42,85*clampf((p.energy-n*50)/50.,0.,1.),4,-1,GOLD if p.energy>=50 else Color("b69268"))
	if i and bridge.id=="boss" and bridge.phase<0:
		bar(177,27,2,14,-3,PAPER)
	draw_set_transform(Vector2.ZERO)
	_badge(i,p)
	var title:String=TITLES[bridge.id] if i else _fighter_title(i,p)
	if i and p.kind==duel.players[0].kind and p.spirit==duel.players[0].spirit:title="残影 · "+title
	label(title,63 if not i else 464,25,12,PAPER,113)
	label("%d / %d"%[p.health,int(maximum)],196 if not i else 359,25,11,hue,85)
	if p.kind==5:
		for j in 2:bar((244 if not i else 375)+j*10,42,7,4,-1,GOLD if j<p.sword_intent else Color("473748"))
	elif p.energy>=50:label("满气" if p.energy==100 else "可施",240 if not i else 358,47,9,GOLD,42)
	if counts[i]>=2 and duel.tick-last_hit[i]<42:
		var x:=28 if not i else 537
		bar(x,58,77,23,-6,LACQUER)
		label("%d 连击"%counts[i],x,75,14,hue,74)

func _draw():
	if not is_instance_valid(bridge):return
	for slot in 2:_portrait(slot)
	if duel.result:return
	for i in 2:_side(i)
	draw_circle(Vector2(320,30),22,GOLD)
	draw_circle(Vector2(320,30),20,LACQUER)
	var boss:bool=bridge.id=="boss"
	label(("月蚀" if bridge.phase>=0 else "试探") if boss else "交锋",298,35,12,CINNABAR if bridge.phase>=0 else GOLD,44)
	if duel.players[0].spirit and duel.players[0].move==5 and duel.players[0].state==duel.players[0].State.ATTACK:
		_draw_breath(0,duel.players[0])
	var p=duel.players[0]
	var slots=[3,4,5,6]
	if p.spirit or p.kind in [2,3,4,5]:slots.append(7)
	var k=keys[0]
	var x:=14
	for index in slots:
		var title:String=ACTIONS[index]
		var binding:String=str(k[index]).trim_prefix("手柄 ")
		var ready:bool=(index!=7 or p.can_ranged()) and (index!=6 or p.energy>=50) and (index!=3 or p.cooldown==0)
		if p.kind==4 and not p.fan.is_empty() and index in [4,5]:ready=false
		var w:=clampi(10*binding.length()+7,19,40)
		bar(x,327,w+37,20,-3,LACQUER)
		bar(x,327,w,20,-3,JADE if ready else Color("6b6672"))
		label(binding,x-1,341,10,INK,w)
		label(title,x+w,341,11,PAPER if ready else Color("a29aa4"),31)
		x+=w+41
	bar(428,327,198,20,-3,LACQUER)
	label("满气  "+str(k[5])+" + "+str(k[6])+"   ·   Esc 暂歇",427,341,11,GOLD,198)
