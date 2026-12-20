extends SceneTree
## Check saves at dialogue boundaries and keep all effects reproducible.
## Scene setup here is synthetic. Real walking and duels have separate runs.
const Journal=preload("res://scripts/inn/journal.gd")
const Volume=preload("res://scripts/inn/volume.gd")
const Music=preload("res://scripts/inn/music.gd")
const Book=preload("res://scripts/inn/logbook.gd")
var a
var errors=0
var count=0
var pages=0
var prompts=0
var path

func _initialize():call_deferred("run")

func check(ok:bool,id):
	count+=1
	if not ok:
		errors+=1
		printerr("FAIL ",id)

func read_only_copy():
	var j=Journal.new()
	j.path=path
	return j

func press(k:int):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	a._input(e)

func resume_question(who:String):
	var before=[a.who,a.line,a.shot,a.portrait,a.advance_to,a.options.duplicate(true)]
	var history=a.r.history.duplicate()
	var bag=a.r.bag.duplicate()
	var f=a.r.flags.duplicate(true)
	var coins=a.r.coins
	a.save()
	var fresh=read_only_copy()
	check(fresh.restore() and not fresh.recovered,who+" valid")
	if not fresh.run:return
	a.book=fresh
	a.resume_run()
	check(a.mode=="talk" and [a.who,a.line,a.shot,a.portrait,a.advance_to,a.options]==before,who+" words & choices")
	check(a.r.history==history and a.r.bag==bag and a.r.flags==f and a.r.coins==coins,who+" unchanged")

func spread_check():
	var audio={}
	var art={}
	a.new_run(7)
	a.skip()
	for key in Volume.SPREADS:
		for i in Volume.SPREADS[key].size():
			var row=Volume.SPREADS[key][i]
			var mark=key+"/"+str(i)
			check(row.size()>=2 and row[0].length()>0 and row[1].length()>0,mark)
			if row.size()>2 and row[2]:art[row[2]]=true
			if row.size()>4 and row[4]:audio[row[4]]=true
			a.story.read(key,i)
			pages+=1
			check(a.r.reading==[key,i],mark+" bookmark")
			a.elapsed=.54
			a.t+=.54
			var at=a.shot_age()
			a.index=maxi(0,a.options.size()-1)
			var old=a.index
			press(KEY_H)
			check(a.mode=="history",mark+" open history")
			a.t+=3.
			press(KEY_ESCAPE)
			check(a.mode=="talk" and a.index==old and is_equal_approx(a.elapsed,.54) and absf(a.shot_age()-at)<.001,mark+" hold camera")
			resume_question(mark)
	for key in art:
		check(ResourceLoader.exists("res://assets/inn/scroll/"+key+".webp"),key+" cut")
	for key in audio:
		check(ResourceLoader.exists(Music.PATH+key+".wav"),key+" sound")
	for pair in Music.MAP.values():
		for k in 2:check(ResourceLoader.exists(Music.PATH+["song_","air_"][k]+pair[k]+".ogg"),pair[k])
	# Six chapters are visible on the first authored path, later volumes remain closed.
	for i in a.C.TITLES.size():check(a.C.TITLES[i]!="","chapter "+str(i+1))

func prompt_check():
	for id in Journal.CONTACTS:
		a.new_run(7)
		a.skip()
		var room=Journal.CONTACTS[id]
		a.travel("hall" if room=="inn" else room,205)
		if room=="inn":a.Byways.enter(a,room)
		match id:
			"parley":a.r.flags.meeting=true
			"boxer":a.r.flags.met_qin=true
			"bell":a.r.flags.bandage=true
			"girl":a.r.flags.scrap=true
			"fox":
				a.r.flags.bandage=true
				a.r.bag.herb=1
			"gear":a.r.flags.merge({jade=true,watchman=true})
			"unlock":a.r.flags.merge({jade=true,help=true})
		a.story.act(id)
		a.bookmark(id)
		check(a.r.get("prompt","")==id,id+" key")
		resume_question(id)
		a.choose(a.options.size()-1)
		check(not a.r.has("prompt"),id+" consumed")
		prompts+=1

