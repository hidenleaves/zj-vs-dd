extends RefCounted
## Acquired items keep their insertion order, including imported checkpoints.
## The three extra drawings (coins, a kite and the satchel) aren't rewards.
const C=preload("chapter.gd")
const Book=preload("logbook.gd")
const TILES=4
const ICON={med=0,qi=1,herb=2,jade=3,page=4,key=5,letter=6,scroll=7,memory=8,fish=9,thread=10,cinder=11,logbook=12}

static func action(r:Dictionary,id:String)->String:
	if id in Book.HANDLES:return "翻看送信簿"
	match id:
		"herb":return "前往灵狐浅滩"
		"page":return "合读拳谱" if r.bag.page>=2 else "还缺一页"
		"med","fish":return "气血已满" if r.hp>=100 else "疗伤"
		"qi":return "药力尚在" if r.charge else "下场蓄气"
	return "查看"

static func description(r:Dictionary,id:String)->String:
	match id:
		"page":
			if r.bag.page<2 and r.flags.has("page1") and not r.flags.has("page2"):return "瀑帘后寻来的武学。\n去三像庭找经箱。"
			if r.bag.page<2 and r.flags.has("page2") and not r.flags.has("page1"):return "经箱里寻来的武学。\n去竹径桥头找瀑帘。"
		"letter":
			if r.flags.has("turned"):return "背后多了几个字。\n别再杀他了。"
			return "武陵镇无名客栈，沈归收。\n若见持扇人，请替我还玉。"
		"jade":return "断口都磨圆了。\n玉上那半个字是什么？"
		"scroll":return "看三尊像掌心的磨痕。\n最亮的那只先按。"
		"herb":return "根上沾着白毛。\n带回浅滩能给阿霜拔毒。"
		"cinder":return "烧焦的一角扇纸，\n还沾着几粒赤金粉。"
		"fish":return "阿蘅给的，挑了焦边。\n回十五点气血。"
		"med":return "瓶口还封着红布。\n回三十五点气血。"
		"qi":return "临战前服下。\n下一战起手多三十气。"
	return C.ITEMS[id][1].replace("。","。\n").strip_edges()

static func icon(v,index:int,x:float,y:float,w:float):
	var atlas=v.c.world.dress.sheet("provisions")
	var src=Rect2(index%4*160,index/4*160,160,160)
	v.c.draw_texture_rect_region(atlas,Rect2(roundf(x-w*.5),roundf(y-w*.5),w,w),src)

static func paint(v):
	var c=v.c
	var r=c.r
	var items=c.entries()
	var ink=Book.SOOT
	var red=Book.VERMILION
	c.draw_texture_rect(v.cel("satchel"),v.FULL,false)
	v.plaque(1,147,5,142,28)
	v.ink(147,25,"行囊",18,v.PAPER,142,1)
	v.plaque(0,513,4,112,28)
	v.txt(513,23,"收起   B",11,v.GOLD,112,1)
	c.boxes.append([Rect2(512,2,114,32),-1])
	v.plaque(0,36,322,368,29)
	icon(v,13,78,337,22)
	v.txt(93,341,"%d 文"%r.coins,11,v.GOLD)
	v.txt(155,341,"气血　%d / 100　　　下场蓄气　+%d"%[r.hp,r.charge],11,v.JADE)
	if not items:
		icon(v,15,219,162,105)
		v.txt(116,246,"行囊空空",15,v.GOLD,207,1)
		return
	var chosen=items[c.index]
	if items.size()<=8:
		var patina=Color(.82,.75,.64,.19)
		var watermark=c.world.dress.sheet("provisions")
		c.draw_texture_rect_region(watermark,Rect2(180,196,80,80),Rect2(480,480,160,160),patina)
	for i in items.size():
		var key=items[i]
		var x=91+i%4*86
		var y=78+i/4*61
		var on=i==c.index
		c.boxes.append([Rect2(x-42,y-21,84,61),i])
		icon(v,ICON[key],x,y,43 if on else 37)
		if on:v.plaque(3,x-45,y+20,90,22)
		v.txt(x-43,y+35,C.ITEMS[key][0],11,ink if on else v.PAPER,86,1)
		if r.bag[key]>1:v.txt(x+21,y+17,"×%d"%r.bag[key],10,v.GOLD)
	icon(v,ICON[chosen],515,144,108)
	v.ink(435,78,C.ITEMS[chosen][0],19,red,160,1)
	var y=222
	for part in description(r,chosen).split("\n"):
		for p in range(0,part.length(),12):
			v.txt(435,y,part.substr(p,12),12,ink,160,1)
			y+=18
	v.plaque(2,442,267,146,28)
	var prompt=action(r,chosen)
	if prompt in ["翻看送信簿","合读拳谱","疗伤","下场蓄气"]:prompt+="　E"
	v.txt(442,286,prompt,12,v.PAPER,146,1)
	c.boxes.append([Rect2(440,264,150,36),c.index])
