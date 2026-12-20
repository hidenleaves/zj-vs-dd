extends SceneTree
## Drives the real menu, contacts, decisions, combat and saves. Jump to the
## precise interaction coordinates, not a traversal or visual regression test.
const C=preload("res://scripts/inn/chapter.gd")
const AI=preload("res://scripts/combat/ai_controller.gd")
const Journal=preload("res://scripts/inn/journal.gd")
var a
var errors:=0
var checks:=0
var battles:=0
var lose:=false
var trace:=""

func _initialize(): call_deferred("run")

func check(ok:bool,note:String):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",trace," / ",note," ",a.mode," ",a.book.run.room)

func run():
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._on_mode_activated(4)
	await scene_changed
	a=current_scene
	a.book.path="user://inn_test.save"
	a.book.reset()
	seed(1298)
	for ending in ["梦未醒","故人不识","又一次"]:
		route(ending)
		if errors: break
		await process_frame
	print("INN_ROUTES checks=",checks," battles=",battles," failures=",errors)
	a.queue_free()
	await process_frame
	await create_timer(1.).timeout
	quit(int(errors>0))

func reload_checkpoint():
	var room=a.book.run.room
	var flags=a.book.run.flags.duplicate()
	var items=a.book.run.bag.duplicate()
	var arts=a.book.run.arts.duplicate()
	check(a.book.restore(),"restore checkpoint")
	a.resume_run()
	check(a.book.run.room==room and a.book.run.flags==flags and a.book.run.bag==items and a.book.run.arts==arts,"restored exact progress")

func trigger(id:String):
	trace=a.book.run.room+"/"+id
	check(a.mode=="walk","walk before contact")
	for obj in a.objects:
		if obj.id==id:
			a.book.run.x=obj.x
			a.book.run.y=obj.y
			if id=="fan":
				a._physics_process(1./60.)
				check(a.mode=="arrival","roof auto arrival")
			else:a.interact(id)
			return
	check(false,"object missing")

func visit(id:String,selection:=0):
	if errors:return
	trigger(id)
	for step in 60:
		match a.mode:
			"arrival":a.skip()
			"talk":
				if a.options:
					a.choose(selection)
					selection=0
				else:a.choose(0)
			"battle":
				var b=a.bridge
				b.set_physics_process(false)
				press(KEY_B)
				check(a.mode=="battle","no battle bag")
				press(KEY_ESCAPE,b)
				check(b.paused,"pause")
				press(KEY_ESCAPE,b)
				check(not b.paused,"unpause")
				var bot=AI.new(0,4,123)
				for j in 6000:
					var keys=bot.think(b.arena.duel)
					if j>650 and j%84==0: keys.jump=true

					b.step({} if lose and b.id=="boss" else keys)
					if b.done: break
				battles+=1
				print("DUEL ",b.id," ",b.arena.duel.result," tick=",b.arena.duel.tick)
				check(b.done and b.arena.duel.result==("P2 WINS" if lose and b.id=="boss" else "P1 WINS"),"combat resolved")
				if errors:return
			"cards":
				var offers=a.book.run.cards.duplicate()
				check(offers.size()==3,"three arts")
				if id=="shade":
					reload_checkpoint()
					check(a.mode=="cards" and a.book.run.cards==offers,"stable cards")
				a.pick(0)
			_:return
	check(false,"stalled")

func press(code:int,receiver=null):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	if receiver==null: receiver=a
	receiver._input(e)

