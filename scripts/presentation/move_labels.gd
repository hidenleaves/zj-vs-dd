extends RefCounted
## Text only. The move and character identifiers are the ones in stored matches.
const Roster=preload("res://scripts/characters/roster.gd")
const DEFAULT=["","普攻一","普攻二","普攻三","技能","奥义","空中攻击","普攻四","远攻","追击","普攻四","普攻五"]
const ULTIMATES=["核心过载","破势拳","灵狐 · 焚息","","飞瀑惊鸿","血月扇阵","万剑归一","孤关照雪","永夜归寂","四象归一"]
const SPECIAL={
	"moqianji":{1:"探步冲拳",2:"拧肩顶肘",3:"倒撑轮踢",4:"千络追缚",7:"双轨崩拳",8:"青鸢俯爆",10:"拔地冲天",11:"快速上弦"},
	"shenbaiye":{4:"花舞 / 绝影",7:"普攻四",8:"血月剑气",10:"普攻五",11:"普攻六"},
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
