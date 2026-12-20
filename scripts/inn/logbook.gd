extends RefCounted
## A leaf is a view of facts already learned. Opening or paging the book must
## never grant a quest, activate a line or add a future scene to the history.
const SOOT=Color("382322")
const VERMILION=Color("902b23")
const HANDLES=["logbook","letter","jade","key","scroll","memory","cinder","thread"]

static func leaves(r:Dictionary)->Array:
	var f:Dictionary=r.flags
	var bag:Dictionary=r.bag
	# Key, drawing, title, place, notes, pencil comment.
	var pages=[["logbook",15,"江湖信使","沈归　自记",[
		"出门有三不忘。","信不沾水，钱不赊账，","路上遇见的人，","名字要记全。"],"欠我脚钱的尤其要记。"]]
	if bag.has("letter"):
		var reverse=f.has("turned") or (bag.has("thread") and not f.has("afterword"))
		pages.append(["letter",0,"七日后的信","武陵镇　东厢",[
			"寄信人，沈归。","收信人，还是沈归。","若见持扇人，","请替我还玉。"],"别再杀他了。" if reverse else "七日后，他在哪儿落的笔？"])
	if bag.has("jade"):
		pages.append(["jade",1,"半枚白玉","无名客栈",[
			"两指宽的窗缝，","一层一层的油纸。","断口磨得光溜溜，","想来常有人摸它。"],"下回，还一块完整的。" if f.has("meeting") else "握着暖和，怎么舍得藏？"])
	if f.has("met_qin"):
		pages.append(["seats",2,"两副碗筷","无名客栈　大堂",[
			"秦烈，拳头硬。","爱吃桂花糕的是他弟弟。","那只没人动过的碟子，","他拿袖子擦了三回。"],"右边得空出一拳的地方。" if f.has("spar") else "下回带两份。"])
	if f.has("qian"):
		pages.append(["wick",3,"留一盏灯","武陵镇　西桥",[
			"钱伯看了三十年桥。","说昨晚有个白衣人，","替他添满了灯油。","我问他人往哪儿走。"],"他往西去了。"])
	if f.has("child"):
		pages.append(["kite",4,"归燕","西桥　阿满",[
			"纸鸢还给了阿满。","他攥着线，头也不抬，","眼睛一直往寺里看。"],"原来在等信的还有他。"])
	if f.has("shade"):
		pages.append(["steps",5,"借路","听泉竹径",[
			"我停，它走。","我一回头，它也回头。","临散时，竟朝林子里","规规矩矩作了个揖。"],"要是捎句话，该送给谁？"])
	if f.has("bandage"):
		pages.append(["fox",6,"阿霜","灵狐浅滩",[
			"白狐，叫阿霜。","给它缠布条的时候，","它的爪子搭在我膝上，","没舍得往下按。"],"它肯用那只脚踩水了。" if f.has("help") else "回竹林找止血灵草。"])
	if f.has("roll"):
		pages.append(["bell",7,"铃伢子","第六日　竹林",[
			"遇玄铃，白狐阿霜。","问他，阿霜丢了怎么办？","他说天天叫你的名字，","叫到你回来为止。"],"这孩子嗓门倒是够大。"])
	if bag.has("key"):
		pages.append(["key",8,"无舌钟","第七日　古寺",[
			"无钟舌，也无撞木。","里面一层经年的灰，","指头抹开，底下有字。"],"七日一劫。"])
	if bag.has("scroll"):
		pages.append(["scroll",9,"三尊旧像","古寺　三像庭",[
			"左边掩耳，中间缄口，","右边遮眼。","摸得最多的那只手，","掌心亮得照得见人。"],"我依次碰了左、右、中。" if f.has("seal") else "从最亮的摸到最暗的。"])
	if f.has("watchman") or bag.has("memory"):
		pages.append(["memory",10,"守夜","第七日　地宫",[
			"镇界一号。","嫌这名字拗口，","叫它守夜，居然应了。","它管我叫授权者。"],"铜壁里藏了两道脚步。" if f.has("gear") else "究竟是谁准我进来的？"])
	if f.has("meeting"):
		pages.append(["tea",11,"温过三回","血月庭院",[
			"持扇人，名玄一。","问他叫什么，他笑了。","可我说要还玉的时候，","他一句话也没说。"],"每走三步，他就停下等我。" if f.has("truth") else "他说，等我想起来再还。"])
	if f.has("checked"):
		pages.append(["fan",12,"赤金折扇","第七日　庭院",[
			"白衣，使赤金折扇。","他按住了我的手。","……已死于我手。"],"下一次，问清楚。"])
	if bag.has("cinder"):
		pages.append(["cinder",13,"一角扇纸","再醒　东厢",[
			"指节大的一片。","轻轻一碰，赤金粉就","掉在我手心里。","我把它夹进了簿子。"],"你嘱咐过的，我没扔。"])
	if bag.has("thread"):
		pages.append(["thread",14,"枕边红绳","再醒　左腕",[
			"一绕，一穿，一抽。","他替我系上的时候，","我没看懂。","手指居然全记住了。"],"这一回，咱俩把话问清楚。"])
	return pages

static func paint(v):
	var c=v.c
	var page=c.leaves[c.leaf]
	var step=page[1]
	var art=v.cel("bluebook")
	c.draw_texture_rect(art,Rect2(-76,-54,792,445.5),false)
	v.plaque(1,251,9,138,29)
	v.ink(251,29,"送信簿",18,v.PAPER,138,1)
	v.plaque(0,518,8,110,28)
	v.close()
	# The paper leaves have their own breathing room on either side of the binding.
	var icon=c.world.dress.sheet("sketches")
	var src=Rect2(step%4*192,step/4*192,192,192)
	var u=smoothstep(.0,.18,c.elapsed)
	c.draw_texture_rect_region(icon,Rect2(112,80,164,164),src,Color(1.,1.,1.,u))
	v.ink(83,77,page[2],23,VERMILION,222,1)
	v.txt(82,266,page[3],12,SOOT,224,1)
	var text:Array=page[4]
	for i in text.size():
		v.txt(350,104+28*i,text[i],14,SOOT)
	v.ink(350,244,page[5],14,VERMILION)
	var n=c.leaves.size()
	for i in 2:
		var x=103+i*309
		v.plaque(1,x,312,124,29)
		v.txt(x,331,"上页　←" if not i else "→　下页",12,v.PAPER,124,1)
		c.boxes.append([Rect2(x,305,124,43),-5,-1 if i==0 else 1])
	v.plaque(0,250,312,140,29)
	v.txt(250,331,"%d   /   %d"%[c.leaf+1,n],12,v.GOLD,140,1)
