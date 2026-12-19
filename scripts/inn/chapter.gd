extends RefCounted
const ROOMS = {room="无名客栈 · 西窗",hall="无名客栈 · 大堂",town="落灯镇",path="听泉竹径",grove="灵狐浅滩",temple="沉钟寺 · 前庭",shrine="无相殿",vault="地宫 · 逆刻",roof="悬月台"}
const ROAD = ["room","hall","town","path","grove","temple","shrine","roof"]
const HERO = ["ZJ","拳术师","鸣人","砚秋","玄一","青崖剑使","玄铃"]
const STYLE = ["机巧重装 · 守住阵线","贴身短打 · 铁拳破阵","疾行突袭 · 连击压制","御墨成潮 · 远近皆宜","折扇回旋 · 引敌近身","凝气成剑 · 推退强敌","御灵同行 · 雷霆牵制"]
const ITEMS = {med=["金疮药","恢复三十五点生命"],qi=["回气散","下一战初始能量增加三十"],herb=["止血灵草","浅滩的伤兽或许用得上"],jade=["半枚玉佩","断口刻着一个小小的「还」字"],page=["拳谱残页","集齐两页，参悟一次武学"],key=["铜舌","从无相殿取下，可叩响天台铜钟"],letter=["迟来的信","落款七日后。若见持扇人，请替我还玉。"],scroll=["拓本","早听泉，暮听钟，夜听风。"],memory=["逆刻残音","不是问罪。把两半玉交回他手里。"],fish=["桂花糕","恢复十五点生命，也有人在等它"],thread=["红绳","绳结会在回溯后留在腕上"]}
const PLAT = {
	room=[[400,610,222],[655,820,166],[880,1020,216]],
	hall=[[390,550,218],[593,790,153],[833,1000,207],[1047,1168,144]],
	town=[[315,490,220],[537,720,164],[805,950,215]],
	path=[[250,435,221],[484,667,165],[720,894,220]],
	grove=[[315,490,219],[540,710,163],[762,920,220]],
	temple=[[250,417,220],[469,680,162],[750,906,217]],
	shrine=[[191,367,221],[412,552,158],[594,747,103],[785,975,161]],
	vault=[[332,510,220],[540,700,166],[770,918,220]],
	roof=[[236,402,224],[442,600,164],[644,744,107]]}
# Ground coordinates are shared by the painter, collision and interaction.
const SET = {
	room=["bed 142 歇息 bed","letter 330 枕边信 sign","jade 767 窗棂微光 box 166","painting 990 墙上的画 sign"],
	hall=["host 205 掌柜 npc","boxer 415 拳术师 npc","board 640 告示 sign","guest 835 湿衣客 npc","med 1030 药柜 box"],
	town=["trader 175 茶娘 npc","child 414 阿满 npc","kite 632 纸鸢 loot 164","sword 820 青崖剑使 npc","bridge 1030 桥下刻痕 stone"],
	path=["brook 170 泉碑 stone","herb 363 灵草 loot 221","page1 586 旧拳谱 box 165","shade 815 竹影 npc","tracks 1070 抓痕 sign"],
	grove=["fox 266 受伤的灵狐 fox","girl 629 画中少女 npc 163","bell 757 玄铃 npc","altar 1050 灵泉 bed"],
	temple=["monk 151 守寺人 npc","scroll 324 碑文 stone","wind 506 风像 stone","water 705 泉像 stone","chime 905 钟像 stone","vault 593 石门 door 162","page2 1090 经箱 box"],
	shrine=["statue 205 残像 stone","guard 605 无相守卫 npc","key 890 钟心 gear","well 1060 供灯 bed"],
	vault=["record 204 铜壁 sign","trial 436 守夜残影 npc","gear 844 逆刻机芯 gear","cache 616 铁匣 box 166"],
	roof=["scar 205 剑痕 stone","fan 898 玄一 npc"]}
static func objects(room:String)->Array:
	var out := []
	var index := ROAD.find(room)
	var entries:Array = SET[room].duplicate()
	if index>0 or room=="vault": entries.append("prev 63 回去 door")
	if index>=0 and index<ROAD.size()-1: entries.append("next 1210 "+ROOMS[ROAD[index+1]].replace(" ","")+" door")
	for raw in entries:
		var f=raw.split(" ")
		assert(f.size() in [4,5] and (f.size()==4 or f[4].is_valid_int()))
		out.append({id=f[0],x=int(f[1]),label=f[2],type=f[3],y=int(f[4]) if f.size()>4 else 280})
	return out

static func goal(f:Dictionary)->String:
	for pair in [["board","在大堂读告示，查明钟声来处"],["bridge","调查落灯镇东面的石桥"],["shade","击退竹径上的影子"],["tracks","调查竹径尽头的抓痕"],["bell","去浅滩见玄铃"],["guard","去无相殿取回钟心"],["key","调查守卫身后的铜舌"]]:
		if not f.has(pair[0]): return pair[1]
	return "到悬月台，与折扇之人相见"

static func tasks(r:Dictionary)->Array:
	var f:Dictionary=r.flags
	var lines=["主线　"+goal(f)]
	for row in [["hall","spar","赴约　与拳术师切磋"],["town","child","归鸢　替阿满取下高处的纸鸢"],["grove","help","疗伤　带灵草回浅滩，察看灵狐"],["temple","seal","沉钟　按碑文顺序触碰三像"],["vault","trial","守夜　击败密室的残影"]]:
		if r.seen.has(row[0]): lines.append(("已了　" if f.has(row[1]) else "未了　")+row[2])
	if f.has("scrap"):lines.append("已了　画里人回到桥上" if f.has("ink") else "未了　带湿画到灵狐浅滩高处问砚秋")
	if f.has("letter"): lines.append("信上说要还玉。西窗高处似有微光。")
	if f.has("seal"): lines.append("石门在三像上方。机芯里留着谁的声音？")
	if f.has("help"): lines.append("灵狐会在决战血月初现时为你恢复生命。")
	return lines
