extends RefCounted
## Northbound route folds back through the middle row. Indexing is spatial
## for keys and hit targets. Story order and the save keys stay in Chapter.
const C=preload("chapter.gd")
const B=preload("byways.gd")
const INK=Color("43281d")
const CINNABAR=Color("922f1d")
const GRID=["room","hall","town","shrine","grove","path","temple","vault","roof"]
const TILES=3
const DETOURS={
	hall=[
		["kitchen","桂花院","柜台与楼梯之间","蒸笼里还有热气。"],
		["gallery","临河廊","秦爷左边上楼","楼上的糕留给谁？"],
		["eaves","望月脊","临河廊尽头","楼上也有风铃响。"],
		["inn","渡头","过药柜再往右","对岸有一盏夜灯。"]
	],
	path=[
		["pass","听泉桥","竹影右边登桥","水声从高处来。"],
		["cave","水帘洞","过桥，穿过瀑帘","站在桥头听听看。"]
	],
	temple=[["library","经阁","守寺人与残碑之间","经卷怕是沾了香灰。"]],
	vault=[["engine","天枢","铜像右侧下行","铜像后面有响动。"]],
	roof=[["altar_roof","祭楼","从梅树往前走","梅树旁有条小路。"]]
}

static func visited(f:Dictionary,key:String)->bool:
	if f.has("seen_"+key):return true
	# Older editions recorded the chests and the nested rooms only.
	match key:
		"gallery":return f.has("seen_eaves") or f.has("tea") or f.has("ledger") or f.get("upper_room")=="hall"
		"pass":return f.has("shrine_lamp") or f.has("bamboo_box") or f.has("high_path") or visited(f,"cave")
		"cave":return f.has("page1") or f.get("upper_room")=="path"
	return false

static func routes(r:Dictionary,k:String)->Array:
	var steps=[]
	if k not in r.seen:return steps
	if C.afterword(r):
		if k=="room":return [["再醒","从东厢右侧下楼。"]]
		if k=="hall":return [["门前","往右，去送这封信。"]]
		return [["旧游","只记在昨日的簿子里。"]]
	for row in DETOURS.get(k,[]):
		if visited(r.flags,row[0]):steps.append([row[1],row[2]])
		elif row[0]!="cave" or visited(r.flags,"pass"):steps.append(["寻迹",row[3]])
	return steps

static func stops(r:Dictionary,k:String)->Array:
	var f:Dictionary=r.flags
	match k:
		"room":return [["歇脚","枕边可歇息。"],["倒影","墙上小镜通往地宫。"] if f.has("passage") else ["小镜","窗边的镜子照着谁？"]]
		"town":return [["茶摊","过桥前补些干粮。"],["阿满","桥上放飞了纸鸢。"] if f.has("child") else ["纸鸢","有个孩子一直在等。"]]
		"grove":
			var spots=[["灵泉","在最右边歇脚。"],["阿霜","它的伤已经好了。"] if f.has("help") else ["白狐","竹径有止血灵草。"]]
			if f.has("passage"):spots.append(["倒影","可从灵泉返回地宫。"])
			return spots
		"shrine":return [["供灯","钟右边可以歇脚。"],["剑影","已与剑影交过手。"] if f.has("guard") else ["壁画","墙上好像有剑光。"]]
	return []

static func origin(i:int)->Vector2:
	return Vector2(106+(i%3)*123,77+(i/3)*96)

static func draw_path(v):
	# A trail of vermilion salt marks. Place the turn outside the captions.
	for i in range(1,C.ROAD.size()):
		var a=origin(GRID.find(C.ROAD[i-1]))
		var b=origin(GRID.find(C.ROAD[i]))
		var walked=C.ROAD[i] in v.r.seen
		var color=CINNABAR if walked else Color(INK,.34)
		if a.y==b.y:
			var dir=signf(b.x-a.x)
			for n in 5:
				v.c.draw_circle(a+Vector2((48+n*6)*dir,3.-sin(n*PI/4.)*2.),1.55 if n==4 else 1.15,color)
		else:
			var side=1 if a.x>240 else -1
			for n in 14:
				var u=n/13.
				var pos=a+Vector2(side*(46.+9.*sin(u*PI)),10.+u*78.)
				v.c.draw_circle(pos,1.2,color)

static func paint(v):
	var c=v.c
	var r=c.r
	var focus=GRID[c.index]
	var visited_here=focus in r.seen
	c.draw_texture_rect(v.cel("cartouche"),v.FULL,false)
	v.plaque(0,150,4,156,28)
	v.ink(150,24,"山水志",18,v.PAPER,156,1)
	v.plaque(0,519,3,108,28)
	v.txt(519,22,"回行记  M" if c.task_focus>=0 else "收起   M",11,v.GOLD,108,1)
	c.boxes.append([Rect2(519,3,108,32),-1])
	draw_path(v)
	for i in GRID.size():
		var key=GRID[i]
		var known=key in r.seen
		var here=key==r.room
		var on=i==c.index
		var pt=origin(i)
		var src=Rect2(i%3*224,i/3*160,224,160)
		var dim=Vector2(94,67) if on else Vector2(86,62)
		var area=Rect2(pt+Vector2(-dim.x/2.,25.-dim.y),dim)
		var art=c.world.dress.sheet("gazetteer" if known else "cloudpass")
		c.draw_texture_rect_region(art,area,src,Color.WHITE if known else Color(1.,1.,1.,.55))
		c.boxes.append([Rect2(pt.x-57,pt.y-42,114,90),i])
		if on:v.plaque(2,pt.x-57,pt.y+25,114,24)
		var label=C.ROOMS[key] if known else "未至"
		v.txt(pt.x-55,pt.y+41,label,11,v.PAPER if on else CINNABAR if here else INK,110,1)
		if here:c.world.dress.stamp(c,"tokens",5,pt+Vector2(-36,-11+sin(c.t*3.)*1.3),25)
	var old=C.afterword(r) and focus not in C.AFTER
	v.txt(435,56,"旧游" if old else "足下" if focus==r.room else "到过" if visited_here else "未至",11,v.JADE,178,1)
	if visited_here:
		v.txt(431,79,C.ROOMS[focus],15,v.PAPER,186,1)
		c.draw_texture_rect(v.plate(focus),Rect2(448,89,152,63),false)
		var clues=routes(r,focus)
		if not clues:clues=stops(r,focus)
		var y=177
		for pair in clues:
			v.txt(438,y,pair[0],11,v.GOLD)
			v.txt(479,y,pair[1],11,v.PAPER)
			y+=22
		if not old:
			var task=C.pending(focus,r.flags)
			v.txt(435,278,task[3] if task else "此地已访",12,v.JADE,178,1)
		else:v.txt(435,278,"往事不可追",12,v.JADE,178,1)
	else:
		c.world.dress.stamp(c,"tokens",1,Vector2(524,169),79)
		v.txt(430,210,"我这张图，走到哪儿，",12,v.PAPER,188,1)
		v.txt(430,233,"就画到哪儿。",12,v.PAPER,188,1)
	v.txt(435,307,"红绳记所在  ·  方向键翻看",11,v.GOLD,178,1)
	v.plaque(1,53,323,351,28)
	v.txt(53,342,"身在　"+B.label(r)+"　·　"+C.goal(r.flags,r.room),11,v.PAPER,351,1)
