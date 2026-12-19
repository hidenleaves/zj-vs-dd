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

func give(id:String,n:=1,sound:="pick"):
	r.bag[id]=r.bag.get(id,0)+n
	if r.bag[id]<=0:r.bag.erase(id)
	if n>0:
		a.toast(C.ITEMS[id][0]+"  × "+str(n),sound)
		if id in ["letter","jade","scroll","memory"] and not id in m.clues:m.clues.append(id)

func found(id:String,item:String,line:String):
	if f.has(id):
		say("旧迹","只剩一层薄灰。"+line)
		return
	f[id]=true
	var cue="box" if id in ["cache","jade","med","page1","page2","tea","ledger"] else "secret" if id=="gear" else "bell" if id=="key" else "pick"
	give(item,1,cue)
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
	if id.begins_with("origin:"):id=id.get_slice(":",1)
	if id.begins_with("passage:") and f.has("seal"):
		var exit_room=id.get_slice(":",1)
		f.passage=true
		a.travel(exit_room,{"room":390,"path":204,"grove":205,"vault":789}[exit_room])
		a.toast("倒影相通 · "+C.ROOMS[exit_room],"secret")
		return
	if f.has("passage") and id in ["altar","painting"]:
		if id=="altar":r.hp=100
		say("倒影","画中铜轮正缓缓转动。伸手，便可抵达地宫。",[["穿画返回地宫","passage:vault"],["留下",""]])
		return
	if preload("echoes.gd").inspect(self,id):return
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
		"ridge","descent":
			a.cross_bridge(id=="descent")
			a.music.cue("grass")
			a.fade=.24
		"stairs","down","foot","cavern":
			a.lane(id in ["stairs","cavern"])
			a.music.cue("door")
			a.fade=.32
		"tea":
			found("tea","fish","碟底压着一张字条。『给桥边的孩子留一块。他还在等他爹。』")
		"ledger":
			found("ledger","qi","房钱已结，落款却是明天。账本里夹着一包回气散，纸上有半道扇痕。")
		"prev":a.travel("temple" if r.room=="vault" else C.ROAD[C.ROAD.find(r.room)-1],1154 if r.room=="vault" else 1156)
		"next":
			if GATES.has(r.room) and not f.has(GATES[r.room]):say("行记",C.goal(f))
			else:a.travel(C.ROAD[C.ROAD.find(r.room)+1],109)
		"bed","altar","well":
			r.hp=100
			a.feedback.reward(a,"")
			a.toast("静息片刻 · 气血已满","use")
		"jade":found(id,id,"断口有个「还」字。凑近耳边，隐约能听见另半枚玉在碰着铜铃。")
		"host":
			if m.thread:say("掌柜","这根红绳……上回是两位一起来订的房。另一位呢？")
			elif m.loops:say("掌柜","客官昨晚休息得可好？",[["你刚才已经问过了","repeat"],["只是做了个梦",""]])
			else:say("掌柜","别问了，末班渡船还没走。……咦，你还没开口？快看堂里的告示吧。")
		"repeat":say("掌柜","可我才上工呀。怪事，你房里的灯油，倒像是烧了七夜。")
		"board":
			if not f.has("board"):a.music.cue("open")
			f.board=true
			say("告示 · 墨迹未干","寺钟已失铜舌，夜半仍鸣。过桥者若听见第三声，切莫回头。镇东石桥上留有寻山人的记号。")
		"boxer":
			if f.has("spar") and not f.has("gift") and r.bag.has("fish"):
				say("拳术师","小时候他一哭，我就带他去吃镇口的桂花糕。",[["把桂花糕递给他","gift"],["留着赶路",""]])
			elif f.has("spar"):say("拳术师","赢了也别回头。昨天我追着弟弟的声音进了竹林，里面站着的却是我自己。")
			else:say("拳术师","我这只手，右边总要空一拳。给弟弟留的。他三年没来啦。……喂，借你双手，试试我还记不记得怎么赢？",[["点到为止","fight:spar"],["等人要紧",""]])
		"guest":wet_guest()
		"med":found(id,id,"掌柜压了张小条：一人一份，伤好了记得回来报平安。")
		"trader":say("茶娘","水滚三遍，药才出味。身上还有 %d 文。"%r.coins,[["金疮药 · 八文","buy:med"],["回气散 · 十文","buy:qi"],["桂花糕 · 四文","buy:fish"],["告辞",""]])
		"child":
			if f.has(id):say("阿满","你看，线在往天上飘，风却往地底下吹。")
			elif f.has("kite"):
				f.child=true
				r.coins+=15
				give("qi",1,"quest")
				a.feedback.reward(a,"")
				say("阿满","我的燕子！给你十五文和爹的回气散。寺里的石门藏在大树后头，我爹从那里出来过。")
			else:say("阿满","我的纸鸢让风刮到桥边了。翅膀断了一边。帮我拿回来，好么？")
		"kite":
			if f.has("kite"):return a.toast("只剩半截线" if f.has("child") else "纸鸢已收好 · 去找阿满")
			f.kite=true
			a.toast("已取纸鸢 · 回去找阿满" if not f.has("child") else "只剩半截线","pick")
		"sword":say("青崖剑使","剑痕是我留下的。那人站在桥头，宁可断扇也不肯让开。可他身后……只有一座空镇。")
		"bridge":
			if not f.has("bridge"):a.music.cue("quest")
			f.bridge=true
			say("桥下三寸","水线下刻着一行字：听泉入竹，循爪痕而行。旁边还有一枚赤足印，脚尖朝着深水。")
		"brook":say("泉碑","流水向西，鱼却悬在半空。岸边的灵草能止血。再往前，影子会比人先到。")
		"herb":found(id,id,"根须沾着白毛。山里的小兽曾试着咬断它。")
		"page1","page2":found(id,"page","两张残页合读，可在行囊中参悟武学。另一页在"+("寺前经箱。" if id=="page1" else "竹径山上的水帘洞。"))
		"shade":
			if f.has(id):say("竹影","影子散去，露出一道通往溪边的血线。")
			else:say("无面客","你停下了，影子却多走了一步。它转身朝你伸出手。「把我的脚还来。」",[["迎战 · 留心对方突进","fight:shade"],["退开",""]])
		"tracks":
			if not f.has("shade"):return act("shade")
			if not f.has("tracks"):a.music.cue("quest")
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
			a.feedback.reward(a,"quest")
			say("玄铃","别怕，它记住你的气味了。等你撑不住时，听一听铃声。它还认得那半枚玉，地宫里也有一样的气味。")
		"girl":
			if f.has("ink"):
				say("砚秋","你替我护住了那半张画。瞧，桥上那个小人会挥手了。寺里的三幅画，记得从清早读到深夜。")
			elif f.has("scrap"):
				say("砚秋","快，把纸放进水里！画上那位大叔等了三年，水一干，他就又得从那座桥上掉下去。",[["放进溪里","ink"],["再想想",""]])
			else:say("砚秋","别踩水里的月亮！我才把它补好。寺里的三幅画，要从清早读到深夜。客栈那个浑身湿透的人，他还好吗？")
		"bell":
			if f.has("bell"):say("玄铃","寺里头最响的东西没有声音。要去地宫，先看碑。")
			elif f.has("help") or f.has("jade"):say("玄铃","你……怎么知道它怕疼？上回也有个人这么蹲着，拿一把很贵的扇子，给它挡了整夜的雨。",[["询问铜钟","pass"],["试试御灵术","fight:fox"],["离开",""]])
			else:say("玄铃","再走一步，我就放雷了！……你鞋底沾着它的血。要我信你，先把手里的家伙放下，或者，打赢我。",[["切磋","fight:fox"],["先去看看灵狐",""]])
		"pass":
			a.feedback.reward(a,"quest")
			f.bell=true
			say("玄铃","钟声是从地下往上传的。去无相殿，取下铜舌。若是见到另一只灵狐……替我告诉它，小的活下来了。")
		"monk":say("守寺人","我聋了四十年。昨夜我竟听见了钟。你要进石门？看碑，再照着摸三尊像。记错了，就从早晨重来。")
		"scroll":found(id,id,"早听泉，暮听钟，夜听风。\n依一日先后抚三像，石门自开。")
		"wind","water","chime":
			if f.has("seal"):return a.toast("石门已开 · 往东走")
			if id!=["water","chime","wind"][r.sequence.size()]:
				r.sequence=[]
				return a.toast("石像归寂 · 从清早重来","close")
			r.sequence.append(id)
			if r.sequence.size()==3:
				f.seal=true
				a.lock_times.seal=a.t
				a.music.cue("stone")
				a.toast("老树下传来石门滑动声","secret")
			else:a.toast("铭文亮起  %d / 3"%r.sequence.size(),"bell")
		"vault":
			if f.has("seal"):a.travel("vault",115)
			else:say("石门","门上三个凹槽。西边石碑也许留有开启的方法。")
		"statue":say("残像","石胎里嵌着一片扇骨。上面刻满细道，像极了客栈里记账的正字。")
		"guard":
			if f.has(id):say("空甲","壳内空无一人。甲片背后刻着「守住今日」。")
			else:say("无相守卫","壁画里少了个人。你听见剑刃在背后拖过石砖。\n「过此线者，须交出明日。」",[["破阵 · 防备远剑","fight:guard"],["暂退",""]])
		"key":
			if not f.has("guard"):return act("guard")
			found(id,id,"铜舌上粘着新鲜的血。台阶尽头有人轻轻合上了扇。")
		"record":say("铜壁残文","天裂之后，七日为一劫。死者归来，生者遗忘。唯有见月之人，不得安眠。")
		"trial":
			if f.has(id):say("夜巡铭牌","编号 ZJ。末条指令：留一盏灯，等他回来。")
			else:say("守夜残影","「访客识别失败。是否接替守夜？」\n一具古老的机甲睁开双眼。",[["接受挑战","fight:trial"],["绕过它",""]])
		"gear":
			if not f.has("jade"):return say("机芯","铜盘里映出客栈的窗。窗棂上，是不是有半块玉？从画里穿过去，再摸墙上的画就能回来。",[["穿画回西窗","passage:room"],["留下",""]])
			if not f.has("help"):return say("机芯","玉片嵌好了，指针却还向着浅滩。把手伸进倒影，竟能碰到竹叶。带灵草去找灵狐，借灵泉返回。",[["折回竹径采药","passage:path"],["直往浅滩","passage:grove"],["留下",""]])
			found(id,"memory","白狐的灵息点亮了铜盘。一个熟悉的声音说：「别问他月亮的事。把玉还给他，他就懂了。」")
		"cache":found(id,"qi","铁匣里有一包新药。纸包上写着明天的日期。")
		"scar":say("剑痕","剑尖朝外。有人在护着山下的小镇。再向前便是决战，最好先整理行囊。")
		"fan":
			var options=[["什么是上一次？","last"],["血月与你有什么关系？","moon"],["出手吧","fight:boss"]]
			if f.has("gear"):options.push_front(["把半枚玉还给他","truth"])
			options.append(["再等等",""])
			say("玄一","别看脚下。水里那个我，刚才没跟着你动。你拿走了「归」字，我便只能守着这柄「留」。" if r.hero==4 else ("这次还肯回来？我替你在石阶上留了个位置。" if m.loops else "呵……竟然走到了这里。这次，倒是比上一次快了不少。"),options)
		"scrap":
			a.music.cue("pick")
			f.scrap=true
			say("湿衣客","拿稳。纸里那人每过一座桥，就会少一笔。替我问问浅滩画画的姑娘，这算不算死？")
		"ink":
			if f.has("ink"):return
			f.ink=true
			a.feedback.reward(a,"")
			give("med",1,"quest")
			say("砚秋","活啦！一笔留给他，一笔留给你。送你一帖药，回去时，替我看看他的衣服干了没有。")
		"gift":
			if f.has("gift") or not r.bag.has("fish"):return
			give("fish",-1)
			f.gift=true
			a.feedback.reward(a,"")
			give("qi",1,"quest")
			say("拳术师","他最爱这口。你听，糕纸里有字！「哥，我先过桥了。」……我要去找他。这包药，留给你。")
		"last":say("玄一","你问到「次」字的时候，桥上那盏灯就灭了。你若不信……往下看。",[["追问血月","moon"],["接招","fight:boss"],["离开",""]])
		"moon":say("玄一","若我说这把扇子遮得住月亮，你信么？……来，替我撑过这一阵风。",[["出手","fight:boss"],["离开",""]])
		"truth":
			a.feedback.reward(a,"secret")
			f.truth=true
			say("玄一","我以为你会把它扔掉。两半玉一合，你我就只剩一道影子了。还敢吗？" if r.hero==4 else "……怎么偏偏找回了它。握紧了。这一回，看清楚我挡的是谁。",[["迎向扇影","fight:boss"]])

func wet_guest():
	if f.has("ink"):
		say("桥上人","掌柜拿了件干衣给我。真奇怪，过去三年我一直以为，雨是从我身上落下来的。")
	elif f.has("scrap"):
		say("湿衣客","浅滩那头有个姑娘在画画。顺水找，别把纸弄干了。")
	else:
		say("湿衣客","我在桥下捞到半张画。画里的姑娘冲我摆手，叫我别把它晒干。你说，她怕的是什么？",[["让我带去浅滩","scrap"],["我还赶路",""]])