func route(ending:String):
	print("ROUTE ",ending)
	var secret=ending=="故人不识"
	lose=ending=="又一次"
	var loops=a.book.memory.loops
	a.new_run(1)
	a.skip()
	var count=a.r.bag.get("jade",0)
	a.interact("jade")
	check(a.r.bag.get("jade",0)==count,"no distant pickup")
	press(KEY_B)
	check(a.mode=="bag","bag")
	press(KEY_ESCAPE)
	check(a.mode=="walk","return")
	a.book.run.x=465
	press(KEY_SPACE)
	for i in 62:a._physics_process(1./60.)
	check(a.grounded and a.book.run.y==280,"flat landing")
	visit("letter")
	if not a.r.flags.has("jade"):
		visit("next")
		check(a.r.room=="room","leave only after taking jade")
	visit("jade")
	if secret:
		visit("jade")
		check(a.book.run.bag.get("jade",0)==1,"unique jade")
	visit("next")
	visit("next")
	check(a.book.run.room=="hall","gate holds")
	visit("host")
	if secret:
		visit("stairs")
		check(a.upper and a.r.y==98,"balcony")
		visit("tea")
		reload_checkpoint()
		check(a.upper and a.r.y==98,"balcony restored")
		visit("tea")
		check(a.r.bag.get("fish",0)==1,"tea once")
		visit("ledger")
		visit("down")
		check(not a.upper and a.r.y==280,"back downstairs")
	visit("board")
	visit("portrait")
	visit("med")
	if secret: visit("boxer")
	else: visit("boxer",1)
	visit("next")
	visit("prev")
	visit("med")
	check(a.book.run.bag.med==2,"no chest farming")
	visit("next")
	visit("kite")
	visit("child")
	var coins=a.book.run.coins
	visit("child")
	check(a.book.run.coins==coins,"no quest farming")
	visit("qian")
	visit("sword")
	visit("bridge")
	if errors:return
	reload_checkpoint()
	visit("next")
	if secret:
		visit("herb")
		visit("ridge")
		reload_checkpoint()
		check(a.high_path(),"bridge checkpoint")
		visit("cavern")
		reload_checkpoint()
		visit("page1")
		visit("descent")
		visit("foot")
	visit("shade")
	visit("tracks")
	visit("next")
	visit("altar")
	visit("fox")
	check(a.r.flags.has("help")==secret and a.r.flags.has("bandage"),"medicine choices")
	visit("bell")
	visit("altar")
	visit("next")
	if errors:return
	visit("well")
	visit("guard")
	visit("key")
	visit("well")
	visit("next")
	visit("vault")
	check(a.book.run.room=="temple","sealed")
	visit("scroll")
	visit("water")
	check(a.book.run.sequence.is_empty(),"wrong order resets")
	for id in ["wind","chime","water","page2","vault","record","cache"]:
		visit(id)
	check(a.r.room=="vault" and a.r.flags.has("seal"),"statues open the vault")
	if secret:visit("trial")
	visit("gear")
	check(a.r.flags.has("watchman"),"keeper awake")
	if secret:
		check(a.book.run.flags.has("gear"),"memory retrieved")
		if errors:return
		reload_checkpoint()
		visit("prev")
		visit("vault")
		visit("gear")
		check(a.book.run.bag.memory==1,"memory unique")
	visit("next")
	visit("fan")
	if errors:return
	check(a.book.run.ending==ending,"ending")
	if a.mode=="end":a.skip()
	if not lose:
		check(C.afterword(a.r) and a.mode=="walk","waking is playable")
		visit("next")
		check(a.r.room=="room","the book must be read")
		visit("letter")
		visit("echo")
		reload_checkpoint()
		visit("journal")
		visit("next")
		visit("stove")
		visit("host",0 if secret else 1)
		visit("boxer")
		visit("portrait")
		visit("dispatch")
		check(a.r.flags.has("sent"),"seal a new letter")
	check(a.mode=="summary","summary")
	var saved=Journal.new()
	saved.path=a.book.path
	check(saved.restore() and saved.run.ending==ending,"saved ending")
	saved.finish(true)
	check(saved.memory.loops==loops+1,"single loop increment")
	a.rewind()
	if a.mode=="intro":a.skip()
	check(a.book.memory.loops==loops+1 and a.book.memory.endings.has(ending),"memory persisted")
	check(a.book.run.room=="room" and a.book.run.arts.is_empty() and not a.book.run.flags.has("guard"),"reset")
	if secret:check(a.book.run.bag.has("thread"),"thread inherited")