func book_check():
	a.new_run(7)
	a.skip()
	check(a.r.day==6 and Book.leaves(a.r).size()==1,"wake on sixth day with no spoilers")
	var prev=a.r.duplicate(true)
	prev.day=5
	Journal.migrate(prev,a.book.memory)
	check(prev.day==6,"fifth-day draft migrated")
	for case in [["grove","shrine",7],["shrine","temple",7]]:
		a.r.flags.merge({bandage=true,bell=true,key=true})
		a.travel(case[0],314)
		a.story.onward()
		check(a.r.day==case[2] and a.r.room==case[1],"arrival date "+case[1])
	a.afterword()
	check(a.r.day==6,"daybreak")
	a.new_run(7)
	a.skip()
	a.r.bag.letter=1
	check(Book.leaves(a.r).size()==2 and not "杀" in Book.leaves(a.r).back()[5],"not turned")
	a.r.flags.merge({qian=true,child=true,shade=true,met_qin=true,spar=true,watchman=true,gear=true,bandage=true,roll=true,meeting=true,truth=true,seal=true,checked=true,turned=true,ink=true})
	for k in a.C.ITEMS:a.r.bag[k]=1
	var before=a.r.duplicate(true)
	press(KEY_B)
	for item in Book.HANDLES:
		a.index=a.entries().find(item)
		var chosen=a.index
		press(KEY_E)
		check(a.mode=="leaves" and a.leaves.size()==16,item+" illustrated leaves")
		check(a.leaves[a.leaf][0]==item or item=="logbook",item+" opens its own note")
		var origin=a.leaf
		var icons=[]
		for i in 16:
			icons.append(a.leaves[a.leaf][1])
			press(KEY_RIGHT)
		icons.sort()
		check(a.leaf==origin and icons==range(16),item+" full cycle")
		press(KEY_LEFT)
		press(KEY_ESCAPE)
		check(a.mode=="bag" and a.index==chosen,"return selection")
		check(a.r==before,item+" no effects")
	a.back()

func test_footfall():
	a.new_run(7)
	a.skip()
	a.travel("path",501)
	a.walking=true
	a.speed=128.
	a.gait_phase=3.
	var lead=a.lost_step
	for i in 23:lead.advance(a,1./60.)
	check(lead.zone and lead.extra>15.,"walking shadow")
	var old=a.r.duplicate(true)
	for i in 104:lead.advance(a,1./60.)
	check(is_zero_approx(lead.extra) and old==a.r,"no persistent effects")
	a.walking=false
	for i in 24:lead.advance(a,1./60.)
	check(lead.extra>15.,"shadow finishes a step after a stop")
	a.r.flags.shade=true
	lead.advance(a,1./60.)
	check(not lead.zone,"ordinary floor on return")
	a.r.flags.erase("shade")
	a.cross_bridge(false)
	lead.advance(a,1./60.)
	check(not lead.zone,"bridge has no lost step")
	a.travel("temple",465)
	var guide=preload("res://scripts/inn/echoes.gd")
	check(guide.lead(a.r)[0]=="scroll","first inscription")
	a.r.flags.scroll=true
	for i in 3:
		a.r.sequence=a.C.SEALS.slice(0,i)
		check(guide.lead(a.r)[0]!="scroll","updated clue")
		a.r.flags.mistakes=2
		check(guide.lead(a.r)[0]==a.C.SEALS[i],"assist after two resets")
		a.r.flags.erase("mistakes")

func test_vignettes():
	var reel=preload("res://scripts/inn/reel.gd")
	var rects=[]
	var total=0
	for b in reel.BANKS:
		var box=Rect2i(b[0],b[1],b[2],b[3])
		check(Rect2i(0,144,960,396).encloses(box) and b[4]+.23<3.1,"lamp region and timing")
		for earlier in rects:check(not box.intersects(earlier),"disjoint lights")
		total+=box.get_area()
		rects.append(box)
	check(total==960*396,"whole town")
	var grid={"talisman":[384,384],"paperrail":[288,72],"glass":[432,216],"lamps":[960,396],"paperwalk":[288,192],"waymarks":[256,256],"service":[192,128],"waiting":[576,288],"risefan":[576,432]}
	for id in grid:
		var tex=a.world.dress.sheet(id)
		check(tex.get_width()==grid[id][0] and tex.get_height()==grid[id][1],id+" atlas grid")
	for sound in ["spilt","copperglint","wetbrush"]:check(ResourceLoader.exists(Music.PATH+sound+".wav"),sound+" cue")
	a.book.reset()
	a.new_run(7)
	a.skip()
	for thread in [false,true]:
		a.book.memory.thread=thread
		a.story.act("painting")
		check(a.shot=="silver" and ("红" in a.line)==thread,"mirror follows the knot")
		press(KEY_ESCAPE)
		check(a.mode=="walk","leave mirror")
	a.r.flags.passage=true
	a.story.act("painting")
	check(a.shot.is_empty() and a.options[0][1]=="passage:vault","mirror shortcut after unlocking")
	a.choose(1)
	a.travel("grove",674)
	a.r.flags.scrap=true
	var meds=a.r.bag.med
	a.story.act("girl")
	a.choose(0)
	check(a.shot=="paperbridge" and a.r.flags.has("ink") and a.r.bag.med==meds+1,"painted bridge")
	a.choose(0)
	a.story.act("girl")
	check(a.shot.is_empty() and a.options.is_empty(),"new response after rescue")
	a.choose(0)
	a.story.act("ink")
	check(a.r.bag.med==meds+1,"rescue reward once")
	a.book.reset()
	a.new_run(7)
	a.skip()
	a.travel("roof",799)
	a.story.act("fan")
	check(a.who=="玄一" and a.speaker_label=="白衣人" and a.r.history.back().begins_with("白衣人"),"let him name himself")
	a.story.read("first_tea",4)
	check(a.speaker_label=="玄一" and a.r.history.back().begins_with("玄一"),"know the name")
	a.book.memory.loops=1
	a.story.read("first_tea",0)
	check(a.speaker_label=="玄一","recognize him after returning")
	a.book.reset()

