extends RefCounted
## The ink drawings follow the atlas order in Arts.ALL. The left page puts
## the current run's choices first without reordering or mutating that run.
const Arts=preload("arts.gd")
const Book=preload("logbook.gd")
const COLUMNS=3
const PAIRS=[
	["iron","counter","卸去退势，借这一挡攒气。"],
	["bloom","fist","贴身连到第三式，补血又回气。"],
	["breath","pierce","抢先攒满气，放完大招再起手。"],
	["sky","surge","空中追两次，落地冲开。"],
	["blade","well","等气回上来，再找空当出重手。"],
	["spring","ember","险时留命，取胜后再养伤。"],
	["surge","fist","冲进身前，趁空当打满三式。"],
	["iron","fist","脚下站稳，转守为攻。"],
	["counter","pierce","精确一挡，为下一次大招借力。"],
	["well","pierce","大招收势，边周旋边攒气。"],
	["blade","surge","冲近再出招，别让重手落空。"],
	["spring","bloom","交手时靠连拳，歇脚时再养伤。"],
	["sky","iron","空中两击落地，留神守住反击。"],
	["breath","counter","开局攒气，等对方先出手。"],
	["pierce","ember","危急时攒满气，大招找准再放。"],
]
const NOTES={
	breath="出门先把气攒在腹里。",
	spring="撑到收拳，才有工夫养伤。",
	surge="冲到身后，别停在拳头底下。",
	fist="前两拳搭桥，第三拳讨利息。",
	sky="头一脚踢实了，再补一脚。",
	pierce="大招若打空了，可没得找零。",
	counter="等拳到眼前，再借他的力。",
	bloom="第一拳不算，得接得上。",
	well="绕他两步，先把气喘匀。",
	iron="要紧的是临到跟前这一挡。",
	ember="一口气都没留，就点不着了。",
	blade="出手前看准他收招的空当。",
}

static func keys(r:Dictionary)->Array:
	var list=[]
	for key in r.arts+Arts.ALL.keys():
		if key in Arts.ALL and key not in list:list.append(key)
	return list

static func hint(known:Array,key:String,learned_only:=false)->Array:
	var first=[]
	for pair in PAIRS:
		var other=pair[1] if key==pair[0] else pair[0] if key==pair[1] else ""
		if not other:continue
		if other in known:return [other,pair[2]]
		if not first and not learned_only:first=[other,pair[2]]
	return first

static func paint(v):
	var c=v.c
	var ink=Book.SOOT
	var red=Book.VERMILION
	var list=c.entries()
	var chosen=list[c.index]
	var known=c.r.arts
	var keys_in_sheet=Arts.ALL.keys()
	var active=Arts.ALL[chosen]
	var idx=keys_in_sheet.find(chosen)
	c.draw_texture_rect(v.cel("bluebook"),Rect2(-76,-54,792,445.5),false)
	v.plaque(1,248,9,144,29)
	v.ink(248,29,"行路拳谱",18,v.PAPER,144,1)
	v.plaque(0,518,8,110,28)
	v.close()
	for i in list.size():
		var x=84+i%COLUMNS*72
		var y=58+i/COLUMNS*56
		var learned=list[i] in known
		var on=i==c.index
		var color=Color.WHITE if learned or on else Color(.76,.64,.57,.61)
		c.boxes.append([Rect2(x,y-2,72,56),i])
		if on:v.plaque(2,x-3,y+32,78,24)
		c.world.dress.stamp(c,"arts",keys_in_sheet.find(list[i]),Vector2(x+36,y+34),34 if on else 29,color)
		v.txt(x,y+48,Arts.ALL[list[i]].name,11,v.PAPER if on else red if learned else ink,72,1)
		if learned:v.txt(x+54,y+19,"悟",10,red)
	var src=Rect2(idx%4*192,idx/4*192,192,192)
	var sheet=c.world.dress.sheet("persimmon")
	c.draw_texture_rect_region(sheet,Rect2(377,87,136,136),src)
	if chosen=="breath":
		# This rare character is present only in the full text face.
		v.txt(342,76,active.name,20,red,206,1)
	else:v.ink(342,77,active.name,23,red,206,1)
	v.txt(342,238,active.rare+"　·　"+("已领悟" if chosen in known else "未领悟"),11,red,206,1)
	var size=11 if active.desc.length()>17 else 12
	v.txt(338,257,active.desc,size,ink,214,1)
	v.txt(338,277,NOTES[chosen],11,red,214,1)
	var pair=hint(known,chosen)
	var other=pair[0]
	v.plaque(0,43,311,144,29)
	v.txt(43,331,"已悟  %d / 12"%known.size(),12,v.GOLD,144,1)
	v.plaque(1,188,311,415,30)
	v.txt(188,331,("同练" if other in known else "可配")+"「"+Arts.ALL[other].name+"」　"+pair[1],12,v.PAPER,415,1)
