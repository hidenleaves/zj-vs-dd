extends RefCounted
const C=preload("res://scripts/inn/chapter.gd")
const GATES={hall="board",town="bridge",path="tracks",grove="bell",shrine="key"}
const COST={med=8,qi=10,fish=4}
const ENDS={
	"梦未醒":["扇骨断了。玄一没有去捡，只伸手捂住了你的耳朵。","你没听见钟响。可是山下，整条街的灯一起灭了。","客栈西窗透进晨光，枕边落着一片烧焦的扇纸。"],
	"又一次":["你倒在最后一级石阶上。那柄折扇替你遮住了月光。","「疼么？……这一次，换我记着。」","有人一笔一笔涂掉了今天。窗外，茶娘又在叫卖头一笼桂花糕。"],
	"故人不识":["两半玉合在一起。玄一垂下折扇，连惯常的笑都忘了。","「你还记得怎么打这个结。可惜……已经不认得我了。」","他把红绳系回你的手腕。钟声倒着响了七下。","清晨第一缕光里，红绳仍在。另一端有一根细细的白发。"]}
var a
var r:Dictionary
var f:Dictionary
var m:Dictionary

func bind(scene):
	a=scene
	r=a.book.run
	f=r.flags
	m=a.book.memory

func say(who:String,line:String,options:Array=[]):
	a.talk(who,line,options)

func give(id:String,n:=1):
	r.bag[id]=r.bag.get(id,0)+n
	if r.bag[id]<=0:r.bag.erase(id)
	if n>0:
		a.toast(C.ITEMS[id][0]+"  × "+str(n),"pick")
		if id in ["letter","jade","scroll","memory"] and not id in m.clues:m.clues.append(id)

func found(id:String,item:String,line:String):
	if f.has(id):
		say("旧迹","只剩一层薄灰。"+line)
		return
	f[id]=true
	give(item)
	a.spark()
	say(C.ITEMS[item][0],line)

func use(id:String):
	match id:
		"med","fish":
			if r.hp>=100:return a.toast("气血已满")
			r.hp=mini(100,r.hp+(35 if id=="med" else 15))
		"qi":
			if r.charge:return a.toast("药力尚在")
			r.charge=30
		"page":
			if r.bag.page<2:return a.toast("还差一页")
			give(id,-2)
			a.reward()
			return
		_:return a.toast(C.ITEMS[id][1])
	give(id,-1)
	a.toast("已用 · "+C.ITEMS[id][0],"use")