func test_atlas():
	a.book.reset()
	a.new_run(7)
	a.skip()
	var m=a.Gazetteer
	for id in ["cloudpass","gazetteer"]:
		var ink=load("res://assets/inn/scroll/"+id+".webp")
		check(ink!=null and ink.get_size()==Vector2(672,480),id+" nine landscapes")
	for k in m.GRID:check(k in a.C.ROAD,"station "+k)
	check(m.routes(a.r,"hall").is_empty(),"no unvisited clues")
	for k in a.C.ROAD:
		a.travel(k,214)
		press(KEY_M)
		check(a.mode=="map" and a.entries()[a.index]==k,"start on "+k)
		var before=a.r.duplicate(true)
		press(KEY_UP)
		press(KEY_DOWN)
		check(a.entries()[a.index]==k,"up returns to "+k)
		press(KEY_RIGHT)
		press(KEY_LEFT)
		press(KEY_M)
		check(a.r==before and a.mode=="walk","no travel on "+k)
	a.travel("hall",389)
	a.lane(true)
	check(m.visited(a.r.flags,"gallery"),"upstairs")
	a.Byways.enter(a,"eaves")
	check(m.visited(a.r.flags,"eaves") and m.routes(a.r,"hall")[2][0]=="望月脊","rooftop")
	a.travel("path",911)
	a.cross_bridge(false)
	check(m.visited(a.r.flags,"pass") and not m.visited(a.r.flags,"cave"),"only bridge")
	a.lane(true)
	check(m.visited(a.r.flags,"cave") and m.routes(a.r,"path")[1][0]=="水帘洞","behind water")
	check(m.visited({page1=true},"pass") and m.visited({ledger=true},"gallery"),"v1 footprints")
	a.afterword()
	check(m.routes(a.r,"vault")[0][0]=="旧游" and m.routes(a.r,"hall").size()==1,"daybreak is a memory")
	a.book.reset()

func test_notes():
	a.book.reset()
	a.new_run(7)
	a.skip()
	a.travel("hall",460)
	a.r.flags.scrap=true
	press(KEY_N)
	press(KEY_UP)
	check(a.entries()[a.index][1]=="渡人","wet guest task")
	var prior=a.r.duplicate(true)
	var i=a.index
	press(KEY_E)
	check(a.mode=="map" and a.entries()[a.index]=="grove" and not "grove" in a.r.seen,"hint cannot visit the grove")
	press(KEY_M)
	check(a.mode=="log" and a.index==i,"focus returns to task")
	press(KEY_N)
	check(a.mode=="walk" and a.r==prior,"close journal")
	for room in a.C.ROAD:a.travel(room,222.)
	for flags in [{roll=true,watchman=true,gear=true,help=true},{child=true,ink=true,guard=true,trial=true,spar=true}]:
		a.r.flags.merge(flags,true)
		var rows=a.C.tasks(a.r)
		check(rows.size()<=10,"tasks fit")
		for row in rows:
			check(row.size()==5 and row[3] in a.C.ROAD and row[2].length()<=16 and row[4].length()<=26,"task "+row[1])
	for id in Volume.SPREADS:
		for row in Volume.SPREADS[id]:
			var result=a.Records.lines([row[0]+"　"+row[1]])
			var pieces=""
			for fragment in result:pieces+=fragment[1]
			check(pieces==row[1],"transcript "+id)
	a.talk("白衣人","夜深了。")
	press(KEY_H)
	press(KEY_H)
	check(a.mode=="talk" and a.who=="白衣人","close transcript")
	a.book.reset()

