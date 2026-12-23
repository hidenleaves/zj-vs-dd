extends RefCounted
## Read-only, incremental view of our version-1 60 Hz recording. Store just the
## plotted scalars and normalized input masks. Never keep raw device events.
const KEYS=["jump","burst","attack","guard","skill","ranged","ultimate","drop"]
const LABELS=["跳","冲刺","普攻","防御","技能","远攻","奥义","穿台"]
const STATES=["自由","冲刺","防御","出招","受击","格挡","倒地 · KO","倒地","起身"]
enum Field { TICK, FREEZE, HIT, LIFE, QI, X, Y, STATE, MOVE, AGE, INPUT, DMG, NEXT_LIFE }
const STRIDE:=Field.NEXT_LIFE-Field.LIFE
var rows:Array[PackedInt32Array]=[]
var hits:=PackedInt32Array()
var stream:FileAccess
var header:Dictionary={}
var notice:=""
var expected:=0
var fps:=60
var corrupt:=false

func begin(record:Dictionary,directory:String):
	rows.clear()
	hits.clear()
	header.clear()
	corrupt=false
	notice=""
	stream=null
	expected=int(record.get("frame_count",0))
	var file:=str(record.get("frame_file",""))
	if expected<1 or file=="":
		notice="本局仅保存了对局汇总。"
		return
	if file.simplify_path().get_base_dir()!=directory.simplify_path().trim_suffix("/") or not file.ends_with(".jsonl.gz") or not FileAccess.file_exists(file):
		notice="未找到本局逐帧文件，仍可查看汇总。"
		return
	stream=FileAccess.open_compressed(file,FileAccess.READ,FileAccess.COMPRESSION_GZIP)
	if not stream:
		notice="无法打开本局逐帧文件，仍可查看汇总。"
		return
	header=_parse(stream.get_line())
	if header.get("type","")!="header" or int(header.get("format_version",0))!=1:
		notice="逐帧文件的版本不受支持。"
		close()
		return
	fps=clampi(int(header.get("physics_fps",60)),1,240)

func close():
	if stream:stream.close()
	stream=null

func _parse(line:String)->Dictionary:
	var parser:=JSON.new()
	if parser.parse(line)==OK and parser.data is Dictionary:return parser.data
	return {}

func advance(limit:=80):
	if not stream:return
	var started:=Time.get_ticks_usec()
	for i in limit:
		if stream.get_position()>=stream.get_length() or stream.eof_reached():
			close()
			if rows.is_empty():notice="逐帧内容为空，仅显示本局汇总。"
			elif corrupt or rows.size()!=expected:notice="记录不完整 · 仅显示可读帧"
			return
		var line:=stream.get_line().strip_edges()
		if line!="" and not _append(_parse(line)):corrupt=true
		if Time.get_ticks_usec()-started>=5000:break

func _append(frame:Dictionary)->bool:
	if frame.get("type","")!="frame" or not frame.get("players") is Array:return false
	var pair:Array=frame.players
	if pair.size()!=2 or not (pair[0] is Dictionary and pair[1] is Dictionary):return false
	var stamp:=int(frame.get("frame",0))
	if stamp<=0 or (not rows.is_empty() and stamp<=rows[-1][Field.TICK]):return false
	var raw=frame.get("inputs",{})
	var event=frame.get("impacts",[])
	var hurt=frame.get("damage_taken",[0,0])
	var duel=frame.get("duel",{})
	if not raw is Dictionary or not event is Array or not hurt is Array or hurt.size()<2 or not duel is Dictionary:return false
	var kind:=0
	for e in event:
		if e is Dictionary:kind=maxi(kind,3 if e.get("perfect",false) else 2 if e.get("blocked",false) else 1)
	var info:=PackedInt32Array([stamp,int(duel.get("freeze",0)),kind])
	for i in 2:
		var p:Dictionary=pair[i]
		var entry=raw.get("p%d"%(i+1),{})
		if not entry is Dictionary or not p.has("health"):return false
		var mask:=int(entry.get("axis",0)) + 1
		for j in KEYS.size():
			if entry.get(KEYS[j],false):mask|=(4<<j)
		info.append_array(PackedInt32Array([int(p.health),int(p.get("energy",0)),int(p.get("x",0)),int(p.get("y",0)),
			int(p.get("state_id",0)),int(p.get("move",0)),int(p.get("age",0)),mask,int(hurt[i])]))
	if kind or int(hurt[0])+int(hurt[1])>0:hits.append(rows.size())
	rows.append(info)
	return true

static func keys(mask:int)->String:
	var result:=PackedStringArray()
	if (mask&3)==0:result.append("←")
	if (mask&3)==2:result.append("→")
	for j in LABELS.size():
		if mask&(4<<j):result.append(LABELS[j])
	return "  ".join(result) if not result.is_empty() else "无"

func next_hit(current:int,forward:bool)->int:
	if hits.is_empty():return current
	var n:=hits.bsearch(current,not forward)
	if not forward:n-=1
	return hits[clampi(n,0,hits.size()-1)]
