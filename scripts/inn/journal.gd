extends RefCounted
const Chapter=preload("res://scripts/inn/chapter.gd")
var path := "user://fusheng_ch1_v1.save"
var run := {}
var memory := {loops=0,endings=[],read=[],clues=[],thread=false}
var recovered := false

func begin(_legacy_id:int=Chapter.LEAD):
	run={hero=Chapter.LEAD,day=6,chapter=1,edition=2,room="room",x=215,y=280,hp=100,charge=0,coins=18,bag={"med":1,"logbook":1},flags={},arts=[],seen=["room"],sequence=[],history=[],cards=[],ending="",result="",pending=""}
	if memory.thread:
		run.bag.thread=1
		run.bag.cinder=1
		run.bag.jade=1
		run.flags.jade=true

func save()->bool:
	var file=FileAccess.open(path+".new",FileAccess.WRITE)
	if not file: return false
	var bytes=var_to_bytes([1,run,memory])
	file.store_buffer(bytes)
	file.close()
	if FileAccess.file_exists(path) and not recovered:
		if DirAccess.copy_absolute(path,path+".bak")!=OK:return false
	if DirAccess.rename_absolute(path+".new",path)!=OK:return false
	recovered=false
	return true

# A previous save may already be beyond an investigation added by the novel.
# Preserve the old checkpoint and completed optional trials. Never apply this
# migration to a new visit (especially one made via a reflection shortcut).
static func migrate(r:Dictionary,m:Dictionary):
	if "梦未醒" in m.endings or "故人不识" in m.endings:m.thread=true
	if r.is_empty():return
	if r.get("edition",1)>=2:
		# In the manuscript the seventh night is fixed. Every awakening
		# already falls on the morning of the sixth day.
		r.day=7 if r.get("day",6)==7 and not Chapter.afterword(r) else 6
		return
	r.edition=2
	r.chapter=1
	var f:Dictionary=r.flags
	r.bag.logbook=1
	if m.thread:
		r.bag.thread=1
		r.bag.cinder=1
	if r.ending!="":
		r.day=6
		f.afterword="done"
		return
	var furthest=Chapter.ROAD.find(r.room)
	for id in r.seen:furthest=maxi(furthest,Chapter.ROAD.find(id))
	if furthest>=1 or m.thread:
		f.jade=true
		r.bag.jade=1
	if furthest>=1:
		f.letter=true
		r.bag.letter=1
	if furthest>=2:f.merge({host=true,met_qin=true,portrait=true,board=true})
	if furthest>=3:f.merge({bridge=true,sword=true,qian=true})
	if f.has("help") or f.has("bell") or furthest>=5:f.bandage=true
	if furthest>=5:f.merge({bell=true,roll=true})
	if furthest>=6:
		f.key=true
		r.bag.key=1
	if f.has("seal") or furthest>=7:
		f.seal=true
		f.scroll=true
		r.sequence=Chapter.SEALS.duplicate()
	elif r.sequence:r.sequence.clear()
	if furthest>=8 or f.has("gear"):f.watchman=true
	if r.pending=="boss":f.meeting=true
	r.day=7 if furthest>=5 else 6

# Bookmark only question producers whose re-entry is side effect free.
const CONTACTS={
	"parley":"roof","guest":"hall","boxer":"hall","trader":"town",
	"ferry_tea":"inn","brook":"path","bell":"grove","girl":"grove",
	"fox":"grove","trial":"vault","guard":"shrine","gear":"vault","unlock":"vault"
}
static func can_resume(r:Dictionary,prompt)->bool:
	if not prompt is String or not CONTACTS.has(prompt):return false
	if preload("byways.gd").place(r)!=CONTACTS[prompt]:return false
	var f:Dictionary=r.flags
	match prompt:
		"parley":return f.has("meeting")
		"guest":return not f.has("scrap") and not f.has("ink")
		"boxer":return f.has("met_qin") and (not f.has("spar") or (r.bag.has("fish") and not f.has("gift")))
		"bell":return f.has("bandage") and not (f.has("bell") and f.has("fox"))
		"girl":return f.has("scrap") and not f.has("ink")
		"fox":return f.has("bandage") and not f.has("help") and r.bag.has("herb")
		"trial","guard":return not f.has(prompt)
		"gear":return not f.has("jade") or (f.has("watchman") and not f.has("help"))
		"unlock":return f.has("watchman") and f.has("help") and not f.has("gear")
	return true

