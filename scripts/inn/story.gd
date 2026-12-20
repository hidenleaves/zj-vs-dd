extends RefCounted
const C=preload("chapter.gd")
const Volume=preload("volume.gd")
const COST={med=8,qi=10,fish=4}
# These values stay compatible with every existing slot. Local variations of
# a chapter do not unlock or name any of the three final endings of the book.
const TITLES={"梦未醒":"枕边红绳","又一次":"雨中留扇","故人不识":"画里有两人"}
const ENDS={
	"梦未醒":["折扇又断了。他替我系好红绳，捂住我的耳朵。","他说，天亮我就会忘记。","我全记得。信纸翻过来，多了一行我的字。","「别再杀他了。」"],
	"又一次":["输掉这一场，雨却没淋在我身上。","那柄赤金折扇，替我遮住了月亮。","醒来时，信封还是湿的。"],
	"故人不识":["守夜的铜壁里，有人在三步之外等我。","那夜雨下得大，扇下的阿霜没淋着。","画中人白袖下，也多了一根红绳。","「这一回，咱俩把话问清楚。」"]
}
const THEN={
	"chimes":"outward","keeper":"read:permission","permission":"unlock",
	"first_tea":"read:offer","offer":"parley","fan_light":"parley",
	"fan_cost":"parley","listen":"parley","challenge":"fight:boss",
	"leave":"read:knot","knot":"tie","loop":"cross","pull":"fasten","road":"sent","qin":"invite","turn":"flip","again":"answer",
	"fox":"remedy","debt":"brace","uphill":"signed"
}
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

func read(id:String,i:=0):
	var lines:Array=Volume.SPREADS[id]
	var page:Array=lines[i]
	var next:String="read:"+id+":"+str(i+1) if i<lines.size()-1 else THEN.get(id,"")
	var choices=[]
	match next:
		"tie":choices=[["一绕","read:loop"]]
		"cross":choices=[["一穿","read:pull"]]
		"fasten":choices=[["一抽，系紧","read:road"]]
		"invite":choices=[["点到为止","fight:spar"],["问他可见过持扇人","read:qin_wait"],["待会儿再来",""]]
		"flip":choices=[["翻到背面","reverse"]]
		"answer":choices=[["接话 · 浓一点","strong"],["把茶端起来","cold"]]
		"remedy":
			if r.bag.has("herb"):choices.append(["以灵草拔去黑气","treat"])
			choices.append(["用随身的药包扎","wrap"])
			choices.append(["先放下药囊",""])
		"brace":choices=[["撑到铃响 · 留心突进","fight:shade"],["退开",""]]
	if choices:next=""
	# The courier only learns the name after asking for it. Keep the
	# speaker's identity for animation while the reader sees his description.
	var unnamed=id=="first_tea" and i<4 and page[0]=="玄一" and not m.loops
	a.talk(page[0],page[1],choices,"白衣人" if unnamed else "")
	a.advance_to=next
	a.shot=page[2] if page.size()>2 else ""
	if a.shot!=a.previous_shot:
		a.shot_start=a.t
		a.previous_shot=a.shot
	a.portrait=page[3] if page.size()>3 else ""
	if page.size()>4:a.music.cue(page[4])
	r.erase("prompt")
	r.reading=[id,i]

func resume():
	var mark=r.get("reading",[])
	var previous=r.history.duplicate()
	if mark.size()==2:read(mark[0],mark[1])
	elif r.has("prompt") and a.book.can_resume(r,r.prompt):
		# Only the original question is repeatable. No stored command may buy,
		# resolve a quest, grant a reward or answer on the player's behalf.
		act(r.prompt)
	if previous:r.history=previous

func parley():
	var choices=[]
	if f.has("gear") and not f.has("truth"):choices.append(["给他听守夜残音","truth"])
	choices.append(["茶尽，出手","read:challenge"])
	if not f.has("asked_lamp"):choices.append(["桥上的灯，是你添的？","last"])
	if not f.has("asked_price"):choices.append(["为什么不把话说清楚？","moon"])
	choices.append(["我再去看看",""])
	say("玄一","你听出了两个人的脚步。还有什么想问的？" if f.has("truth") else "还想问什么？趁茶还没彻底凉透。",choices)
	a.portrait="cup"

