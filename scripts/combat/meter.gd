extends RefCounted
## Standard versus resource settlement. The move instance, not each animation
## cell or collision box, owns the payment. Keep legacy adventure payouts apart.
const Roster=preload("res://scripts/characters/roster.gd")
const SKILL:=4
const RANGED:=6
const CEILING:=100
const SUPER_BUDGET:=20
const BASIC:=10
# Per fighter: normal-hit offset and meter received from an ordinary hit.
# The puppet and the umbrella have their own meters and explicit exceptions.
const PROFILE:={
	"zj":Vector2i(0,5), "boxer":Vector2i(-3,6), "xuanling":Vector2i(-2,5),
	"naruto":Vector2i(0,4), "yanqiu":Vector2i(-4,4), "xuanyi":Vector2i(0,4),
	"qingya":Vector2i(0,5), "yanchi":Vector2i(-2,5), "moqianji":Vector2i(-2,4),
	"shenbaiye":Vector2i.ZERO,
}

static func profile(p)->Vector2i:
	return PROFILE[Roster.character_id(p.kind,p.spirit)]

static func grant(p,amount:int)->int:
	if amount<=0 or p.kind==7 or p.health<=0:return 0
	var before:int=p.energy
	p.energy=mini(CEILING,before+amount)
	return p.energy-before

static func credit(p,event:Dictionary,alive:bool,first:bool)->void:
	event.meter_gain=0
	if not alive or not first or event.perfect or event.move in [5,9] or p.kind==7:return
	var gain:=int(event.spec.get("hit_energy",BASIC+profile(p).x))
	if event.move==4:
		gain=SKILL
		var bonus:=int(event.get("skill_bonus",p.flow.get("bonus",0)))
		if bonus>0 and not event.blocked:
			event.precise=true
			gain+=bonus
	if event.move==8:gain=RANGED
	if event.blocked:gain=1 if event.move==4 else 2 if event.move==8 else 3
	event.meter_gain=grant(p,gain)

static func received(victim,spec:Dictionary,ultimate:bool,ordinal:int)->int:
	# Explicit per-hit budgets such as Yanchi's 2/3 alternating sequence win.
	if spec.has("victim_meter"):return int(spec.victim_meter)
	var base:=profile(victim).y
	if not ultimate:return base
	# Spread at most 20 over a confirmed sequence. Never charge a dead body.
	var n:=maxi(1,int(spec.get("hits",1)))
	var allowance:=mini(SUPER_BUDGET,base*n)
	var k:=clampi(ordinal,1,n)
	return allowance*k/n-allowance*(k-1)/n

static func apply(target,spec:Dictionary,side:int,blocked:bool,perfect:bool,ultimate:bool,gain:int)->void:
	# Do not mutate shared move definitions or extend the training override API.
	if gain>=0 and gain!=int(spec.get("victim_meter",5)):
		spec=spec.duplicate()
		spec.victim_meter=gain
	target.receive(spec,side,blocked,perfect,ultimate)

static func incoming(victim,spec:Dictionary,ultimate:bool,ordinal:int,standard:bool)->int:
	if not standard:return -1
	if victim.health<=0:return 0
	return received(victim,spec,ultimate,ordinal)
