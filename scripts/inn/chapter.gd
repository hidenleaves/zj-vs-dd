extends RefCounted
## The six chapters of the first volume share a continuous, level fighting lane.
const ROOMS = {room="无名客栈 · 东厢",hall="无名客栈 · 大堂",town="武陵镇 · 西桥",path="听泉竹径",grove="灵狐浅滩",temple="古寺 · 三像庭",shrine="古寺 · 钟殿",vault="地宫 · 无相殿",roof="血月庭院"}
const ROAD = ["room","hall","town","path","grove","shrine","temple","vault","roof"]
const LEAD := 7
const LEAD_NAME := "沈归"
const TITLES=["客栈惊梦","石桥竹林","灵狐与少年","古寺无相","血月庭院","枕边红绳"]
const PART = {room=0,hall=0,town=1,path=1,grove=2,temple=3,shrine=3,vault=3,roof=4}
const ITEMS = {
	med=["金疮药","恢复三十五点生命"],qi=["回气散","下一战初始能量增加三十"],
	herb=["止血灵草","根须上沾着白毛。可为阿霜拔除余毒。"],
	jade=["半枚白玉","断口磨得圆润，半个字，摸不出写的是什么。"],
	page=["拳谱残页","集齐两页，参悟一次武学"],
	key=["无舌钟拓","吊环空着，钟却响了。内壁刻着「七日一劫」。"],
	letter=["七日后的信","寄给武陵镇无名客栈的沈归。若见持扇人，请替我还玉。"],
	scroll=["残碑拓本","掩耳、覆目、缄口。掌心磨得最亮的先按。"],
	memory=["守夜残音","一段被铜壁留住的声音。带到庭院，问问持扇人。"],
	fish=["桂花糕","恢复十五点生命。焦边的那块，阿蘅特地留给你。"],
	thread=["红绳","一绕，一穿，一抽。手指比人记得更牢。"],
	cinder=["焦边扇纸","指节大的一片，赤金粉下只剩半个墨字。"],
	logbook=["送信簿","蓝布封皮，边角起毛。走过的路，都得有个去处。"]
}
const PLAT = {room=[],hall=[],town=[],path=[],grove=[],temple=[],shrine=[],vault=[],roof=[]}
# Keep ids stable for pre-volume checkpoints. Left / right / middle on screen.
const SEALS = ["wind","chime","water"]
const STATUES = {"wind":0,"water":1,"chime":2}
const SET = {
	room=["bed 142 歇息 bed","letter 267 枕边信 sign","jade 767 窗棂油纸包 box","painting 990 墙上小镜 sign"],
	hall=["host 205 常掌柜 npc","stairs 389 上楼 door","boxer 495 秦烈 npc","board 640 徐先生 npc","portrait 737 旧画 sign","guest 835 湿衣客 npc","stove 930 阿蘅 npc","med 1030 药柜 box"],
	town=["trader 175 阿蘅的茶摊 npc","child 414 阿满 npc","qian 520 钱伯 npc","kite 632 纸鸢 loot","sword 820 青衫剑客 npc","bridge 1030 桥头告示 sign"],
	path=["brook 170 泉碑 stone","herb 363 灵草 loot","ridge 927 登上石桥 door","shade 815 竹影 npc","tracks 1070 铜铃余音 sign"],
	grove=["fox 266 受伤的白狐 fox","girl 629 水中画影 npc","bell 757 铃伢子 npc","altar 1050 灵泉 bed"],
	shrine=["statue 205 壁画残像 stone","guard 434 壁中剑影 npc","key 642 察看钟口 gear","well 1060 供灯 bed"],
	temple=["monk 151 守寺人 npc","scroll 324 无名残碑 stone","wind 481 掩耳像 stone","water 642 缄口像 stone","chime 791 覆目像 stone","vault 1154 地宫石门 door","page2 945 经箱 box"],
	vault=["record 204 铜壁 sign","trial 436 铜甲兵俑 npc","gear 844 无面铜像 gear","cache 616 铁匣 box"],
	roof=["scar 205 石栏旧梅 stone","fan 898 白衣持扇人 npc"]
}
const AFTER = {
	room=["letter 153 翻到信背 sign","echo 270 枕边扇纸 echo","jade 767 窗棂旧痕 box","journal 489 送信簿 sign"],
	hall=["host 205 常掌柜 npc","stove 365 阿蘅 npc","boxer 495 秦烈 npc","portrait 737 再看旧画 sign","dispatch 1080 推门送信 door"]
}
const STEPS={
	room=[["letter","letter","读信","读枕边那封信"],["jade","jade","取玉","查看东厢窗棂里的纸包"]],
	hall=[["host","host","问房钱","找常掌柜结房钱"],["board","board","听书","听徐先生讲无舌钟"],["portrait","portrait","看画","查看堂中的旧画"],["met_qin","boxer","问秦爷","问问角落里吃糕的秦爷"]],
	town=[["qian","qian","问灯","问钱伯桥上的灯"],["sword","sword","问剑痕","与青衫剑客交谈"],["bridge","bridge","读黄纸","看看桥头的黄纸告示"]],
	path=[["shade","shade","避影","抵住借脚的无面客"],["tracks","tracks","寻铃声","循铃声找白狐的踪迹"]],
	grove=[["bandage","fox","看伤","替白狐重新包扎后腿"],["bell","bell","问路","向玄铃打听上山的路"]],
	shrine=[["key","key","听钟","察看铜钟空着的吊环"]],
	temple=[["scroll","scroll","读碑","先读三像前的无名残碑"],["seal","wind","按三印","依掌印磨痕，由亮到暗"]],
	vault=[["watchman","gear","唤醒","靠近无相殿的铜像"]],
	roof=[["meeting","fan","赴约","赴庭院，寻白衣持扇人"]]
}
const LAST_STEPS={
	room=[["turned","letter","翻信","把枕边的信翻到背面"],["ash","echo","收扇纸","收好枕边烧焦的扇纸"],["checked","journal","记下","翻开蓝布送信簿"]],
	hall=[["abacus","host","接话","试着接上掌柜的话"],["ribbon","portrait","看画","再看看旧画里的袖口"],["sent","dispatch","启程","推门，往西送信"]]
}

