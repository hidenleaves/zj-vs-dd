extends SceneTree
const Arts=preload("res://scripts/inn/arts.gd")
const Duel=preload("res://scripts/combat/duel.gd")
var failures=0
var a
func _initialize():call_deferred("run")
func check(ok,n):
	if not ok:
		failures+=1
		printerr("FAIL ",n)
func run():
	change_scene_to_file("res://scenes/adventure.tscn")
	await scene_changed
	a=current_scene
	a.book.path="user://test_echo_v2.save"
	a.book.reset()
	for h in 7:
		a.new_run(h)
		a.skip()
		var clue=preload("res://scripts/inn/echoes.gd").TRAITS[h]
		a.story.act("painting")
		check(a.line.begins_with(clue[1]),"hero text")
		a.story.act(clue[2])
		check(a.r.flags.has("origin") and a.line==clue[3],"identity")
		print("HERO ",h," ",a.who)
		air_chain(h)
	for e in ["梦未醒","又一次","故人不识"]:
		a.new_run(4)
		a.skip()
		if e=="故人不识":a.r.flags.truth=true
		a.book.finish(e!="又一次")
		a.rewind()
		check(a.near=="" and a.objects.back().id=="echo","echo located")
		a.interact("echo")
		var first=a.r.bag.duplicate()
		a.choose(0)
		a.interact("echo")
		check(a.r.bag==first,"no duplicates")
		print("RETURN ",e," ",a.who," ",first)
	a.new_run(4)
	a.skip()
	a.r.flags.seal=true
	a.travel("vault",844)
	a.interact("gear")
	a.choose(0)
	check(a.r.room=="room","shortcut to window")
	a.story.act("painting")
	a.choose(0)
	check(a.r.room=="vault","shortcut to vault")
	a.r.flags.jade=true
	a.story.act("gear")
	a.choose(1)
	check(a.r.room=="grove","shortcut to fox")
	a.story.act("altar")
	a.choose(0)
	check(a.r.room=="vault","spring return")
	a.story.act("fan")
	check(a.line.contains("水里那个我"),"mirror identity")
	a.queue_free()
	await create_timer(.8).timeout
	print("INN_ECHO failures=",failures)
	quit(int(failures!=0))

func air_chain(h):
	var ok=false
	for delay in [20,21,22,23,24]:
		var d=Duel.new()
		var p=d.players[0]
		p.select(h%6,h==6)
		p.x=302
		d.players[1].x=341
		var used={}
		var starts=0
		for tick in 65:
			var prev=d.tick
			d.advance([{jump=tick==0,attack=tick==delay or (starts>0 and not p.grounded and not p.air_used)},{}])
			if prev==d.tick:continue
			Arts.advance({arts=["sky"]},d,used)
			if p.move==6 and p.state==p.State.ATTACK and p.age<=1 and not p.grounded:
				if not used.has("age") or tick-used.age>5:
					used.age=tick
					starts+=1
		if starts==2:
			ok=true
			break
	check(ok,"air followup "+str(h))
