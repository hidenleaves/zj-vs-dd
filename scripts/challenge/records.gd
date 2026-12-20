extends RefCounted
## Only the personal best for each style / difficulty pair lives here.
## A partially loaded or newer format is never replaced.
const VERSION:=1
const FILE:="user://six_peaks_v1.cfg"
var file:String
var data:=ConfigFile.new()
var writable:=true
var message:=""

func _init(path:=FILE):
	file=path
	for source in [file,file+".bak"]:
		if not FileAccess.file_exists(source):continue
		var cfg:=ConfigFile.new()
		if cfg.load(source)!=OK or not cfg.has_section_key("info","version") or not cfg.has_section("best") and cfg.get_value("info","version",0)==VERSION:
			writable=false
			message="纪录文件损坏，保留原文件，本轮成绩不写入"
			continue
		if cfg.get_value("info","version",0)!=VERSION:
			writable=false
			message="纪录版本不兼容，保留原文件"
			return
		data=cfg
		if source!=file and not writable:message="已从备份读取，原文件损坏，本轮成绩不写入"
		break

func read_best(hero_id:String,difficulty:int) -> Dictionary:
	var key:=hero_id+"_"+str(difficulty)
	var value=data.get_value("best",key,{})
	if typeof(value)!=TYPE_DICTIONARY:return {}
	for field in ["wins","ticks","retries","hp"]:
		if typeof(value.get(field))!=TYPE_INT:return {}
	if not value.wins in range(1,7) or value.ticks<1 or value.retries not in [0,1,2] or value.hp not in range(1,101):return {}
	return value.duplicate()

func keep(hero_id:String,difficulty:int,result:Dictionary)->bool:
	var old:=read_best(hero_id,difficulty)
	if not old.is_empty():
		if result.wins < old.wins:return false
		if result.wins==old.wins:
			if result.retries<old.retries:return false
			if result.retries==old.retries and result.ticks>=old.ticks:return false
	if not writable:return false
	var copy:=ConfigFile.new()
	copy.parse(data.encode_to_text())
	copy.set_value("info","version",VERSION)
	copy.set_value("best",hero_id+"_"+str(difficulty),result.duplicate())
	var dest:=ProjectSettings.globalize_path(file)
	var pending:=dest+".tmp"
	var bak:=dest+".bak"
	if copy.save(pending)!=OK:
		message="纪录写入失败，原纪录已保留"
		return false
	var check:=ConfigFile.new()
	if check.load(pending)!=OK or check.get_value("best",hero_id+"_"+str(difficulty),{})!=result:
		message="纪录未通过回读，原纪录已保留"
		return false
	if FileAccess.file_exists(dest) and DirAccess.rename_absolute(dest,bak)!=OK:
		message="无法更新个人纪录，原纪录已保留"
		return false
	if DirAccess.rename_absolute(pending,dest)!=OK:
		if FileAccess.file_exists(bak):DirAccess.rename_absolute(bak,dest)
		message="无法更新个人纪录，原纪录已保留"
		return false
	data=copy
	message=""
	return true
