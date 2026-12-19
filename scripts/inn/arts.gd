extends RefCounted

# One copy per run. Damage modifiers live only on Fighter.select()'s private profile.
const ALL := {
	breath={name="先天一炁",desc="开战多得二十五气",rare="上乘"},
	spring={name="回春诀",desc="每次获胜回复十五生命",rare="上乘"},
	surge={name="行云流水",desc="冲刺冷却缩短三分之一",rare="凡品"},
	fist={name="寸劲",desc="普攻第三式命中，立刻回二十气",rare="上乘"},
	sky={name="摘星",desc="空袭命中可再空袭一次，落地重置",rare="凡品"},
	pierce={name="压轴",desc="大招首击命中回二十五气，每场一次",rare="凡品"},
	counter={name="借力",desc="完美防御恢复三十气",rare="绝学"},
	bloom={name="花开并蒂",desc="普攻连击命中恢复二生命",rare="绝学"},
	well={name="涌泉",desc="交锋每满两秒恢复六气",rare="上乘"},
	iron={name="铁衣",desc="精准格挡化解后退，立刻解除防御硬直",rare="凡品"},
	ember={name="燃灯",desc="首次活着降至三成血，回十二血并满气",rare="绝学"},
	blade={name="破阵",desc="技能每击伤害加二",rare="上乘"},
}

static func max_hp(_run:Dictionary)->int:
	return 100

static func equip(run:Dictionary,p,_b):
	p.health=clampi(int(run.hp),1,max_hp(run))
	p.energy=clampi(50+int(run.get("charge",0))+(25 if "breath" in run.arts else 0),0,100)
	for key in ALL:
		if key not in run.arts: continue
		match key:
			"blade":
				# Qingya splits a total budget, while all other profiles store per-hit damage.
				p.moves[4].damage+=6 if p.moves[4].get("wave",false) else 2
				if p.kind==1: p.moves[9].damage+=2

static func advance(run:Dictionary,d,used:Dictionary):
	var p=d.players[0]
	if p.health<=0: return
	if "surge" in run.arts and p.cooldown>8:
		p.cooldown=8
		_note(used,d.tick,"surge")
	if "well" in run.arts and d.tick%120==0 and p.energy<100:
		p.energy=mini(100,p.energy+6)
		_note(used,d.tick,"well")
	if "ember" in run.arts and p.health<=30 and not used.has("ember"):
		used.ember=true
		p.health+=12
		p.energy=100
		_note(used,d.tick,"ember")
	if p.grounded:used.erase("second_air")
	for e in d.impacts:
		if e.source==1 and e.perfect and "iron" in run.arts:
			p.recoil=0
			if p.state==p.State.BLOCK:p.lock=1
			_note(used,d.tick,"iron")
		if e.source==0 and not e.blocked:
			if e.move==3 and "fist" in run.arts and d.tick-used.get("last_fist",-60)>18:
				p.energy=mini(100,p.energy+20)
				used.last_fist=d.tick
				_note(used,d.tick,"fist")
			if e.move==6 and "sky" in run.arts and not p.grounded and not used.has("second_air"):
				p.air_used=false
				p.vy=mini(-12,p.vy)
				used.second_air=true
				_note(used,d.tick,"sky")
			if e.move==5 and "pierce" in run.arts and not used.has("refund"):
				p.energy=mini(100,p.energy+25)
				used.refund=true
				_note(used,d.tick,"pierce")
		if e.source==1 and e.perfect and "counter" in run.arts and p.energy<100:
			_note(used,d.tick,"counter")
			p.energy=mini(100,p.energy+30)
		if e.source==0 and not e.blocked and e.continued and e.move in [1,2,3,7,10,11] and "bloom" in run.arts and p.health<100:
			_note(used,d.tick,"bloom")
			p.health=mini(max_hp(run),p.health+2)

		elif not e.blocked:
			var key=""
			if e.source==0 and e.move in [4,9]:key="blade"
			if key in run.arts: _note(used,d.tick,key)

static func _note(used:Dictionary,tick:int,key:String):
	if tick-used.get("at",-100)<28 and not key in ["ember","counter"]:return
	used.at=tick
	used.art=key

static func finish(run:Dictionary,hp:int,won:bool)->int:
	return mini(max_hp(run),hp+(15 if won and "spring" in run.arts else 0))