func blocked(place:String)->bool:
	return not C.pending(place,f).is_empty()

func onward():
	if blocked(r.room):
		say("送信簿",C.goal(f,r.room)+"。")
		return
	if C.afterword(r):
		a.travel("hall",110)
		return
	if r.room=="hall" and not f.has("travel_day"):
		read("chimes")
		return
	var index=C.ROAD.find(r.room)
	if index<0 or index>=C.ROAD.size()-1:return
	if r.room=="grove":r.day=7
	a.travel(C.ROAD[index+1],109)

func departure(id:String):
	match id:
		"prev":a.travel("room",1140)
		"next":onward()
		"letter":
			if not f.has("turned"):read("turn")
			else:read("reverse")
		"reverse":
			f.turned=true
			read("reverse")
		"echo":
			if not f.has("ash"):
				f.ash=true
				f.echo=true
				if not r.bag.has("cinder"):give("cinder",1,"paper")
			say("沈归","还在。只有指节那么大。我记得他说……那角扇纸，别扔。")
			a.shot="sliver"
		"jade":say("沈归","窗缝是空的。那半枚玉还揣在我身上，这一回，凉透了。")
		"journal":
			if not f.has("turned") or not f.has("ash"):say("沈归","先把枕边的两样东西看清楚。")
			else:
				f.checked=true
				read("register")
		"host":read("again")
		"strong","cold":
			f.abacus=true
			f.tea_answer=id
			read(id)
		"boxer":read("vacant")
		"portrait":
			f.ribbon=true
			f.portrait_back=true
			read("remembered")
		"stove":say("阿蘅","给您留了焦边的。客官脸色不好……梦都是反的。吃糕，甜的压惊。")
		"dispatch":
			if not f.has("abacus") or not f.has("ribbon"):say("送信簿",C.goal(f,r.room)+"。")
			else:read("leave")
		"sent":
			f.sent=true
			f.afterword="done"
			a.book.remember()
			a.music.cue("paper")
			a.music.play("end")
			a.panel("summary")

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
	if id.begins_with("read:"):
		var ix=int(id.get_slice(":",2)) if id.count(":")==2 else 0
		read(id.get_slice(":",1),ix)
		return
	if C.afterword(r):return departure(id)
	if id.begins_with("brook:"):
		f.brook_time=id.get_slice(":",1)
		a.fade=.35
		a.music.place("path",f,m.loops)
		a.music.cue("rill")
		return
	if id=="ferry_tea":
		a.music.cue("pot")
		say("茶盏里的渡口","两盏茶，一凉一热。水中晃过几幅不同的天色。",[["天明","weather:day"],["日暮","weather:dusk"],["夜灯","weather:night"],["听雨","weather:rain"],["血月","weather:red"],["放下茶盏",""]])
		return
	if id.begins_with("weather:"):
		f.ferry_time=id.get_slice(":",1)
		a.fade=.33
		a.music.place("inn",f,m.loops)
		a.music.cue("secret")
		return
	if preload("byways.gd").act(a,id):return
	if id.begins_with("origin:"):id=id.get_slice(":",1)
	if id.begins_with("passage:") and f.has("seal"):
		var exit_room=id.get_slice(":",1)
		f.passage=true
		a.travel(exit_room,{"room":390,"path":204,"grove":205,"vault":789}[exit_room])
		a.toast("倒影相通 · "+C.ROOMS[exit_room],"secret")
		return
	if f.has("passage") and id in ["altar","painting"]:
		if id=="altar":r.hp=100
		say("倒影","镜中铜轮正缓缓转动。伸手，便可抵达地宫。",[["借倒影返回地宫","passage:vault"],["留下",""]])
		return
	if preload("echoes.gd").inspect(self,id):return
	if id.begins_with("fight:"):
		a.fight(id.get_slice(":",1))
		return
	if id.begins_with("buy:"):
		var item=id.get_slice(":",1)
		if r.coins<COST[item]:return say("阿蘅","铜钱不够？过桥去，浅滩有一眼不要钱的泉。")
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
		"prev":
			var index=C.ROAD.find(r.room)
			if index>0:a.travel(C.ROAD[index-1],1154)
		"next":onward()
		"outward":
			if not f.has("travel_day"):
				f.travel_day=true
				r.day=maxi(r.day,6)
				give("fish",2,"pot")
			a.travel("town",106)
		"bed","altar","well":
			r.hp=100
			a.feedback.reward(a,"")
			a.toast("静息片刻 · 气血已满","use")
		"jade":
			if f.has("jade"):say("沈归","半枚玉还在贴身的衣袋里。窗缝里空空的。")
			else:
				f.jade=true
				give("jade")
				read("jade")
		"host":
			if not f.has("host"):
				f.host=true
				read("abode")
			elif m.loops:say("常掌柜","客官您怎么知道，房钱是明日结的？")
			else:say("常掌柜","徐先生在这儿说了十年书，只收一枚旧铜钱。你听，他要拍醒木了。")
		"board":
			f.board=true
			read("storyteller")
		"portrait":
			f.portrait=true
			read("remembered" if m.thread else "picture")
		"stove":say("阿蘅","桂花糕！新出笼的桂花糕！秦爷那两碟，哪天少了一碟，他可是要跟我急的。")
		"boxer":
			if f.has("spar") and not f.has("gift") and r.bag.has("fish"):
				say("秦烈","小时候他一哭，我就带他去吃镇口的桂花糕。",[["把桂花糕递给他","gift"],["留着赶路",""]])
			elif f.has("spar"):say("秦烈","我弟弟贪玩，过些日子就回来。你走后山道上，留神那个穿白衣的。")
			elif f.has("met_qin"):say("秦烈","糕凉了得重新蒸，这身拳脚凉了可就麻烦了。",[["点到为止","fight:spar"],["再问问线索","read:qin_wait"],["待会儿再来",""]])
			else:
				f.met_qin=true
				read("qin")
		"qian":
			f.qian=true
			read("qian")
		"guest":wet_guest()
		"cache":found(id,"qi","铁匣里垫着半把干草。回气散的油纸上，还留着一枚铜指印。")
		"med":found(id,id,"常掌柜压了张小条，一人一份。伤好了记得回来报平安。")
		"trader":say("阿蘅","过桥了可没这口热茶喝。身上还有 %d 文。"%r.coins,[["金疮药 · 八文","buy:med"],["回气散 · 十文","buy:qi"],["桂花糕 · 四文","buy:fish"],["告辞",""]])
		"child":
			if f.has(id):say("阿满","你看，线在往天上飘，风却往地底下吹。")
			elif f.has("kite"):
				f.child=true
				r.coins+=15
				give("qi",1,"quest")
				a.feedback.reward(a,"")
				say("阿满","我的燕子！给你十五文和爹的回气散。寺里的石门通着地底下，我爹从那里出来过。")
			else:say("阿满","我的纸鸢让风刮到桥边了。翅膀断了一边。帮我拿回来，好么？")
		"kite":
			if f.has("kite"):return a.toast("只剩半截线" if f.has("child") else "纸鸢已收好 · 去找阿满")
			f.kite=true
			a.toast("已取纸鸢 · 回去找阿满" if not f.has("child") else "只剩半截线","pick")
		"sword":
			f.sword=true
			read("gu")
		"bridge":
			if not f.has("bridge"):a.music.cue("quest")
			f.bridge=true
			say("桥头黄纸","过桥者若听见第三声，切莫回头。\n纸边起了卷，底下那层浆糊却还是温的。")
		"brook":
			var prompt="流水向西，鱼却悬在半空。岸边的灵草能止血。再往前，影子会比人先到。"
			if f.get("brook_time")=="mistred":prompt="那个影子终于停了。它蹲在溪边，替一只小兽洗去爪上的血迹。"
			if f.get("brook_time")=="mistnight":prompt="一盏灯，两道影子。竹叶在风里翻了一面，露出一截烧焦的扇骨。"
			if f.get("brook_time")=="fog":prompt="石桥从雾里露出来。桥上有口小箱子，跳上去就够得着。"
			say("泉碑 · 水中时辰",prompt,[["沿溪走",""],["看雾","brook:fog"],["听夜泉","brook:mistnight"],["照血月","brook:mistred"],["看日光","brook:clear"]])
		"herb":found(id,id,"根须沾着白毛。山里的小兽曾试着咬断它。")
		"page1","page2":found(id,"page","两张残页合读，可在行囊中参悟武学。另一页在"+("寺前经箱。" if id=="page1" else "竹径山上的水帘洞。"))
		"shade":
			if f.has(id):say("竹影","影子朝林子作了一揖。还在等谁呢？")
			else:read("debt")
		"tracks":
			if not f.has("shade"):return act("shade")
			if not f.has("tracks"):a.music.cue("quest")
			f.tracks=true
			say("沈归","白毛，粗布条……有只伤了后腿的狐狸。铃声往那片浅滩去了。")
		"fox":
			if f.has("help"):say("阿霜","白狐用耳朵蹭蹭你的手，后腿终于敢沾地了。")
			elif not f.has("bandage"):read("fox")
			elif r.bag.has("herb"):say("沈归","伤口合上了，还有一缕黑气压在里面。",[["敷上灵草","treat"],["过一会儿",""]])
			else:say("沈归","布条缠稳了。要拔尽黑气，还得找一株竹径上的灵草。")
		"wrap":
			f.bandage=true
			say("玄铃","……谢谢。你那金疮药止住了血。要是还能找到灵草，它就敢下地了。")
			a.shot="tend"
		"treat":
			if f.has("help") or not r.bag.has("herb"):return
			give("herb",-1)
			f.bandage=true
			f.help=true
			a.feedback.reward(a,"")
			read("mended")
		"girl":
			if f.has("ink"):
				say("砚秋","你替我护住了那半张画。瞧，桥上那个小人会挥手了。寺里那三双手，越常摸的越亮。")
			elif f.has("scrap"):
				say("砚秋","快，把纸放进水里！画上那位客人等了三年，水一干，他就又得从那座桥上掉下去。",[["放进溪里","ink"],["再想想",""]])
			else:say("砚秋","别踩水里的月亮！我才把它补好。寺里三尊像，最暗的留到最后。客栈那个浑身湿透的人，他还好吗？")
		"bell":
			if not f.has("bandage"):
				say("玄铃","阿霜刚才还肯伸腿给你。快！趁它没改主意。")
			elif f.has("bell") and f.has("fox"):say("玄铃","你等我叫啊。你在人堆里走丢了，我也肯天天叫你的名字。")
			else:
				say("玄铃","写什么？送信簿？你走过的地方，还都得记一遍？",[["问去古寺的路","pass"],["切磋御灵术","fight:fox"],["先走一步",""]])
		"pass":read("uphill")
		"signed":
			if not f.has("bell"):a.feedback.reward(a,"quest")
			f.bell=true
			f.roll=true
		"monk":say("守寺人","左边那尊掌心都叫人磨亮了。你拿火照一照。最暗的，留到最后。")
		"scroll":
			if not f.has("scroll"):
				f.scroll=true
				give("scroll",1,"paper")
			say("无名残碑","一像掩耳，不听钟声。一像覆目，不见月明。一像缄口，不告姓名。\n三印皆按，是门自开。左像掌心最亮，正中最暗。")
		"wind","water","chime":
			if f.has("seal"):return a.toast("石门已开 · 顺台阶入地宫")
			if not f.has("scroll"):return say("石像","掌心的磨痕深浅不一。先看左边那块碑。")
			if r.sequence.size()>=3 or id!=C.SEALS[r.sequence.size()]:
				r.sequence=[]
				f.mistakes=f.get("mistakes",0)+1
				return a.toast("石像归寂 · 重看掌心明暗","close")
			var timbre={"wind":"gust","chime":"bronze","water":"rill"}[id]
			r.sequence.append(id)
			if r.sequence.size()==3:
				f.seal=true
				a.lock_times.seal=a.t
				a.music.cue("hinge")
				a.toast("石阶沉入地底 · 地宫已开",timbre)
			else:a.toast("石座轻转  %d / 3"%r.sequence.size(),timbre)
		"vault":
			if f.has("seal"):a.travel("vault",115)
			else:say("石门",C.goal(f,"temple")+"。")
		"statue":say("残像","旧壁画里一道剑影垂着手。沈归动一动，它也动一动。")
		"guard":
			if f.has(id):say("壁画","剑影归了位。仔细看，他守的是一条通往地底的台阶。")
			else:say("壁中剑影","墙上的剑锋轻轻敲向青砖。空出的半边像在邀你试剑。",[["切磋 · 防备远剑","fight:guard"],["先找无舌钟",""]])
		"key":
			if not f.has("key"):
				f.key=true
				give("key",1,"paper")
			read("bronze")
		"record":say("铜壁残文","天裂之后，七日为一劫。死者归来，生者遗忘。唯有见月之人，不得安眠。")
		"trial":
			if f.has(id):say("铜甲铭牌","兵俑安静地退回了壁龛。胸口的那盏蓝火，还在等下一次脚步声。")
			else:say("铜甲兵俑","一排铜甲低着头。只有这一具将拳头递到你面前。",[["应下试拳","fight:trial"],["贴墙绕过",""]])
		"gear":
			if not f.has("jade"):return say("守夜","铜盘映出东厢的窗棂。油纸包还在。",[["借镜回东厢","passage:room"],["留下",""]])
			if not f.has("watchman"):
				read("keeper")
				return
			if not f.has("help"):return say("守夜","残音尚缺一缕灵息。倒影里，阿霜的伤口还浮着一丝黑。",[["折回竹径采药","passage:path"],["直往浅滩","passage:grove"],["去庭院",""]])
			if not f.has("gear"):
				f.gear=true
				a.feedback.reward(a,"secret")
				give("memory",1,"waken")
			say("守夜","铜壁里叠着两道脚步声。你若想知道是谁在等，带到庭院去。")
		"unlock":
			f.watchman=true
			if f.has("help"):
				say("守夜","你身上有白狐的气息。残音可取。",[["取出铜壁里的声音","gear"],["先往庭院",""]])
			else:
				a.toast("庭院已开 · 再碰铜像可循倒影回浅滩","quest")
		"scar":say("石栏","老梅花瓣落在茶水里。前面的人背对院门，像是算准了来客的时辰。")
		"fan":
			if not f.has("meeting"):
				f.meeting=true
				read("first_tea")
			else:parley()
		"scrap":
			a.music.cue("pick")
			f.scrap=true
			say("湿衣客","拿稳。纸里那人每过一座桥，就会少一笔。替我问问浅滩画画的姑娘，这算不算死？")
		"ink":
			if f.has("ink"):return
			f.ink=true
			a.feedback.reward(a,"")
			give("med",1,"quest")
			say("砚秋","再添一笔……瞧，能走了！药给你。回客栈替我看看，他那身衣裳干了没？")
			a.shot="paperbridge"
			a.music.cue("wetbrush")
		"gift":
			if f.has("gift") or not r.bag.has("fish"):return
			give("fish",-1)
			f.gift=true
			a.feedback.reward(a,"")
			give("qi",1,"quest")
			say("秦烈","他最爱这口。你吃我这份，别碰对面那只碟子。这包药，留给你。")
		"last":
			f.asked_lamp=true
			read("fan_light")
		"moon":
			f.asked_price=true
			read("fan_cost")
		"truth":
			if not f.has("gear"):return parley()
			a.feedback.reward(a,"secret")
			f.truth=true
			read("listen")
		"parley":parley()
		_:push_error("Unknown story action "+id)

func wet_guest():
	if f.has("ink"):
		say("桥上人","掌柜拿了件干衣给我。真奇怪，过去三年我一直以为，雨是从我身上落下来的。")
	elif f.has("scrap"):
		say("湿衣客","浅滩那头有个姑娘在画画。顺水找，别把纸弄干了。")
	else:
		say("湿衣客","我在桥下捞到半张画。画里的姑娘冲我摆手，叫我别把它晒干。你说，她怕的是什么？",[["让我带去浅滩","scrap"],["我还赶路",""]])
