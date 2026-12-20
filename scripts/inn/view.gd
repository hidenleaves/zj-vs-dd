extends RefCounted
const Reel=preload("reel.gd")
const Signs=preload("scroll_fx.gd")
const E=preload("echoes.gd")
const C=preload("chapter.gd")
const A=preload("arts.gd")
const S=preload("story.gd")
const FONT=preload("res://assets/fonts/NotoSansSC-VF.ttf")
const PAPER=Color("fff2d3")
const GOLD=Color("ffcf83")
const JADE=Color("87efe1")
const RED=Color("f05b54")
const INK=Color("111724")
const NIGHT=Color("0c1424f4")
const FULL=Rect2(0,0,640,360)
var c
var r
var cast=preload("cast.gd").new()
var font=FontVariation.new()
var brush:Font
func _init():
	font.base_font=FONT
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):580}
	font.variation_embolden=.3

func rect(x,y,w,h,col):
	c.draw_rect(Rect2(x,y,w,h),col)
func txt(x,y,s,size=12,col=PAPER,w=-1,align=0):
	c.draw_string(font,Vector2(x,y),str(s),align,w,size,col)
func ink(x,y,s,size,col=PAPER,w=-1,align=0):
	if not brush:brush=load("res://assets/inn/letters/FushengBrush.ttf")
	c.draw_string(brush,Vector2(x,y),s,align,w,size,col)
func center(y,s,size=12,col=PAPER):
	txt(0,y,s,size,col,640,1)
func text_lines(x,y,text,n,size=13,col=PAPER):
	for part in text.split("\n"):
		for i in range(0,part.length(),n):
			txt(x,y,part.substr(i,n),size,col)
			y+=size+6
var plates={}
var last_still=""
var still:Texture2D
func cel(name:String)->Texture2D:
	if last_still!=name:
		last_still=name
		still=load("res://assets/inn/scroll/"+name+".webp")
	return still
func plate(key):
	if not plates.has(key):plates[key]=load("res://assets/inn/folio/"+key+".webp")
	return plates[key]

func slash(x,y,w,h,col,lean=7):
	var a=PackedVector2Array([Vector2(x+lean,y),Vector2(x+w,y),Vector2(x+w-lean,y+h),Vector2(x,y+h)])
	c.draw_colored_polygon(a,col)

# Stretch only the plain middle of each plaque. Keep its inked corners and tassels.
func plaque(style:int,x:float,y:float,w:float,h:float,alpha:=1.):
	var art=c.world.dress.sheet("silk"+str(style))
	var h2=h*art.get_height()/80.
	var cut=136 if style==1 else 108
	var edge=minf(h*cut/80.,w*.30)
	var color=Color(1.,1.,1.,alpha)
	for part in [[0,cut,0,edge],[cut,480-cut*2,edge,w-edge*2],[480-cut,cut,w-edge,edge]]:
		var dst=Rect2(roundf(x+part[2]),roundf(y),roundf(x+part[2]+part[3])-roundf(x+part[2]),roundf(h2))
		c.draw_texture_rect_region(art,dst,Rect2(part[0],0,part[1],art.get_height()),color)
func band(x,y,w,h,col=Color("112333ed")):
	plaque(2 if col.r>col.g else 0,x,y,w,h,.97)

func frame(x,y,w,h):
	if h<68:
		band(x,y,w,h)
		return
	var b=Rect2(x,y,w,h)
	slash(x-4,y+5,w+10,h,Color("070a16a8"))
	c.draw_texture_rect(plate("paper"),b,false)
	for d in [1,4]:
		c.draw_rect(b.grow(-d),Color(GOLD,.65 if d==1 else .28),false)
	for corner in [Vector2(x+5,y+5),Vector2(x+w-5,y+h-5)]:
		c.draw_set_transform(corner,PI*.25)
		c.draw_rect(Rect2(-4,-4,8,8),GOLD)
		c.draw_rect(Rect2(-2,-2,4,4),RED)
		c.draw_set_transform(Vector2.ZERO)
