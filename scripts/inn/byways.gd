extends RefCounted
## Optional spaces stay attached to the original room id. No new campaign gates.
const C=preload("chapter.gd")
const NAMES={
	"gallery":"客栈 · 临河廊","pass":"竹径 · 听泉桥","cave":"水帘洞 · 藏卷",
	"inn":"武陵镇 · 渡头","kitchen":"客栈 · 桂花院","eaves":"客栈 · 望月脊",
	"library":"古寺 · 经阁","engine":"地宫 · 天枢","altar_roof":"血月庭院 · 祭楼"
}
# Parent, entry point, label, spawn/return.
const BRANCHES={
	inn=["hall",1126,"看渡头",350],
	kitchen=["hall",296,"入后厨",96],
	eaves=["gallery",1110,"登屋脊",144],
	library=["temple",237,"入藏经阁",141],
	engine=["vault",1090,"下探天枢",114],
	altar_roof=["roof",485,"登祭楼",144]
}
const STOPS={
	inn=["mooring 840 系船绳 sign","ferry_tea 1195 渡口茶盏 bed"],
	kitchen=["steamer 245 蒸笼 sign","cistern 853 井中倒影 sign","coat 1043 晾着的衣衫 sign"],
	eaves=["sunset 636 倚檐远望 sign","windbell 1052 听风铃 sign"],
	library=["incense 465 上香 sign","catalog 876 旧经匣 sign","chain 1101 锁链暗道 door"],
	engine=["nightlamp 395 守夜灯 sign","orrery 724 轻拨星轨 gear","watch 1095 列阵的空甲 sign"],
	altar_roof=["silhouette 640 遥望血月庭院 sign","altar_fan 1050 扇骨刻痕 sign"]
}
const MOMENTS={
	mooring=["系船绳","一头系着船，一头系着岸。沈归捏住绳尾，一绕，一穿，一抽。手指比眼睛先认出了结。"],
	ferry_tea=["茶摊","两盏茶，一盏烫得碰不得，另一盏早就结了层薄冰。"],
	steamer=["蒸笼","第二层留着两块糕。笼屉底下刻着个歪歪扭扭的「兄」字。"],
	cistern=["井中倒影","我站在井边，水里那个人却还在赶路。他手里捏着我的信。"],
	coat=["蓝布衫","袖口细细缝着三条鱼。风过天井，唯独这件衣衫没动。"],
	sunset=["沈归","从这儿往下看，能望见整个镇子。身旁的瓦片还是热的。"],
	windbell=["檐铃","铜片上有两个人的指印。风从东边来，铃声却在我左耳里响。"],
	incense=["青烟","烟绕着石像打了个结，向地底钻去。脚下有扇门。"],
	catalog=["经匣","左像掌纹叫人磨得最亮，右像次之，中间那尊的手几乎没人碰。末页画着一条通往地宫的暗道。"],
	nightlamp=["守夜灯","灯罩里面有一片红纸，正好可以补上那把折扇缺的角。"],
	orrery=["逆刻星轨","天上的星星往回走了一格。铜臂托着一个声音。「晚些回来也好，灯还亮着。」"],
	watch=["空甲","数到第七副，里面响起了敲门声。两短一长。是我送信时敲的暗号。"],
	silhouette=["沈归","那人把折扇朝山下斜了斜。月光落在他身上，没再往前一步。"],
	altar_fan=["扇骨","一片薄薄的扇骨，刻痕叠着刻痕。最旧的一道，已经被人摸平了。"],
	shrine_lamp=["桥头石灯","灯芯拴着一根狐毛，毛尖上挂着血珠。去浅滩前，该备些灵草。"],
	bamboo_box=["旧木匣","一张裁成燕子形的薄纸。字被水泡开了，只剩一句「阿满，等我回来」。"]
}

static func place(r:Dictionary)->String:
	var f:Dictionary=r.flags
	var sub=f.get("annex","")
	if sub in BRANCHES:
		var parent=BRANCHES[sub][0]
		if parent==r.room or (parent=="gallery" and r.room=="hall" and f.get("upper_room","")=="hall"):
			return sub
	if r.room=="path" and f.get("high_path",false):return "pass"
	if f.get("upper_room","")==r.room:
		if r.room=="hall":return "gallery"
		if r.room=="path":return "cave"
	return r.room

static func label(r:Dictionary)->String:
	return NAMES.get(place(r),C.ROOMS[r.room])

static func add_doors(list:Array,room:String):
	for k in BRANCHES:
		var b=BRANCHES[k]
		if room==b[0]:
			list.append({id="visit_"+k,x=b[1],label=b[2],type="door",y=98 if room=="gallery" else 280})

static func enter(a,k:String,x:float=-1.):
	var b=BRANCHES[k]
	a.feedback.clear()
	a.upper=false
	a.r.flags.annex=k
	a.r.flags["seen_"+k]=true
	a.objects=[{id="leave_annex",x=b[3],label="返回"+("回廊" if k=="eaves" else C.ROOMS[a.r.room].split(" · ")[-1]),type="door",y=280}]
	for raw in STOPS[k]:
		var bits=raw.split(" ")
		a.objects.append({id=bits[0],x=int(bits[1]),label=bits[2],type=bits[3],y=280})
	a.r.x=b[3]+46 if x<0 else clampf(x,25.,1255.)
	a.r.y=280
	a.vy=0.
	a.speed=0.
	a.near=""
	a.face=1
	a.grounded=true
	a.cam=clampf(a.r.x-320.,0.,640.)
	a.music.place(k,a.r.flags,a.book.memory.loops)
	a.music.cue("door")
	a.fade=.31
	a.panel("walk")
	if x<0:a.toast(NAMES[k],"open")
	a.save()

static func act(a,id:String)->bool:
	var f:Dictionary=a.r.flags
	if id.begins_with("visit_"):
		var k=id.trim_prefix("visit_")
		if k in BRANCHES:enter(a,k)
		return true
	if id=="leave_annex" and f.has("annex"):
		var b=BRANCHES[f.annex]
		f.erase("annex")
		if b[0]=="gallery":
			a.lane(true)
			a.r.x=b[1]
			a.cam=clampf(a.r.x-320.,0.,640.)
			a.music.cue("door")
			a.fade=.31
			a.save()
		else:a.travel(a.r.room,b[1])
		return true
	if id=="chain":
		if f.has("seal"):
			a.travel("vault",115)
		else:
			a.talk("锁链","锁环上刻着耳、目、口。三道栓都牵向了院子里的石像。")
		return true
	if id not in MOMENTS:return false
	var text=MOMENTS[id][1]
	if id=="coat" and f.has("ink"):text="袖口已经干透。隔墙那头，湿衣客轻快地吹起了口哨。"
	if id=="mooring" and a.book.memory.loops>0:text="绳头绑在岸上，船却已驶到对岸。船尾坐着一个披黄围巾的人。"
	if id=="sunset" and a.book.memory.loops>0:text="客栈的窗户里，我刚刚醒来。"
	var sounds={"orrery":"orrery","windbell":"eave","catalog":"paper","incense":"secret","altar_fan":"secret","steamer":"pot","coat":"paper","cistern":"rill","nightlamp":"pot"}
	if not f.has(id):
		f[id]=true
		a.feedback.reward(a,sounds.get(id,"open"))
		if id=="bamboo_box":
			a.r.coins+=4
			a.toast("匣中拾得四文","pick")
	elif id in ["windbell","orrery","cistern","steamer"]:a.music.cue(sounds[id])
	a.talk(MOMENTS[id][0],text)
	return true