static func bridge_y(_x:float)->float:
	return 167.

static func objects(room:String,after:=false)->Array:
	var out := []
	var index := ROAD.find(room)
	var entries:Array = (AFTER[room] if after else SET[room]).duplicate()
	if index>0:entries.append("prev 63 回去 door")
	if after:
		if room=="room":entries.append("next 1210 下楼 door")
	elif index>=0 and index<ROAD.size()-1 and room!="temple":
		entries.append("next 1210 "+ROOMS[ROAD[index+1]].replace(" ","")+" door")
	for raw in entries:
		var f=raw.split(" ")
		assert(f.size() in [4,5] and (f.size()==4 or f[4].is_valid_int()))
		out.append({id=f[0],x=int(f[1]),label=f[2],type=f[3],y=int(f[4]) if f.size()>4 else 280})
	return out

static func afterword(r:Dictionary)->bool:
	return r.flags.get("afterword","")=="walk"

static func section(r:Dictionary)->int:
	return 5 if afterword(r) else int(PART[r.room])

static func pending(room:String,f:Dictionary)->Array:
	var route:Dictionary=LAST_STEPS if f.get("afterword","")=="walk" else STEPS
	for step in route.get(room,[]):
		if not f.has(step[0]):return step
	return []

static func goal(f:Dictionary,room:String="")->String:
	if room!="":
		var step=pending(room,f)
		if step:return step[3]
		if f.get("afterword","")=="walk":return "下楼，再听一遍熟悉的吆喝" if room=="room" else "去门口"
		if room=="roof":return "与玄一过招"
		return "前往"+ROOMS[ROAD[ROAD.find(room)+1]]
	for place in ROAD:
		var next=pending(place,f)
		if next:return next[3]
	return "与玄一过招"

# Journal entries contain only information already available to this run.
# Progress, title, short instruction, map destination and a personal margin note.
static func tasks(r:Dictionary)->Array:
	var f:Dictionary=r.flags
	var lines=[["正传",TITLES[section(r)],goal(f,r.room),r.room,"这条路我来过吗？"]]
	if afterword(r):
		lines[0][4]="袖子一动，手腕上的结也跟着动。"
		if f.has("turned"):lines.append(["线索","信背","别再杀他了。","room","五个字，力道重得像是要划破纸。"])
		if f.has("ash"):lines.append(["线索","扇纸","那角扇纸，我没扔。","room","赤金粉落在手心，还有一点温度。"])
		if f.has("checked"):lines.append(["线索","新页","下一次，问清楚。","room","给自己送一趟信，这回不能再迟。"])
		if f.has("ribbon"):lines.append(["线索","旧画","袖口底下多了一截红。","hall","常掌柜又说，画上只有我一个人。"])
		return lines
	if f.has("letter"):lines[0][4]="若见持扇人，请替我还玉。"
	var completed={spar="已与秦烈过招",child="纸鸢回到阿满手里",help="白狐的伤已痊愈",guard="剑影退回壁中",trial="铜甲兵俑收拳"}
	var events=[
		["hall","spar","赴约","与秦烈切磋","留心他的右手边。那里还要坐一个人。","他果真给右边的人留着一拳的地方。"],
		["town","child","归鸢","把纸鸢还给阿满" if f.has("kite") else "替阿满取下桥边的纸鸢","阿满在茶摊与钱伯之间。","十五文，一包回气散。他还在等他爹。"],
		["grove","help","疗伤","替白狐敷药" if r.bag.has("herb") else "带灵草回浅滩","灵草在竹径的溪水边。","阿霜会在决战第二阶段补十八点气血。"],
		["shrine","guard","试剑","与壁里的剑影交手","那道剑光，离得远也能伤人。","剑影收了锋，背后那级台阶通往哪里？"],
		["vault","trial","试拳","试试铜甲兵俑的身手","贴着铜壁走，可以绕开。","它低下头，又等起了下一道脚步声。"]
	]
	for event in events:
		if event[0] not in r.seen:continue
		var done=f.has(event[1])
		var target=event[0]
		if not done and event[1]=="help" and not r.bag.has("herb") and "path" in r.seen:target="path"
		lines.append(["已了" if done else "未了",event[2],completed[event[1]] if done else event[3],target,event[5] if done else event[4]])
	if f.has("scrap"):
		if f.has("ink"):
			lines.append(["已了","渡人","画里人回到桥上","hall","若有空，回客栈看看那位湿衣客。"])
		else:
			lines.append(["未了","渡人","带湿画去浅滩问画中人","grove","有个人每过一座桥，身上就少一笔。"])
	if f.has("roll"):lines.append(["线索","竹林","遇玄铃，白狐阿霜。","grove","走丢了，就天天叫你的名字。"])
	if f.has("watchman"):lines.append(["线索","地宫","镇界一号，守夜。","vault","它叫我授权者。下回再问问。"])
	if f.has("gear"):lines.append(["线索","残音","斟茶时，给那人听一听。","vault","铜壁里有两道脚步。谁在等我？"])
	return lines
