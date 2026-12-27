extends RefCounted
## A fighter has one opening, one answer and one relay line. Only the two
## relationships in BoutClock have their own words or a shared final shot.
## Lines are bound to stage order, not P1/P2, locale, mixer time or RNG.
const Clock=preload("res://scripts/combat/bout_clock.gd")
const ORDINARY:={
	"zj":["实战校准，开始。","目标已锁定。","接替完成。"],
	"boxer":["来，过两招！","好！打个痛快！","你歇着，我顶上！"],
	"xuanling":["阿霜，跟紧我。","阿霜，咱俩上！","换我和阿霜来！"],
	"yanqiu":["站好，给你画一张。","容我蘸一笔。","这笔，我来续。"],
	"xuanyi":["陪我解解闷？","好啊，别后悔。","辛苦了。交给我吧。"],
	"qingya":["请赐教。","接剑。","退后，交给我。"],
	"yanchi":["这一枪，接稳了。","先过我这关。","这次，换我守关。"],
	"shenbaiye":["小心，别惊了它。","这回，换你先请。","歇会儿吧。我来。"],
	"moqianji":["悟巧，亮个相！","青鸢，听我号令！","悟巧，咱们补上！"],
}
# Keys inside a bond are the *opening* speaker. The last phrase is theirs
# again, under a two-shot. The other fighter answers that line with a gesture.
const BONDS:={
	"tea":{
		"xuanling":["哥，茶还给你留着。","嗯，陪你喝完再走。","说好了啊。"],
		"xuanyi":["茶又凉了？","哥，你还知道回来。","这回，我来烧水。"],
	},
	"sword":{
		"qingya":["扇骨上的剑痕，还在？","只差半寸。","这回，够了。"],
		"xuanyi":["你的剑路，我都记得。","雪地里那一剑呢？","……这一剑，新鲜。"],
	},
}
const ONSET:={"zj":15,"boxer":10,"xuanling":13,"yanqiu":14,"xuanyi":14,
		"qingya":16,"yanchi":40,"shenbaiye":11,"moqianji":15}
const ROOT:="res://assets/characters/%s/entry/"
const MAX_LATE:=4
const LEAD:=5
const TAIL:=7
const ECHO_LENGTH:=Clock.BOND_TICKS-18


static func phrase(id:String,seat:int,order:int,bond:String,opener:String,start:int,length:int)->Dictionary:
	if not ORDINARY.has(id):return {}
	var words:String
	var key:String
	if bond.is_empty():
		words=ORDINARY[id][order]
		key=["open","reply","relay"][order]
	else:
		words=BONDS[bond][opener][order]
		key=bond+"_"+["open","reply","echo"][order]
	var cue:int=12 if order==2 and not bond.is_empty() else ONSET[id]
	return {"id":id,"seat":seat,"words":words,"take":key,
			"start":start,"cue":start+cue,"end":start+length}


static func max_seconds(line:Dictionary)->float:
	# Protect the final syllable and leave the foley clear at the handoff.
	return float(line.end-line.cue-TAIL-MAX_LATE)/Clock.HZ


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
