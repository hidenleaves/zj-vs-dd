extends SceneTree
## Ordinary difficulty, both seats per seed. No damage, hitbox, AI or meter overrides.
## Pass --pairs=6 for one pair on each stage, --first=3 --last=6 for a shard.
const AI = preload("res://scripts/combat/ai_controller.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
const Wire = preload("res://scripts/net/protocol.gd")
const State = Duel.Fighter.State
const NORMAL := 1
const LIMIT := 7200
const SLOT := "moqianji"
var fails:=0
var bouts:=0
var won:=0

func _initialize():
	call_deferred("run")

func arg(key:String, fallback:int)->int:
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--"+key+"="):return option.get_slice("=",1).to_int()
	return fallback

func run():
	var slot:=Match.Roster.IDS.find(SLOT)
	if slot<0:
		quit(1)
		return
	var start:=arg("start",0)
	var pairs:=arg("pairs",1)
	for opponent in range(arg("first",0),mini(arg("last",slot),slot)):
		for i in range(start,start+pairs):
			var arena:=(opponent+i)%Wire.MAP_COUNT
			var bot_seed:=751703+97*opponent+23*i
			for side in 2:
				if not bout(slot,opponent,side,arena,bot_seed):
					fails+=1
					printerr("FAIL completed bout ",opponent," ",side," ",bot_seed)
	print("MO_BALANCE normal bouts=",bouts," won=",won," failures=",fails)
	quit(int(fails>0 or bouts==0))

func bout(slot:int,opponent:int,side:int,arena:int,bot_seed:int)->bool:
	var d:=Duel.new()
	var teams:=[[slot],[opponent]]
	if side:teams.reverse()
	if not Match.apply(d,Match.create(1,teams,arena,1)):return false
	var me:Duel.Fighter=d.players[side]
	var enemy:Duel.Fighter=d.players[1-side]
	var ai:=AI.new(side,NORMAL,bot_seed)
	var other:=AI.new(1-side,NORMAL,bot_seed+1)
	var w=me.works
	var stats:={foe=Match.Roster.IDS[opponent],side=side,map=arena,bot_seed=bot_seed,shield=0,absorbed=0,sleep=0,up=0,wind=0,recall=0,basic=0,follow=0,dive=0,refit=0,skill=0,cast=0,slash=0,ape=0,assist=0,parry=0,blast=0,web=0,ult=0,guard=0,overload=0,punches=0,combo=0,longest=0}
	var streak:=0
	var locked:=0
	for frame in LIMIT:
		var old_tick:=d.tick
		var control:=[Wire.room_cpu_input(ai,d),Wire.room_cpu_input(other,d)]
		if side:control.reverse()
		if not Wire.valid(control[0]) or not Wire.valid(control[1]):return false
		var prior_hp:int=w.health
		var guard:int=w.guard_cd
		var asleep:int=w.sleep_ticks
		var recall:int=w.recall_cd
		d.advance(Wire.unpack_pair(Wire.pack_pair(control[0],control[1])))
		if d.tick==old_tick:continue
		if w.guard_cd>guard:
			stats.shield+=1
			stats.absorbed+=prior_hp-w.health
		if w.recall_cd>recall:stats.recall+=1
		if w.sleep_ticks>asleep:stats.overload+=1
		if w.sleep_ticks>0:stats.sleep+=1
		if w.operational():stats.up+=1
		if w.action=="蓄拳" and w.age==0:stats.punches+=1
		if w.repairing() and w.bird.t==1:stats.refit+=1
		if me.state==State.ATTACK and me.age==1:
			match me.move:
				1:stats.basic+=1
				10:stats.follow+=1
				4:stats.skill+=1
				5:stats.cast+=1
				8:stats.dive+=1
				11:stats.wind+=1
		if enemy.state==State.STUN and enemy.health>0:
			locked+=1
			stats.longest=maxi(stats.longest,locked)
		else:locked=0
		for hit in d.impacts:
			if hit.source!=side:continue
			var dmg:=int(hit.actual_damage)
			var tag:=str(hit.get("tag",""))
			if hit.blocked:stats.guard+=dmg
			elif hit.move==5:stats.ult+=dmg
			elif tag.contains("撼拳"):stats.ape+=dmg
			elif tag.contains("空接"):stats.assist+=dmg
			elif tag.contains("震返"):stats.parry+=dmg
			elif tag.contains("俯爆"):stats.blast+=dmg
			elif tag.contains("缚足"):stats.web+=dmg
			else:stats.slash+=dmg
			if not hit.blocked:
				streak=streak+dmg if hit.continued else dmg
				stats.combo=maxi(stats.combo,streak)
		if d.result!="":break
	stats.ticks=d.tick
	stats.hp=me.health
	stats.opp=enemy.health
	stats.partner=w.health
	stats.win=int(d.result=="P%d WINS"%(side+1))
	stats.draw=int(d.result=="DRAW")
	stats.timeout=d.result==""
	print("BOUT ",JSON.stringify(stats))
	won+=stats.win
	bouts+=1
	return d.result!=""
