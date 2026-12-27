extends RefCounted
## Only the sword pair has special dialogue. The final two-shot is silent.
## Lines are bound to stage order, not P1/P2, locale, mixer time or RNG.
const Clock=preload("res://scripts/combat/bout_clock.gd")
const ORDINARY:={
	"zj":["实战校准，开始。","目标已锁定。","接替完成。"],
	"boxer":["来，过两招！","好！打个痛快！","我来试试你！"],
	"xuanling":["","管好你自己吧！","继续！"],
	"yanqiu":["初次见面。","请。","接着来。"],
	"xuanyi":["陪我解解闷？","好啊，别后悔。","交给我吧。"],
	"qingya":["请赐教。","接剑。","退后，交给我。"],
	"yanchi":["接稳了。","先过我这关。","到此为止了。"],
	"shenbaiye":["请让我过去。","你累了。","请歇息吧。"],
	"moqianji":["悟巧，上！","听我号令！","咱们上！"],
}
# Each pair is keyed by the opening speaker.
const BONDS:={
	"sword":{
		"qingya":["还想逃去哪？","无知者无畏。"],
		"xuanyi":["到此为止吧。","绝无可能！"],
	},
}
const ONSET:={"zj":15,"boxer":10,"xuanling":13,"yanqiu":14,"xuanyi":14,
		"qingya":16,"yanchi":40,"shenbaiye":11,"moqianji":15}
const ROOT:="res://assets/characters/%s/entry/"
const MAX_LATE:=4
const LEAD:=5
const TAIL:=7


static func phrase(id:String,seat:int,order:int,bond:String,opener:String,start:int,length:int)->Dictionary:
	if not ORDINARY.has(id):return {}
	var words:String
	var key:String
	if bond.is_empty():
		words=ORDINARY[id][order]
		key=["open","reply","relay"][order]
	else:
		if not BONDS.has(bond) or not BONDS[bond].has(opener) or order>=2:return {}
		words=BONDS[bond][opener][order]
		key=bond+"_"+["open","reply"][order]
	if words.is_empty():return {}
	# Finish the command with the raised mechanical fist. Each original
	# recording has a different duration, from 39 to 81 ticks.
	var cue:int=[65,39,80][order] if id=="moqianji" else ONSET[id]
	return {"id":id,"seat":seat,"words":words,"take":key,
			"start":start,"cue":start+cue,"end":start+length}


# Short edits of the signed-off takes. Leave the end of the same 150
# committed frames free for the start signal, including four catch-up ticks.
static func sword_relay(ids:Array,left:int)->Array[Dictionary]:
	var q:bool=ids[left]=="qingya"
	return [
		{"id":ids[left],"seat":left,"words":"逃去哪？" if q else "到此为止。",
			"take":"meet_open","start":0,"cue":6,"end":61},
		{"id":ids[1-left],"seat":1-left,"words":"无知者无畏。" if q else "绝无可能！",
			"take":"meet_reply" if q else "sword_reply","start":62,"cue":67,"end":149 if q else 144}
	]


static func max_seconds(line:Dictionary)->float:
	# Protect the final syllable and leave the foley clear at the handoff.
	var release:=3 if String(line.take).begins_with("meet_") else TAIL
	return float(line.end-line.cue-release-MAX_LATE)/Clock.HZ


static func candidates(line:Dictionary)->Array:
	var base:String=ROOT%line.id+line.take
	return [base+".ogg",base+".wav"]


static func recording(line:Dictionary)->AudioStream:
	if line.is_empty():return null
	for path in candidates(line):
		if not ResourceLoader.exists(path):continue
		var clip:=ResourceLoader.load(path) as AudioStream
		if accepts(line,clip):return clip
	return null


static func accepts(line:Dictionary,clip:AudioStream)->bool:
	if not clip:return false
	if clip is AudioStreamOggVorbis and clip.loop:return false
	if clip is AudioStreamWAV and clip.loop_mode!=AudioStreamWAV.LOOP_DISABLED:return false
	return clip.get_length()>0. and clip.get_length()<=max_seconds(line)