func button(x,y,w,h,s,i,sz=12):
	var on=i==c.index
	c.boxes.append([Rect2(x,y,w,h),i])
	if on:
		plaque(2,x+1,y+2,w,h)
		plaque(3,x-1,y-1,w+2,h)
		var arrow=x-5+sin(c.t*4)*1.3
		c.draw_colored_polygon(PackedVector2Array([Vector2(arrow-4,y+h*.5-4),Vector2(arrow+2,y+h*.5),Vector2(arrow-4,y+h*.5+4)]),GOLD)
	else:plaque(1,x,y,w,h,.97)
	txt(x,y+h*.5+sz*.34-(1 if on else 0),s,sz,Color("461f1b") if on else PAPER,w,1)

func close():
	txt(541,30,"返回  Esc",11,GOLD)
	c.boxes.append([Rect2(530,10,95,31),-1])
func paint(scene):
	c=scene
	r=c.r
	var mode=c.mode
	if mode not in ["intro","end","summary","memories","leaves","arts","map","bag","log","history"] and not (mode=="talk" and c.shot) and still:
		last_still=""
		still=null
	var time=c.elapsed
	if mode in ["title","confirm","reset","intro","end","summary","slots","memories"]:
		c.draw_texture_rect(plate("moon"),FULL,false)
		rect(0,0,640,360,Color("090e2044"))
		if mode in ["intro","end"]:Reel.play(self)
		elif mode=="summary":summary()
		elif mode=="title":title()
		elif mode=="slots":slots()
		elif mode=="memories":memories()
		else:
			frame(129,111,382,143)
			center(155,"清除这卷的进度与轮回记忆？" if mode=="reset" else "启程将替换这卷进度，保留轮回记忆。",15)
			for i in 2:button(170+i*160,190,140,34,c.entries()[i],i)
	elif mode=="leaves":c.Logbook.paint(self)
	elif mode=="arts":c.Manual.paint(self)
	elif mode=="map":c.Gazetteer.paint(self)
	elif mode=="bag":c.Satchel.paint(self)
	elif mode=="log":c.Records.tasks(self)
	elif mode=="history":c.Records.transcript(self)
	elif mode=="talk" and c.shot:
		Reel.still(self,c.shot,c.shot_age(),Vector2(320,164),0.)
		dialogue()
	else:
		var actor={x=c.r.x,y=c.r.y+c.gallery_offset(),face=c.face,hero=r.hero,moving=c.walking and mode=="walk",air=not c.grounded}
		var scene_cam=c.cam
		if mode=="arrival":scene_cam=clampf(scene_cam+20.*sin(PI*clampf(time/3.2,0.,1.)),0.,640.)
		c.world.paint(c,c.site(),scene_cam,c.t,c.objects,C.PLAT[r.room],actor,r.flags.merged({sequence=r.sequence}))
		c.feedback.paint(c,scene_cam)
		if c.burst>0:
			var u=1.-c.burst
			Signs.glyph(c,2,Vector2(r.x-c.cam,r.y+c.gallery_offset()-32),68.+46.*u,.92*sin(u*PI),u*.7)
		match mode:
			"walk":hud()
			"talk":dialogue()
			"arrival":arrival(time,scene_cam)
			"cards":cards()
			_:menu()
		if mode=="walk" and c.site()=="temple" and c.lock_times.has("seal"):
			var age=c.t-c.lock_times.seal
			if age<2.35 and c.cam<536:
				frame(424,89,191,144)
				c.draw_texture_rect_region(c.world.layer("temple_far"),Rect2(428,93,183,111),Rect2(1063,128,183,111))
				c.draw_texture_rect_region(c.world.layer("temple_mid"),Rect2(428,93,183,111),Rect2(1063,128,183,111))
				c.world.gate(c,519,149,age)
				Signs.glyph(c,7,Vector2(519,151),44.+minf(age,1.)*28.,.82*sin(PI*clampf(age,0.,1.)))
				txt(429,222,"东侧 · 月门开启",12,JADE,181,1)
		if c.fade>0:rect(0,0,640,360,Color(INK,c.fade*2.35))
	if c.left>0 and mode in ["walk","bag","pause","title","slots"]:
		var width=clampf(font.get_string_size(c.notice,0,-1,12).x+73,152,483)
		var y=52 if mode!="title" else 319
		if mode=="bag":
			plaque(1,409,322,216,29)
			txt(409,341,c.notice.left(16),11,GOLD,216,1)
		else:
			plaque(1,320-width*.5,y,width,27)
			center(y+18,c.notice,12,GOLD)
	c=null

