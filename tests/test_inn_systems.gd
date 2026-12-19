extends SceneTree

const J=preload("res://scripts/inn/journal.gd")
const Chapter=preload("res://scripts/inn/chapter.gd")
const Battle=preload("res://scripts/inn/battle.gd")
const Arts=preload("res://scripts/inn/arts.gd")
const Duel=preload("res://scripts/combat/duel.gd")
const Release=preload("res://tests/support/arena_teardown.gd")
var checks:=0
var failures:=0
var rises:=0

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func _initialize():
	call_deferred("run")

func run():
	recovery()
	for hero in 7: profile(hero)
	reactions()
	chain()
	await boss(false)
	await boss(true)
	print("INN_SYSTEMS checks=",checks," failures=",failures," rises=",rises)
	quit(int(failures!=0))

func profile(hero:int):
	var d=Duel.new()
	var p=d.players[0]
	var b=d.players[1]
	p.select(hero%6,hero==6)
	b.select(1)
	var original=p.moves.duplicate(true)
	var original_b=b.moves.duplicate(true)
	var r={arts=Arts.ALL.keys()+["fist"],hp=90,charge=0}
	Arts.equip(r,p,b)
	check(p.energy==75,"breath")
	for i in [1,2,3,4,5,6]:
		var bonus=0 if i!=4 else 6 if hero==5 else 2
		check(p.moves[i].damage==original[i].damage+bonus,"bonus "+str([hero,i]))
		var defender=Duel.Fighter.new(400)
		defender.receive(p.moves[i],1,false)
		check(defender.health==100-p.moves[i].damage,"real damage "+str([hero,i]))
		if i<=3:
			check(b.moves[i].damage==original_b[i].damage,"iron")
	if hero==5:
		for i in [1,2,3]:
			p.hits=i
			var q=p.Moves.RULES.qingya
			check(q.wave_hit(p,p.moves[4]).damage==q.wave_hit(p,original[4]).damage+2,"all wave contacts")
	if hero==1: check(p.moves[9].damage==original[9].damage+2,"followup")
	check(p.Moves.profile(p.kind,p.spirit)==original,"profile isolated")
	check(b.Moves.profile(1)==original_b,"enemy isolated")

func reactions():
	var r={arts=Arts.ALL.keys(),hp=100,charge=30}
	var d=Duel.new()
	var p=d.players[0]
	var b=d.players[1]
	p.select(1)
	b.select(1)
	Arts.equip(r,p,b)
	check(p.energy==100,"energy cap")
	var used={}
	d.advance([{burst=true},{}])
	Arts.advance(r,d,used)
	check(p.cooldown==8,"short dash")
	p.energy=10
	d.tick=119
	Arts.advance(r,d,used)
	check(p.energy==10,"well not early")
	d.tick=120
	Arts.advance(r,d,used)
	check(p.energy==16,"well")
	d.tick+=1
	p.health=30
	Arts.advance(r,d,used)
	check(p.energy==100 and p.health==42,"ember")
	p.health=22
	Arts.advance(r,d,used)
	check(p.health==22,"ember once")
	p.health=0
	Arts.advance(r,d,{})
	check(p.health==0,"no revive")
	check(Arts.finish(r,60,true)==75 and Arts.finish(r,99,true)==100 and Arts.finish(r,0,false)==0,"spring")
	for side in 2:
		var bout=Duel.new()
		var a=bout.players[side]
		var target=bout.players[1-side]
		a.select(1)
		a.x=300 if side==0 else 340
		target.x=640-a.x
		bout.players[0].health=62
		bout.players[0].energy=5
		var seen=false
		for i in 52:
			var start=bout.tick
			var keys=[{},{}]
			keys[side]={attack=i==0 or (a.move==1 and a.contact)}
			keys[1-side]={guard=side==1 and i>=2}
			bout.advance(keys)
			if start==bout.tick:continue
			var me=bout.players[0]
			var energy=me.energy
			var health=me.health
			Arts.advance(r,bout,{})
			for e in bout.impacts:
				if side==1 and e.perfect:
					seen=true
					check(me.energy==energy+30,"perfect guard counter")
					check(me.recoil==0 and me.lock==1,"iron parry reset")
				if side==0 and e.continued:
					seen=true
					check(me.health==health+2,"combo bloom")
		check(seen,"actual impact "+str(side))

