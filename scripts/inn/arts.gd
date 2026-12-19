extends RefCounted

# One copy per run. Damage modifiers live only on Fighter.select()'s private profile.
const ALL := {
	breath={name="先天一炁",desc="开战多得二十五气",rare="上乘"},
	spring={name="回春诀",desc="每次获胜回复十五生命",rare="上乘"},
	surge={name="行云流水",desc="冲刺冷却缩短三分之一",rare="凡品"},
	fist={name="寸劲",desc="前三式普攻每击伤害加二",rare="上乘"},
	sky={name="摘星",desc="空中出招伤害加五",rare="凡品"},
	pierce={name="压轴",desc="大招每击伤害加二",rare="凡品"},
	counter={name="借力",desc="完美防御恢复三十气",rare="绝学"},
	bloom={name="花开并蒂",desc="普攻连击命中恢复二生命",rare="绝学"},
	well={name="涌泉",desc="交锋每满两秒恢复六气",rare="上乘"},
	iron={name="铁衣",desc="敌方前三式普攻每击减二",rare="凡品"},
	ember={name="燃灯",desc="首次活着降至三成血，回十二血并满气",rare="绝学"},
	blade={name="破阵",desc="技能每击伤害加二",rare="上乘"},
}

static func max_hp(_run:Dictionary)->int:
	return 100

static func equip(run:Dictionary,p,b):
	p.health=clampi(int(run.hp),1,max_hp(run))
	p.energy=clampi(50+int(run.get("charge",0))+(25 if "breath" in run.arts else 0),0,100)
	for key in run.arts:
		match key:
			"iron":
				for i in [1,2,3]:
					b.moves[i].damage=maxi(1,b.moves[i].damage-2)
			"fist":
				for i in [1,2,3]: p.moves[i].damage+=2
			"sky": p.moves[6].damage+=5
			"pierce": p.moves[5].damage+=2
			"blade": p.moves[4].damage+=2

static func advance(run:Dictionary,d,used:Dictionary):
	var p=d.players[0]
	if p.health<=0: return
	if "surge" in run.arts: p.cooldown=mini(p.cooldown,8)
	if "well" in run.arts and d.tick%120==0: p.energy=mini(100,p.energy+6)
	if "ember" in run.arts and p.health<=30 and not used.has("ember"):
		used.ember=true
		p.health+=12
		p.energy=100
	for e in d.impacts:
		if e.source==1 and e.perfect and "counter" in run.arts:
			p.energy=mini(100,p.energy+30)
		if e.source==0 and not e.blocked and e.continued and e.move in [1,2,3,7,10,11] and "bloom" in run.arts:
			p.health=mini(max_hp(run),p.health+2)

static func finish(run:Dictionary,hp:int,won:bool)->int:
	return mini(max_hp(run),hp+(15 if won and "spring" in run.arts else 0))