func lead_face(x,y,h,fade=1.):
	var art=c.world.dress.sheet("halfmoon")
	var w=h*art.get_width()/art.get_height()
	c.draw_texture_rect(art,Rect2(x-w*.5,y-h,w,h),false,Color(1,1,1,fade))

func title():
	lead_face(438,361,320)
	for i in 80:rect(i*6,0,6,360,Color(INK,.97-i*.012))
	txt(48,57,"卷 一    /    客 栈 惊 梦",14,GOLD)
	rect(49,74,38,2,RED)
	ink(40,142,"浮生劫",72)
	ink(47,174,"血 月 轮 回",23,GOLD)
	txt(50,201,"「若见持扇人，请替我还玉。」",12)
	var items=c.entries()
	for i in items.size():button(50+i%2*135,213+floori(i/2.)*35,125,28,items[i],i)
	txt(50,339,"存档 %s    ·    "%["一二三"[c.folio]]+("回溯 %02d    /    %s"%[c.book.memory.loops,c.Byways.label(r)] if r else "未启程"),11,JADE)

func slots():
	rect(0,0,640,360,Color("0d101f9c"))
	frame(69,39,502,283)
	close()
	txt(94,75,"选择存档",19,GOLD)
	txt(364,73,"各存档的进度与记忆独立",12,JADE)
	for i in 3:
		var saved=c.folios[i]
		var v=saved.run
		var y=90+i*63
		var on=i==c.index
		c.boxes.append([Rect2(92,y,455,56),i])
		plaque(3 if on else 1,92,y,455,56)
		var detail="尚未启程"
		var art="room"
		if v:
			art=v.room
			detail=(("再醒" if C.afterword(v) or v.flags.get("afterword","")=="pending" else S.TITLES[v.ending])+"  ·  " if v.ending else "")+c.Byways.label(v)+"   /   回溯 %02d"%saved.memory.loops
		if saved.recovered:detail+="  ·  备份"
		var pos=Rect2(121,y+8,87,40)
		if v:
			c.draw_texture_rect(plate(art),pos,false)
			c.draw_rect(pos,GOLD,false)
		else:c.world.dress.stamp(c,"arts",15,Vector2(165,y+45),35)
		var col=Color("4e2715") if on else PAPER
		txt(225,y+24,c.entries()[i]+("  ·  当前" if c.folio==i else ""),14,col)
		txt(225,y+41,detail,11,col)
	center(299,"切换只读取记录。选择后回到卷首，可继续或重新启程。",11)

func memories():
	var list=c.entries()
	if list.is_empty():return
	var which=list[c.index]
	var key={"故人不识":"memory_sleeve","梦未醒":"memory_ash","又一次":"memory_rain"}[which]
	c.draw_texture_rect(cel(key),FULL,false)
	for i in 92:rect(i*7,0,7,360,Color(INK,clampf(1.24-i*.013,.06,.95)))
	ink(42,56,"轮 回 回 顾",26,GOLD)
	close()
	txt(44,81,"已见 %d / 3    ·    回溯 %02d 次"%[list.size(),c.book.memory.loops],12,JADE)
	for i in list.size():button(46+i*121,104,110,29,S.TITLES[list[i]],i)
	for i in S.ENDS[which].size():
		txt(43,178+i*28,S.ENDS[which][i],12,PAPER)
	txt(44,323,"左右切换    ·    只记录已经历的结局",11,GOLD)
