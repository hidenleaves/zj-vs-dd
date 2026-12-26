extends "res://scripts/combat/fighter.gd"
## Only used in unrecorded local practice. Use actual combat guard inputs
## so hit stun, guard recovery and parry timing remain the live rules.
enum Drill { IDLE, HOLD, GAP, PULSE }
const NAMES:=["自由木桩","持续防御","受击后防御","定时出拳"]
const INFO:=["停手后自动回满生命，收招时回满灵力。",
	"陪练持续防御，格挡削血单独统计。",
	"第一击命中后，陪练会在连招出现空隙时防御。",
	"每两秒出拳。近身完防后按冲刺穿身，反向冲刺后撤。"]
const REFILL_TICKS:=45
const TEMPO:=120
const STRIKE:=87
var drill:=Drill.IDLE
var operator:=false
var chain_hits:=0
var chain_damage:=0
var last_damage:=0
var best_damage:=0
var idle_ticks:=0
var shield_damage:=0
var waiting_for_gap:=false
var report:=""
var report_for:=0
var attempts:=0

func practice_input(tick:int,foe)->Dictionary:
	match drill:
		Drill.HOLD:return {"guard":true}
		Drill.GAP:return {"guard":waiting_for_gap}
		Drill.PULSE:
			var phase:=tick%TEMPO
			if phase==STRIKE:return {"attack":true}
			if phase<STRIKE-16 and absi(foe.x-x)>44:
				return {"axis":signi(foe.x-x)}
	return {}

func cue(tick:int)->String:
	if report_for>0:return report
	if drill==Drill.PULSE:
		var wait:=posmod(STRIKE-tick,TEMPO)
		if wait>97 or wait<=4:return "出拳"
		return "倒计时  %.1f 秒"%(wait/60.)
	if drill==Drill.GAP:return "出现空隙即防御" if waiting_for_gap else "等待首击"
	if drill==Drill.HOLD:return "累计削血  %d"%shield_damage
	return "收招回满灵力"

func _enter_ko()->void:
	health=1

func receive(spec:Dictionary,side:int,blocked:bool,perfect_block:=false,_ultimate:=false)->void:
	if state in [State.KO,State.DOWN,State.RISE]:return
	idle_ticks=0
	var before:=health
	if not blocked and not operator:
		if state!=State.STUN:
			chain_hits=0
			chain_damage=0
		last_damage=int(spec.damage)
		chain_damage+=last_damage
		chain_hits+=1
		best_damage=maxi(best_damage,chain_damage)
		waiting_for_gap=true
	# Always route a lethal practice hit through the dummy's one-HP floor.
	super.receive(spec,side,blocked,perfect_block)
	if blocked and not operator:
		last_damage=maxi(0,before-health)
		shield_damage+=last_damage
		if drill==Drill.GAP:chain_hits=0

func advance(input:Dictionary,toward:int,platforms:Array=[])->void:
	super.advance(input,toward,platforms)
	if not operator and drill==Drill.PULSE and state==State.ATTACK and age==1:attempts+=1
	report_for=maxi(0,report_for-1)
	if (health<100 or waiting_for_gap) and state in [State.FREE,State.GUARD] and grounded:
		idle_ticks+=1
		if idle_ticks>=REFILL_TICKS:
			health=100
			waiting_for_gap=false
			idle_ticks=0
