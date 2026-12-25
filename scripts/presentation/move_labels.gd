extends RefCounted
## Text only. The move and character identifiers are the ones in stored matches.
const Roster=preload("res://scripts/characters/roster.gd")
const DEFAULT=["","普攻一","普攻二","普攻三","技能","奥义","空中攻击","普攻四","远攻","追击","普攻四","普攻五"]
const ULTIMATES=["核心过载","破势拳","灵狐 · 焚息","","飞瀑惊鸿","血月扇阵","万剑归一","孤关照雪"]
const SPECIAL={
	"xuanling":{1:"直拳",2:"上勾拳",3:"灵狐击飞",7:"索敌飞踢",4:"赤红灵狼",8:"白焰光束"},
	"yanqiu":{4:"泼墨",8:"落款 / 换位"},
	"xuanyi":{4:"扇阵",8:"血步"},
	"yanchi":{4:"坠雪",5:"孤关照雪",8:"归鸿化龙"},
	"qingya":{4:"风斩",8:"云突"},
}

static func caption(id:String,move:int)->String:
	var slot:=Roster.IDS.find(id)
	if move==5 and slot>=0 and ULTIMATES[slot]!="":return ULTIMATES[slot]
	var names:Dictionary=SPECIAL.get(id,{})
	if names.has(move):return names[move]
	return DEFAULT[move] if move>0 and move<DEFAULT.size() else "出招"
