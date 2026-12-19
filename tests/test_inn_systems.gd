extends SceneTree
const J=preload("res://scripts/inn/journal.gd")
const Arts=preload("res://scripts/inn/arts.gd")
const Duel=preload("res://scripts/combat/duel.gd")
const Chapter=preload("res://scripts/inn/chapter.gd")
var checked=0
var failed=0

func check(value:bool, label:String):
	checked+=1
	if not value:
		printerr(label)
		failed+=1

func _initialize():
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
	check(enemy.moves[1].damage==their[1].damage-2,"iron")
	for pair in [[1,2],[6,5],[5,2],[4,2]]:
		check(p.moves[pair[0]].damage==original[pair[0]].damage+pair[1],"damage "+str(pair[0]))
	var used={}
	d.tick=120
	p.cooldown=12
	p.health=61
	Arts.advance(r,d,used)
	check(p.energy==81 and p.cooldown==8,"well surge")
	d.tick=121
	p.energy=10
	d.impacts.append({source=1,perfect=true})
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
	print("INN SYSTEMS ",checked," failures ",failed)
	quit(int(failed>0))