func arrival(time,scene_cam):
	var slide=smoothstep(.42,1.22,time)*(1.-smoothstep(2.67,3.17,time))
	var matt=smoothstep(0.,.32,time)*(1.-smoothstep(2.9,3.2,time))
	rect(0,0,640,8*matt,INK)
	rect(0,361-56*matt,640,56*matt,INK)
	var moon=Vector2(840.-scene_cam+(scene_cam-320.)*.058,103.)
	if time<.72:c.world.dress.halo(c,moon,168,Color(1,.33,.24,.55*sin(PI*time/.72)))
	if slide>.003:
		var x=-281.*(1.-slide)
		var a=PackedVector2Array([Vector2(x-6,37),Vector2(x+221,37),Vector2(x+173,305),Vector2(x-10,305)])
		c.draw_colored_polygon(a,Color("140b1de8"))
		c.draw_line(a[1],a[2],GOLD,2)
		c.draw_line(a[1]+Vector2(4,0),a[2]+Vector2(4,0),RED,1)
		cast.reveal(c,x,slide)
		plaque(2,424.+254.*(1.-slide),108,190,54)
		if c.book.memory.loops:
			ink(447.+254.*(1.-slide),146,"玄一",32,GOLD)
			txt(516.+254.*(1.-slide),141,"白衣持扇人",12)
		else:ink(424.+254.*(1.-slide),144,"白衣持扇人",25,GOLD,190,1)
		for j in 18:
			var life=fposmod(time*.42+j*.151,1.)
			var point=Vector2(-34+life*706,36+fposmod(j*98+life*94,230.))
			if (point.x>392 and point.y>=101 and point.y<=168) or point.y>210:continue
			c.world.dress.motes(c,13 if j%3==0 else 2,point,12+j%4*3,j+life*6,Color(1,1,1,sin(life*PI)*slide))
	if matt>.68:center(339,"石桌上，摆着两只茶盏。" if time<1.5 else "他听见了脚步声，没问我是谁。",15,Color(GOLD,matt))

func summary():
	var key={"故人不识":"redpainting","梦未醒":"westward","又一次":"umbrella"}[r.ending]
	c.draw_texture_rect(cel(key),FULL,false)
	for i in 80:rect(i*8,0,8,360,Color(INK,clampf(1.12-i*.014,.08,.97)))
	txt(41,49,"卷 一    ／    客 栈 惊 梦",14,GOLD)
	ink(37,99,S.TITLES[r.ending],45,PAPER)
	slash(40,112,189,3,RED)
	txt(41,142,"回溯 %d 次    ·    足迹 %d / 9    ·    线索 %d"%[c.book.memory.loops,r.seen.size(),c.book.memory.clues.size()],13,JADE)
	var marks=[]
	for pair in [["child","归鸢"],["help","护狐"],["seal","开门"],["trial","试拳"]]:
		if r.flags.has(pair[0]):marks.append(pair[1])
	txt(41,172,"此行    "+("    ".join(marks) if marks else "独行"),12)
	text_lines(41,200,"所悟    "+"  ".join(r.arts.map(func(k):return A.ALL[k].name)),24,11)
	txt(41,258,"这回，咱俩把话问清楚。" if r.ending!="又一次" else "信封还是湿的。",14,GOLD)
	for i in c.entries().size():button(37+143*i,286,133,32,c.entries()[i],i)