func boss(silk:bool):
	var b=Battle.new()
	root.add_child(b)
	b.start({hero=1,hp=65,charge=0,arts=[],flags={help=true}},"boss")
	b.set_physics_process(false)
	b.moonrise.connect(func(): rises+=1)
	var foe=b.arena.players[1]
	if silk:foe.health=52
	var warnings=0
	var opening=0
	var contacts=0
	var visible=false
	var back=false
	var seen={}
	for i in 280:
		var t=b.arena.duel.tick
		b.step({guard=true})
		if b.arena.duel.tick==t:continue
		if b.warning==("silk" if silk else "fan"):warnings+=1
		if b.warning=="open":opening+=1
		if foe.fan_visible_in_flight():
			visible=true
			if foe.fan.back>=0:back=true
		for e in b.arena.duel.impacts:
			check(e.blocked and e.move==(4 if silk else 8),"block telegraphed attack")
			contacts+=1
		if not seen.has(b.warning):
			seen[b.warning]=true
			await process_frame
		if t>=(188 if silk else 129):break
	print("BOSS ",silk," ticks ",warnings," open ",opening," contacts ",contacts)
	check(warnings==(55 if silk else 40),"warning frames")
	check(opening>=28,"punish")
	check(contacts==(3 if silk else 1),"blocked")
	if silk:
		check(rises==1 and b.arena.players[0].health==80,"one support")
		check(b.arena.chapter_night>.8,"sky")
	else:check(visible and back,"fan contact and return")
	await Release.release(b,b.arena)

func recovery():
	var book=J.new()
	book.path="user://test_inn_recovery.save"
	book.reset()
	book.begin(4)
	book.run.coins=14
	check(book.save(),"create")
	book.run.coins=19
	check(book.save(),"replace")
	var file=FileAccess.open(book.path,FileAccess.WRITE)
	file.store_8(9)
	file.close()
	check(book.restore() and book.recovered and book.run.coins==14,"fallback")
	check(book.save() and book.restore() and not book.recovered,"repair")
	book.reset()
	check(book.restore() and book.run.is_empty(),"reset")
	for k in Chapter.ROOMS:
		for obj in Chapter.objects(k):
			check(obj.y==280 or Chapter.PLAT[k].any(func(p):return obj.y==p[2] and obj.x>=p[0] and obj.x<=p[1]),k+obj.id)
	book.begin(4)
	var d=Duel.new()
	var p=d.players[0]
	var enemy=d.players[1]
	p.select(4)
	enemy.select(1)
	var original=p.moves.duplicate(true)
	var their=enemy.moves.duplicate(true)
	var r=book.run
	r.arts=Arts.ALL.keys()
	Arts.equip(r,p,enemy)
	check(p.energy==75,"breath")
	check(enemy.moves[1].damage==their[1].damage,"iron")
	for pair in [[1,0],[6,0],[5,0],[4,2]]:
		check(p.moves[pair[0]].damage==original[pair[0]].damage+pair[1],"damage "+str(pair[0]))
	var used={}
	d.tick=120
	p.cooldown=12
	p.health=61
	Arts.advance(r,d,used)
	check(p.energy==81 and p.cooldown==8,"well surge")
	d.tick=121
	p.energy=10
	d.impacts.append({source=1,perfect=true,blocked=true,move=1})
	d.impacts.append({source=0,continued=true,move=1,blocked=false})
	Arts.advance(r,d,used)
	check(p.health==63 and p.energy==40,"counter bloom")
	d.impacts.clear()
	p.health=30
	Arts.advance(r,d,used)
	check(p.health==42 and p.energy==100,"ember")
	p.health=20
	Arts.advance(r,d,used)
	check(p.health==20,"single ember")
	check(Arts.finish(r,70,true)==85 and Arts.finish(r,70,false)==70,"spring")

func chain():
	for hero in 7:
		var d=Duel.new()
		var p=d.players[0]
		p.select(hero%6,hero==6)
		var used={}
		var r={arts=["fist","sky","pierce"]}
		p.energy=0
		p.grounded=false
		p.air_used=true
		d.impacts.append({source=0,move=6,blocked=true,continued=false})
		Arts.advance(r,d,used)
		check(p.air_used,"guard rejects air reset")
		d.impacts[0].blocked=false
		Arts.advance(r,d,used)
		check(not p.air_used and p.vy<=-7,"second air")
		p.air_used=true
		Arts.advance(r,d,used)
		check(p.air_used,"no third air")
		p.grounded=true
		d.impacts[0].move=3
		Arts.advance(r,d,used)
		Arts.advance(r,d,used)
		check(p.energy==20 and not used.has("second_air"),"third hit, landing")
		d.impacts[0].move=5
		Arts.advance(r,d,used)
		Arts.advance(r,d,used)
		check(p.energy==45,"one refund")
