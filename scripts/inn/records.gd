extends RefCounted
## Both entries and transcripts are read-only. A route can focus the map
## but may not unlock it, travel, or alter a dialogue's selected answer.
const C=preload("chapter.gd")
const B=preload("byways.gd")
const Map=preload("gazetteer.gd")
const HISTORY_LINES=9
const COLUMNS=35

static func lines(history:Array)->Array:
	var rows=[]
	for entry in history:
		var cut=entry.find("　")
		var speaker=entry.left(cut) if cut in range(1,10) else ""
		var body=entry.substr(cut+1) if speaker else entry
		var pos=0
		while pos<body.length():
			var size=mini(COLUMNS,body.length()-pos)
			if pos+size<body.length() and body[pos+size] in "。！？：，、」』…":size-=1
			rows.append([speaker,body.substr(pos,size),speaker=="沈归",not pos])
			pos+=size
	return rows

static func transcript(v):
	var c=v.c
	c.draw_texture_rect(v.cel("correspondence"),v.FULL,false)
	v.ink(74,64,"前尘",22,v.GOLD)
	v.plaque(0,505,6,112,27)
	v.txt(505,24,"返回  Esc",11,v.GOLD,112,1)
	c.boxes.append([Rect2(504,4,116,32),-1])
	var rows=c.history_lines()
	var pages=maxi(1,ceili(float(rows.size())/HISTORY_LINES))
	var end=rows.size()-c.history_page*HISTORY_LINES
	rows=rows.slice(maxi(0,end-HISTORY_LINES),end)
	v.txt(170,61,"只记最近四十句",11,v.PAPER)
	v.txt(346,61,"↑  往前       %d / %d       往后  ↓"%[pages-c.history_page,pages],12,v.JADE)
	c.boxes.append([Rect2(337,38,75,35),-4,1])
	c.boxes.append([Rect2(457,38,76,35),-4,-1])
	if not rows:v.center(178,"尚无记录")
	for i in rows.size():
		var row=rows[i]
		var y=92+i*24
		if i==0 or row[3]:v.txt(47,y,row[0],10 if row[0].length()>6 else 12,v.JADE if row[2] else v.GOLD,96,2)
		v.txt(157,y,row[1],12,v.PAPER)
	v.txt(94,314,"按 H 回到对话",11,v.GOLD,452,1)

static func tasks(v):
	var c=v.c
	var r=c.r
	var items=c.entries()
	var chosen=items[c.index]
	var site=chosen[3]
	var seen=site in r.seen
	c.draw_texture_rect(v.cel("cartouche"),v.FULL,false)
	v.plaque(0,150,4,156,28)
	v.ink(150,24,"行记",18,v.PAPER,156,1)
	v.plaque(0,519,3,108,28)
	v.txt(519,22,"收起   N",11,v.GOLD,108,1)
	c.boxes.append([Rect2(519,3,108,32),-1])
	var day="再醒" if C.afterword(r) else "第七日" if r.day==7 else "第六日"
	v.txt(71,57,day+"　 · 　"+B.label(r),14,Map.INK)
	if items.size()<=4:
		var pen=c.world.dress.sheet("sketches")
		var motif=14 if C.afterword(r) else 15
		c.draw_texture_rect_region(pen,Rect2(286,213,93,93),Rect2(motif%4*192,motif/4*192,192,192),Color(1.,.93,.8,.35))
	var pitch=mini(35,238/items.size())
	for i in items.size():
		var y=85+i*pitch
		var entry=items[i]
		var selected=i==c.index
		if selected:v.plaque(2,55,y-17,353,24)
		var colour=v.PAPER if selected else Map.INK
		v.txt(77,y,entry[0],11,v.GOLD if selected else Map.CINNABAR)
		v.txt(124,y,entry[1],12,colour)
		v.txt(193,y,entry[2],11,colour)
		c.boxes.append([Rect2(60,y-15,335,pitch),i])
	var id=Map.GRID.find(site)
	var src=Rect2(id%3*224,id/3*160,224,160)
	v.txt(434,63,chosen[1],16,v.GOLD,179,1)
	c.draw_texture_rect_region(c.world.dress.sheet("gazetteer" if seen else "cloudpass"),Rect2(453,73,140,100),src)
	v.txt(433,193,C.ROOMS[site] if seen else "前路未至",13,v.JADE,181,1)
	var note=chosen[4]
	var breaks=1 if note.length()<=13 else 2
	var wrap=note.length() if breaks==1 else ceili(note.length()*.5)
	for sign in ["，","。","？"]:
		var split=note.find(sign)+1
		if 0<split and split<=13 and note.length()-split<=13 and breaks==2:
			wrap=split
			break
	for i in breaks:
		v.txt(433,221+i*19,note.left(wrap) if not i else note.substr(wrap),12,v.PAPER,181,1)
	v.plaque(1,450,267,147,28)
	v.txt(450,286,"看舆图    E",12,v.PAPER,147,1)
	c.boxes.append([Rect2(450,267,147,28),c.index])
	v.plaque(1,74,323,323,28)
	v.txt(74,342,"↑ ↓  翻看　 · 　回车查路　 · 　Esc 返回",11,v.PAPER,323,1)
