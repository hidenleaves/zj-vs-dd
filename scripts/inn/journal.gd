extends RefCounted
const Chapter=preload("res://scripts/inn/chapter.gd")
var path := "user://fusheng_ch1_v1.save"
var run := {}
var memory := {loops=0,endings=[],read=[],clues=[],thread=false}
var recovered := false

func begin(hero:int):
	run={hero=hero,day=1,chapter=1,room="room",x=215,y=280,hp=100,charge=0,coins=18,bag={"med":1},flags={},arts=[],seen=["room"],sequence=[],history=[],cards=[],ending="",result="",pending=""}
	if memory.thread: run.bag.thread=1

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
			if not Chapter.ROOMS.has(r.get("room")) or not r.get("hero") in range(7):continue
			if not r.has_all(["flags","arts","bag","seen","cards","pending","history","sequence","ending","result","x","y","hp","coins","charge"]):continue
			if not r.flags is Dictionary or not r.bag is Dictionary or not r.arts is Array or not r.cards is Array:continue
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
		run=r
		memory=data[2]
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
	if not memory.endings.has(run.ending):memory.endings.append(run.ending)
	if run.ending=="故人不识":memory.thread=true
	save()