func test_satchel():
	a.book.reset()
	a.new_run(7)
	a.skip()
	a.r.bag={logbook=1,letter=1,jade=1,page=1,fish=2,qi=1}
	a.r.hp=31
	a.r.flags.page1=true
	press(KEY_B)
	check(a.Satchel.description(a.r,"page").contains("经箱"),"hint for counterpart")
	check(a.Satchel.ICON.size()==a.C.ITEMS.size(),"all items drawn")
	for k in a.C.ITEMS:
		check(k in a.Satchel.ICON and a.Satchel.ICON[k]<13,"icon "+k)
	press(KEY_DOWN)
	check(a.index==4 and a.entries()[a.index]=="fish","bag is a grid")
	press(KEY_E)
	check(a.r.hp==46 and a.r.bag.fish==1 and a.index==4,"use one stay selected")
	press(KEY_D)
	press(KEY_E)
	check(a.r.charge==30 and a.index==4,"last stack removed")
	press(KEY_UP)
	check(a.index==0,"return to top")
	press(KEY_LEFT)
	check(a.index==4,"wrap item")
	press(KEY_B)
	check(a.mode=="walk","close satchel")
	a.book.reset()

func test_manual():
	a.book.reset()
	a.new_run(7)
	a.skip()
	a.panel("arts")
	var list=a.Arts.ALL.keys()
	var ink=load("res://assets/inn/scroll/persimmon.webp")
	check(ink!=null and ink.get_size()==Vector2(768,576),"twelve poses")
	check(a.entries()==list,"empty manual")
	for k in list:
		var hint=a.Manual.hint([],k)
		check(hint.size()==2 and hint[0]!=k and hint[0] in list and k in a.Manual.NOTES,"notes "+k)
		check(a.Manual.hint([],k,true).is_empty(),"no phantom pairing "+k)
		check(a.Manual.hint([hint[0]],k,true)==hint,"pair "+k)
		check(a.Arts.ALL[k].desc.length()<=19 and a.Manual.NOTES[k].length()<=19,"fit "+k)
	a.r.arts=["iron","fist","spring"]
	var before=a.r.duplicate(true)
	check(a.entries().size()==12 and a.entries().slice(0,3)==a.r.arts,"known first")
	press(KEY_UP)
	check(a.index==9,"page up wraps")
	press(KEY_S)
	check(a.index==0,"page down wraps")
	press(KEY_A)
	check(a.index==11,"page left wraps")
	press(KEY_D)
	for k in a.entries():
		check(a.entries()[a.index]==k,"can read "+k)
		press(KEY_RIGHT)
	press(KEY_ESCAPE)
	check(a.mode=="walk" and a.r==before,"read only")
	a.book.reset()

func corruption():
	a.new_run(7)
	a.skip()
	var good=a.r.duplicate(true)
	# Match the real-valued coordinates written by the first physics tick.
	good.x=215.
	good.y=280.
	var old=a.book.memory.duplicate(true)
	var jobs=[{prompt="fight:boss"},{prompt="parley"},{reading=["debt",555]},{x=NAN},{y="s"},{hp=INF},{bag={letter=-1}},{history=[0]},{flags={afterword="walk"}},{ending="又一次",flags={afterword="pending"}},{flags={coda="gear"}}]
	for patch in jobs:
		# Valid previous file followed by a structurally decodable bad file.
		a.book.run=good.duplicate(true)
		check(a.book.save(),"prepare backup")
		a.book.run.merge(patch,true)
		check(a.book.save(),"write damaged")
		var j=read_only_copy()
		check(j.restore() and j.recovered and j.run==good and j.memory==old,str(patch))
	a.book.run=good
	a.book.memory=old
	a.story.bind(a)

func run():
	path="user://volume-check-"+str(OS.get_process_id())+".save"
	a=load("res://scenes/adventure.tscn").instantiate()
	a.book.path=path
	root.add_child(a)
	a.book.reset()
	spread_check()
	prompt_check()
	book_check()
	test_footfall()
	test_vignettes()
	test_manual()
	test_atlas()
	test_satchel()
	test_notes()
	corruption()
	print("INN_VOLUME checks=",count," pages=",pages," prompts=",prompts," failures=",errors)
	a.queue_free()
	await process_frame
	for ext in ["",".bak",".new"]:
		if FileAccess.file_exists(path+ext):DirAccess.remove_absolute(path+ext)
	await create_timer(.72).timeout
	quit(int(errors>0))