func hud():
	var balcony=c.upper and r.room=="hall"

	plaque(1,8,8,158,33)
	txt(22,25,C.LEAD_NAME,11)
	txt(69,25,str(r.hp),11,JADE)
	txt(94,25,"%d 文"%r.coins,10,GOLD,42,2)
	slash(19,29,126,4,Color("482c31"),2)
	if r.hp>2:slash(19,29,r.hp*1.26,4,Color("fa7355"),2)
	plaque(0,410,7,222,40)
	txt(430,24,c.Byways.label(r),11,GOLD)
	txt(450,38,C.goal(r.flags,r.room),10)

	var guide=(["foot","回主路"] if r.flags.has("page1") else ["cavern","寻水声"]) if c.high_path() else (["down","下楼"] if r.room=="hall" else ["descent","下山"]) if c.upper else E.lead(r)
	if c.site() in c.Byways.BRANCHES:guide=["leave_annex","返回"]
	if not guide[0]:txt(492,24,guide[1],11,JADE,111,2)
	for o in c.objects:
		if o.id!=guide[0]:continue
		var dx=o.x-r.x
		var side="→" if dx>42 else "←" if dx< -42 else "◆"
		txt(492,24,guide[1]+" "+side,11,JADE,111,2)
		if not balcony and absf(dx)<255 and absf(dx)>44 and not c.high_path():
			var dot=Vector2(o.x-c.cam,o.y-84+sin(c.t*4)*2)
			c.draw_polyline(PackedVector2Array([dot+Vector2(-5,-4),dot,dot+Vector2(5,-4)]),JADE,2)
	var chapter_time=c.t-c.section_start
	if chapter_time<3.36:
		var f=smoothstep(.16,.56,chapter_time)*(1.-smoothstep(2.65,3.36,chapter_time))
		var section=C.section(r)
		plaque(1,224,11,179,29,.93*f)
		ink(224,32,"其"+"一二三四五六"[section]+"　"+C.TITLES[section],17,Color(GOLD,f),179,1)
	if c.site()=="room" and c.book.memory.loops and not C.afterword(r):
		rect(10,53,185,20,NIGHT)
		txt(20,67,"再醒 · "+("旧物已收" if r.flags.has("echo") else "床边有东西在发亮"),11,GOLD)

	if c.high_path() and c.grounded and r.y>155 and absf(r.x-416.)<94 and not r.flags.has("bamboo_box"):
		plaque(1,416-c.cam-64,195,128,24)
		txt(416-c.cam-64,211,"W   跃上木箱",11,GOLD,128,1)
	if c.near!="" and c.t-c.lock_times.get("seal",-10.)>2.35:
		for o in c.objects:
			if o.id==c.near:
				var x=clampf(o.x-c.cam-68,5,499)
				var label_y=o.y+22 if c.high_path() else o.y+c.gallery_offset()-102
				if o.type=="npc":label_y=145
				if o.id=="fan":label_y=158
				if o.id=="echo" and C.afterword(r):label_y=139
				if o.id in c.world.dress.FOCUS and not c.high_path():label_y=maxf(60.,c.world.dress.FOCUS[o.id]-37)
				if o.id in ["vault","wind","water","chime"]:label_y=101
				if o.id=="painting":label_y=128
				if o.id in ["prev","next"]:label_y=287
				if c.high_path() and o.id=="bamboo_box":label_y=186
				plaque(2 if o.id=="fan" else 1,x,label_y,136,25)
				txt(x+16,label_y+17,"E",12,GOLD)
				rect(x+30,label_y+7,1,11,Color(GOLD,.54))
				if o.id in ["water","chime","wind"]:
					c.world.dress.stamp(c,"tokens",8+C.STATUES[o.id],Vector2(x+49,label_y+23),22.)
					txt(x+63,label_y+17,o.label,11,PAPER,48,1)
					if o.id in r.sequence:txt(x+110,label_y+17,str(r.sequence.find(o.id)+1),10,JADE)
				else:txt(x+30,label_y+17,o.label,11,PAPER,94,1)
	# Keyboard shortcuts stay active. Mouse users can reveal the shelf at the bottom.
	if c.get_local_mouse_position().y>323 and c.get_local_mouse_position().y<360:
		for i in 4:
			var x=299+i*83
			plaque(1,x,330,79,23)
			txt(x,346,["B 行囊","N 任务","M 地图","Esc 菜单"][i],11,PAPER,79,1)
			c.boxes.append([Rect2(x,327,81,33),-2,["bag","log","map","pause"][i]])