func act(id:String):
	if id.begins_with("fight:"):
		a.fight(id.get_slice(":",1))
		return
	if id.begins_with("buy:"):
		var item=id.get_slice(":",1)
		if r.coins<COST[item]:return say("茶娘","铜钱不够？往东走，浅滩有一眼不要钱的泉。")
		r.coins-=COST[item]
		give(item)
		return
	match id:
		"prev":a.travel("temple" if r.room=="vault" else C.ROAD[C.ROAD.find(r.room)-1],593 if r.room=="vault" else 1156)
		"next":
			if GATES.has(r.room) and not f.has(GATES[r.room]):say("行记",C.goal(f))
			else:a.travel(C.ROAD[C.ROAD.find(r.room)+1],109)
		"bed","altar","well":
			r.hp=100
			a.spark()
			a.toast("静息片刻 · 气血已满","use")
		"letter":found(id,id,"信封上是你的笔迹。落款竟在七日之后。\n「西窗藏了半枚玉。若见持扇人，替我还他。」")
		"jade":found(id,id,"断口有个「还」字。凑近耳边，隐约能听见另半枚玉在碰着铜铃。")
		"painting":say("无题","画上的人也醒了。他抬起左手。你抬的是右手。" if m.loops else "一座断桥，七盏灭了的灯。画中人背对你，袖口滴下的墨还是温的。")
		"host":
			if m.thread:say("掌柜","这根红绳……上回是两位一起来订的房。另一位呢？")
			elif m.loops:say("掌柜","客官昨晚休息得可好？",[["你刚才已经问过了","repeat"],["只是做了个梦",""]])
			else:say("掌柜","别问了，末班渡船还没走。……咦，你还没开口？快看堂里的告示吧。")
		"repeat":say("掌柜","可我才上工呀。怪事，你房里的灯油，倒像是烧了七夜。")
		"board":
			f.board=true
			say("告示 · 墨迹未干","寺钟已失铜舌，夜半仍鸣。过桥者若听见第三声，切莫回头。镇东石桥上留有寻山人的记号。")
		"boxer":
			if f.has("spar") and not f.has("gift") and r.bag.has("fish"):
				say("拳术师","小时候他一哭，我就带他去吃镇口的桂花糕。",[["把桂花糕递给他","gift"],["留着赶路",""]])
			elif f.has("spar"):say("拳术师","赢了也别回头。昨天我追着弟弟的声音进了竹林，里面站着的却是我自己。")
			else:say("拳术师","我答应弟弟教他拆招，等了三年。你陪我练一趟？J 出拳，K 守，L 出招，满气 K 加 L。",[["点到为止","fight:spar"],["等人要紧",""]])
		"guest":wet_guest()
		"med":found(id,id,"掌柜压了张小条：一人一份，伤好了记得回来报平安。")
		"trader":say("茶娘","水滚三遍，药才出味。身上还有 %d 文。"%r.coins,[["金疮药 · 八文","buy:med"],["回气散 · 十文","buy:qi"],["桂花糕 · 四文","buy:fish"],["告辞",""]])
		"child":
			if f.has(id):say("阿满","你看，线在往天上飘，风却往地底下吹。")
			elif f.has("kite"):
				f.child=true
				r.coins+=15
				give("qi")
				say("阿满","我的燕子！给你十五文和爹的回气散。寺里的石门开在头顶，爹说得跳上去。")
			else:say("阿满","我的纸鸢挂在高处了。从左边的矮檐往上跳就够得着。帮我拿回来，好么？")
		"kite":
			f.kite=true
			a.toast("已取纸鸢 · 回去找阿满" if not f.has("child") else "只剩半截线","pick")
		"sword":say("青崖剑使","剑痕是我留下的。那人站在桥头，宁可断扇也不肯让开。可他身后……只有一座空镇。")
		"bridge":
			f.bridge=true
			say("桥下三寸","水线下刻着一行字：听泉入竹，循爪痕而行。旁边还有一枚赤足印，脚尖朝着深水。")
		"brook":say("泉碑","流水向西，鱼却悬在半空。高处的灵草能止血。再往前，影子会比人先到。")
		"herb":found(id,id,"根须沾着白毛。山里的小兽曾试着咬断它。")
		"page1","page2":found(id,"page","两张残页合读，可在行囊中参悟武学。另一页在"+("寺前经箱。" if id=="page1" else "竹径高处。"))
		"shade":
			if f.has(id):say("竹影","影子散去，露出一道通往溪边的血线。")
			else:say("无面客","「别回头。」声音从你身后传来。脚下的影子拔地而起。",[["迎战 · 留心对方突进","fight:shade"],["退开",""]])
		"tracks":
			if not f.has("shade"):return act("shade")
			f.tracks=true
			say("石上爪痕","一大一小两行爪痕。大的一直护着小的，经过这里时，只剩下小的了。")
		"fox":
			if f.has("help"):say("灵狐","它用鼻尖推你的手，把一根红线放在玉佩原本该系绳的位置。")
			elif r.bag.has("herb"):say("灵狐","它的前爪还在流血，喉间发出幼兽般的哀鸣。",[["捣碎灵草替它止血","treat"],["稍后再来",""]])
			else:say("灵狐","小兽缩起受伤的爪子。竹径靠西的矮台上长着止血灵草。")
		"treat":
			if f.has("help") or not r.bag.has("herb"):return
			give("herb",-1)
			f.help=true
			a.spark()
			say("玄铃","别怕，它记住你的气味了。等你撑不住时，听一听铃声。它还认得那半枚玉，地宫里也有一样的气味。")
		"girl":
			if f.has("ink"):
				say("砚秋","你替我护住了那半张画。瞧，桥上那个小人会挥手了。寺里的三幅画，记得从清早读到深夜。")
			elif f.has("scrap"):
				say("砚秋","快，把纸放进水里！画上那位大叔等了三年，水一干，他就又得从那座桥上掉下去。",[["放进溪里","ink"],["再想想",""]])
			else:say("砚秋","别踩水里的月亮！我才把它补好。寺里的三幅画，要从清早读到深夜。客栈那个浑身湿透的人，他还好吗？")
		"bell":
			if f.has("bell"):say("玄铃","寺里头最响的东西没有声音。要去地宫，先看碑。")
			elif f.has("help") or f.has("jade"):say("玄铃","它在冲你摇尾巴。奇怪，除了那位持扇的客人，它从没这样亲过谁。",[["询问铜钟","pass"],["试试御灵术","fight:fox"],["离开",""]])
			else:say("玄铃","站住！追它的人也说自己是来帮忙的。想过这条溪，先让我看看你的本事。",[["切磋","fight:fox"],["先去看看灵狐",""]])
		"pass":
			f.bell=true
			say("玄铃","钟声是从地下往上传的。去无相殿，取下铜舌。若是见到另一只灵狐……替我告诉它，小的活下来了。")
		"monk":say("守寺人","我敲了一辈子钟。如今是钟在敲我。你若想听懂它，先听石碑，再摸三座像。错了，就从清早重来。")
		"scroll":found(id,id,"早听泉，暮听钟，夜听风。\n依一日先后抚三像，石门自开。")
		"wind","water","chime":
			if f.has("seal"):return a.toast("石门已开 · 往高处走")
			if id!=["water","chime","wind"][r.sequence.size()]:
				r.sequence=[]
				return a.toast("石像归寂 · 从清早重来","close")
			r.sequence.append(id)
			a.spark()
			if r.sequence.size()==3:
				f.seal=true
				a.toast("头顶传来石门滑动声","secret")
			else:a.toast("铭文亮起  %d / 3"%r.sequence.size(),"bell")
		"vault":
			if f.has("seal"):a.travel("vault",115)
			else:say("石门","门上三个凹槽。下方石碑也许留有开启的方法。")
		"statue":say("残像","石胎里嵌着一片扇骨。上面刻满细道，像极了客栈里记账的正字。")
		"guard":
			if f.has(id):say("空甲","壳内空无一人。甲片背后刻着「守住今日」。")
			else:say("无相守卫","画上的剑客从壁上走下，剑锋落在钟前。\n「过此线者，须交出明日。」",[["破阵 · 防备远剑","fight:guard"],["暂退",""]])
		"key":
			if not f.has("guard"):return act("guard")
			found(id,id,"铜舌上粘着新鲜的血。台阶尽头有人轻轻合上了扇。")
		"record":say("铜壁残文","天裂之后，七日为一劫。死者归来，生者遗忘。唯有见月之人，不得安眠。")
		"trial":
			if f.has(id):say("夜巡铭牌","编号 ZJ。末条指令：留一盏灯，等他回来。")
			else:say("守夜残影","「访客识别失败。是否接替守夜？」\n一具古老的机甲睁开双眼。",[["接受挑战","fight:trial"],["绕过它",""]])
		"gear":
			if not f.has("jade"):return say("机芯","半月形的凹孔正映出客栈西窗。窗棂高处，有东西一闪。")
			if not f.has("help"):return say("机芯","玉片正好嵌入，却还缺一缕灵息。浅滩传来受伤幼兽的呜咽。")
			found(id,"memory","白狐的灵息点亮了铜盘。一个熟悉的声音说：「别问他月亮的事。把玉还给他，他就懂了。」")
		"cache":found(id,"qi","铁匣里有一包新药。纸包上写着明天的日期。")
		"scar":say("剑痕","剑尖朝外。有人在护着山下的小镇。再向前便是决战，最好先整理行囊。")
		"fan":
			var options=[["什么是上一次？","last"],["血月与你有什么关系？","moon"],["出手吧","fight:boss"]]
			if f.has("gear"):options.push_front(["把半枚玉还给他","truth"])
			options.append(["再等等",""])
			say("玄一","原来镜中人也会走出镜子。那你猜，我们谁才是影子？" if r.hero==4 else ("这次还肯回来？我替你在石阶上留了个位置。" if m.loops else "呵……竟然走到了这里。这次，倒是比上一次快了不少。"),options)
		"scrap":
			f.scrap=true
			say("湿衣客","拿稳。纸里那人每过一座桥，就会少一笔。替我问问浅滩画画的姑娘，这算不算死？")
		"ink":
			if f.has("ink"):return
			f.ink=true
			give("med")
			say("砚秋","活啦！一笔留给他，一笔留给你。送你一帖药，回去时，替我看看他的衣服干了没有。")
		"gift":
			if f.has("gift") or not r.bag.has("fish"):return
			give("fish",-1)
			f.gift=true
			give("qi")
			say("拳术师","他最爱这口。你听，糕纸里有字！「哥，我先过桥了。」……我要去找他。这包药，留给你。")
		"last":say("玄一","上一次你问的也是这一句。连停顿的地方，都分毫不差。",[["追问血月","moon"],["接招","fight:boss"],["离开",""]])
		"moon":say("玄一","若我说这把扇子遮得住月亮，你信么？……来，替我撑过这一阵风。",[["出手","fight:boss"],["离开",""]])
		"truth":
			f.truth=true
			say("玄一","……怎么偏偏找回了它。握紧了。这一回，看清楚我挡的是谁。",[["迎向扇影","fight:boss"]])

func wet_guest():
	if f.has("ink"):
		say("桥上人","掌柜拿了件干衣给我。真奇怪，过去三年我一直以为，雨是从我身上落下来的。")
	elif f.has("scrap"):
		say("湿衣客","浅滩那头有个姑娘在画画。往高处找，别把纸弄干了。")
	else:
		say("湿衣客","我在桥下捞到半张画。画里的姑娘冲我摆手，叫我别把它晒干。你说，她怕的是什么？",[["让我带去浅滩","scrap"],["我还赶路",""]])