static func valid_numbers(r:Dictionary)->bool:
	for key in ["x","y","hp","charge","coins"]:
		if typeof(r[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(r[key]):return false
	for count in r.bag.values():
		if not count is int or count<1 or count>999:return false
	if r.get("day",6) not in [1,2,3,4,5,6,7]:return false
	if not r.flags.get("mistakes",0) is int:return false
	return true

func restore()->bool:
	for src in [path,path+".bak"]:
		if not FileAccess.file_exists(src):continue
		var bytes=FileAccess.get_file_as_bytes(src)
		if bytes.size()<24 or bytes.size()>1048576:continue
		var data=bytes_to_var(bytes)
		if not data is Array or data.size()!=3 or data[0]!=1:continue
		var r=data[1]
		if not r is Dictionary or not data[2] is Dictionary:continue
		if not r.is_empty():
			if not Chapter.ROOMS.has(r.get("room")) or not r.get("hero") in range(Chapter.LEAD+1):continue
			r.hero=Chapter.LEAD
			if not r.has_all(["flags","arts","bag","seen","cards","pending","history","sequence","ending","result","x","y","hp","coins","charge"]):continue
			if not r.flags is Dictionary or not r.bag is Dictionary or not r.arts is Array or not r.cards is Array:continue
			if not valid_numbers(r):continue
			if not r.seen is Array or not r.history is Array or not r.sequence is Array or r.sequence.size()>3:continue
			if r.sequence.size()==3 and not r.flags.has("seal"):continue
			if not r.cards.is_empty() and r.cards.size()!=3:continue
			if not r.pending in ["","spar","guard","trial","boss","shade","fox"]:continue
			if not r.ending in ["","故人不识","梦未醒","又一次"]:continue
			if not r.bag.keys().all(func(k):return Chapter.ITEMS.has(k)):continue
			if not (r.cards+r.arts).all(func(k):return preload("arts.gd").ALL.has(k)):continue
			r.x=clampf(r.x,26,1254)
			r.y=clampf(r.y,25,280)
			r.coins=clampi(r.coins,0,999)
			r.charge=clampi(r.charge,0,30)
			r.hp=clampi(r.hp,1,100)
		if not data[2].has_all(["loops","endings","read","clues","thread"]):continue
		# A damaged folio must not crash its preview or expose unearned endings.
		var m:Dictionary=data[2]
		if not m.loops is int or m.loops<0 or not m.thread is bool:continue
		if not m.read is Array or not m.clues is Array or not m.endings is Array:continue
		if m.get("last","") not in ["","梦未醒","又一次","故人不识"]:continue
		if not (m.read+m.clues).all(func(v):return v is String):continue
		if m.endings.size()>3 or not m.endings.all(func(v):return v in ["梦未醒","又一次","故人不识"]):continue
		if not r.is_empty() and (not r.history.all(func(v):return v is String) or not r.flags.get("annex","") is String):continue
		if not r.is_empty():
			if r.get("edition",1) not in [1,2]:continue
			if r.has("prompt"):
				if r.has("reading") or r.pending!="" or r.cards or r.ending!="":continue
				if not can_resume(r,r.prompt):continue
			if r.has("reading"):
				var mark=r.reading
				if not mark is Array or mark.size()!=2 or not mark[0] is String or not mark[1] is int:continue
				var index=preload("volume.gd").SPREADS
				if not index.has(mark[0]) or mark[1]<0 or mark[1]>=index[mark[0]].size():continue
			if r.flags.has("coda") and r.flags.coda not in ["uphill","qin_rest","charm"]:continue
			if r.flags.get("afterword","") not in ["","pending","walk","done"]:continue
			if r.flags.get("afterword","") in ["walk","pending"] and r.ending not in ["梦未醒","故人不识"]:continue
			if r.flags.get("afterword","")=="walk" and r.room not in Chapter.AFTER:continue
			if r.get("edition",1)==2 and r.sequence!=Chapter.SEALS.slice(0,r.sequence.size()):continue
		migrate(r,m)
		run=r
		memory=m
		recovered=src!=path
		return true
	return false

func reset():
	run={}
	memory={loops=0,endings=[],read=[],clues=[],thread=false}
	if save() and FileAccess.file_exists(path+".bak"):DirAccess.remove_absolute(path+".bak")

func finish(won:bool):
	if run.ending!="":return
	run.ending="又一次" if not won else ("故人不识" if run.flags.has("truth") else "梦未醒")
	memory.loops+=1
	memory.last=run.ending
	if not won:remember()
	if won:
		memory.thread=true
		run.flags.afterword="pending"
		run.bag.thread=1
	save()

func remember():
	# Leave the final pages out of the gallery while the player can still
	# discover them on the morning after the courtyard.
	if run.ending!="" and run.ending not in memory.endings:
		memory.endings.append(run.ending)