func dialogue():
	if not c.shot:cast.dialogue(c)
	var count=0
	for paragraph in c.line.split("\n"):count+=maxi(1,ceili(paragraph.length()/42.))
	var first=288-maxi(0,count-2)*19
	c.draw_texture_rect(plate("paper"),Rect2(0,first,640,361-first),false)
	rect(0,first,640,1,GOLD)
	rect(0,332,640,28,Color("09171e99"))
	var name_tag=c.speaker_label
	var tag_width=maxi(108,name_tag.length()*14+32)
	var tag_pos=15 if c.shot or r.x-c.cam>54+tag_width else 620-tag_width
	band(tag_pos,first-17,tag_width,25,Color("943336"))
	txt(tag_pos,first+1,name_tag,13,PAPER,tag_width,1)
	text_lines(27,first+20,c.line.left(int(c.shown)),42,13)
	txt(26,348,"H  前尘    ·    Tab  略过已读",10,JADE)
	c.boxes.append([Rect2(18,327,86,30),-2,"history"])
	if not c.options:txt(548,348,"继续    E  ▸",11,GOLD)
	else:
		for i in c.options.size():
			var upper=c.shot!=""
			var pos=Vector2(16,15+i*30) if upper else Vector2(420,207-31*(c.options.size()-i))
			button(pos.x,pos.y,205,26,c.options[i][0],i,11 if c.options[i][0].length()>11 else 12)
func cards():
	rect(0,0,640,360,Color("0c1323ce"))
	center(48,"择 一 式　·　入 我 心",21,GOLD)
	for i in r.cards.size():
		var art=A.ALL[r.cards[i]]
		var x=36+194*i
		var y=91+26*exp(-7*c.elapsed)-(8 if i==c.index else 0)
		var col={"上乘":JADE,"绝学":GOLD,"凡品":PAPER}[art.rare]
		frame(x,y,178,203)
		c.boxes.append([Rect2(x,y,178,203),i])
		var icon=A.ALL.keys().find(r.cards[i])
		c.world.dress.halo(c,Vector2(x+89,y+40),57,Color(col,.35 if i==c.index else .17))
		c.world.dress.stamp(c,"arts",icon,Vector2(x+89,y+68),58)
		txt(x+16,y+27,"%02d"%(icon+1),10,col)
		if i==c.index:c.draw_rect(Rect2(x,y,178,203),GOLD,false,2)
		txt(x,y+91,art.name,19,col,178,1)
		var parts=art.desc.split("，",false,1)
		for row in parts.size():
			txt(x,y+119+row*18+(8 if parts.size()==1 else 0),parts[row],12,PAPER,178,1)
		button(x+16,y+158,146,30,art.rare+"  ·  领悟",i)
	var pair=c.Manual.hint(r.arts,r.cards[c.index],true) if c.index<r.cards.size() else []
	if pair:
		center(324,"可与已悟的「"+A.ALL[pair[0]].name+"」同练　　"+pair[1],13,GOLD)
	else:center(324,"本次冒险生效　 /　 每式只可领悟一次",12)
	if c.card_reveal and c.elapsed<.29:
		var reveal=clampf(c.elapsed/.29,0.,1.)
		rect(0,0,640,360,Color("100e19",1.-smoothstep(0.,1.,reveal)))
		preload("postmark.gd").seal(c,reveal)
func menu():
	rect(0,0,640,360,Color("090e20b4"))
	var id=c.mode
	close()
	var titles={pause="暂 歇",sound="音 律"}
	frame(56,42,528,283)
	if id=="sound":rect(62,90,516,227,Color("09182275"))
	txt(79,75,titles[id],19,GOLD)
	rect(78,85,481,1,Color("b49162"))
	var items=c.entries()
	match id:
		"pause":
			for i in 7:button(197,94+i*31,246,26,items[i],i)
		"sound":
			for i in items.size():
				var y=94+i*36
				button(105,y,315,29,items[i]+"    "+str(c.music.adjust(i,0))+" %",i)
				for j in 2:
					txt(448+j*48,y+20,"－" if j==0 else "＋",16,GOLD)
					c.boxes.append([Rect2(432+j*48,y,43,32),-3,(-5 if j==0 else 5),i])
