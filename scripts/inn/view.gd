extends RefCounted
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
var portraits={}
var font=FontVariation.new()
func _init():
	font.base_font=FONT
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):580}
	font.variation_embolden=.3

func rect(x,y,w,h,col):
	c.draw_rect(Rect2(x,y,w,h),col)
func txt(x,y,s,size=12,col=PAPER,w=-1,align=0):
	c.draw_string(font,Vector2(x,y),str(s),align,w,size,col)
func center(y,s,size=12,col=PAPER):
	txt(0,y,s,size,col,640,1)
func text_lines(x,y,text,n,size=13,col=PAPER):
	for part in text.split("\n"):
		for i in range(0,part.length(),n):
			txt(x,y,part.substr(i,n),size,col)
			y+=size+6
func frame(x,y,w,h):
	rect(x+3,y+4,w,h,Color("080b1599"))
	rect(x,y,w,h,NIGHT)
	rect(x,y,w,1,GOLD)
	rect(x,y,3,10,RED)
	rect(x+w-3,y+h-10,3,10,RED)
func button(x,y,w,h,s,i,sz=12):
	var on=i==c.index
	var b=Rect2(x,y,w,h)
	c.boxes.append([b,i])
	if on:
		rect(x+3,y+3,w,h,RED)
		rect(x,y,w,h,GOLD)
		rect(x+4,y+4,2,h-8,INK)
	else:
		rect(x,y,w,h,Color("1d2939f4"))
		rect(x,y+h-1,w,1,Color("445064"))
	txt(x,y+h*.5+sz*.35,s,sz,INK if on else PAPER,w,1)
func portrait(id,x,y,size):
	if not portraits.has(id):portraits[id]=load("res://assets/ui/headshots/"+["zj","boxer","naruto","yanqiu","xuanyi","qingya","xuanling"][id]+".png")
	var img=portraits[id]
	var scale_factor=size/float(maxi(img.get_width(),img.get_height()))
	var dim=img.get_size()*scale_factor
	c.draw_texture_rect(img,Rect2(Vector2(x,y)-dim*.5,dim),false)
func seal(x,y,i,col=GOLD):
	var pos=Vector2(x,y)
	c.draw_arc(pos,15,0,TAU,24,col,1.3)
	for j in 3+i%4:
		var v=Vector2.from_angle(j*TAU/(3+i%4)+i*.78)
		c.draw_line(pos+v*12,pos+v.rotated(1+i*.07)*4,col,2)
	c.draw_circle(pos,2.5,RED)
func close():
	txt(541,30,"返回  Esc",11,GOLD)
	c.boxes.append([Rect2(530,10,95,31),-1])
func paint(scene):
	c=scene
	r=c.r
	var mode=c.mode
	var time=c.elapsed
	if mode in ["title","select","confirm","reset","intro","end","summary"]:
		var backdrop="dream"
		var phase_time=c.t
		if mode=="end":
			if time>=(S.ENDS[r.ending].size()-1)*4:backdrop="room"
			elif r.ending=="又一次":
				backdrop="roof"
				phase_time=-time
			elif r.ending=="梦未醒":backdrop="town" if time>=4 else "roof"
			elif time>=8:backdrop="vault"
		c.world.paint(c,backdrop,35+sin(c.t*.11)*32,phase_time,[],[],{},{})
		rect(0,0,640,360,Color("090e2044"))
		if mode in ["intro","end"]:cinema(time)
		elif mode=="summary":summary()
		elif mode=="select":roster()
		elif mode=="title":title()
		else:
			frame(129,111,382,143)
			center(155,"删除冒险与全部记忆？" if mode=="reset" else "启程将替换本次进度，保留轮回记忆。",15)
			for i in 2:button(170+i*160,190,140,34,c.entries()[i],i)
	else:
		var actor={x=c.r.x,y=c.r.y,face=c.face,hero=r.hero,moving=absf(c.speed)>8 and mode=="walk",air=not c.grounded}
		var scene_cam=c.cam
		if mode=="arrival":scene_cam+=55.*sin(PI*clampf(time/3.2,0.,1.))
		c.world.paint(c,r.room,scene_cam,c.t,c.objects,C.PLAT[r.room],actor,r.flags.merged({sequence=r.sequence}))
		if c.burst>0:
			for j in 24:
				var p=Vector2(r.x-c.cam,r.y-28)+Vector2.from_angle(j*2.4)*(1-c.burst)*56
				rect(p.x,p.y,2,3,Color(GOLD,c.burst))
		match mode:
			"walk":hud()
			"talk":dialogue()
			"arrival":
				rect(0,0,640,21,INK)
				rect(0,290,640,70,INK)
				var slide=smoothstep(.65,1.45,time)*(1.-smoothstep(2.6,3.2,time))
				if time<.65:
					var light=sin(PI*time/.65)
					c.draw_texture_rect(c.world.tex("halo"),Rect2(840-scene_cam-131,-67,262,262),false,Color(1,.17,.14,light*.66))
				c.draw_colored_polygon(PackedVector2Array([Vector2(0,21),Vector2(slide*306,21),Vector2(slide*249,290),Vector2(0,290)]),NIGHT)
				face_panel(4,140-320*(1.-slide),171,282,false)
				center(329,"「没想到吧。」" if time<1.5 else ("扇面里的人先笑了。" if r.hero==4 else "笑声停了，檐下的风也停了。"),15,GOLD)
			"cards":cards()
			_:menu()
		if mode=="walk" and r.room=="temple" and c.lock_times.has("seal"):
			var age=c.t-c.lock_times.seal
			if age<2.35 and c.cam<536:
				frame(424,89,191,144)
				c.draw_texture_rect_region(c.world.layer("temple_far"),Rect2(428,93,183,111),Rect2(1063,128,183,111))
				c.world.gate(c,519,149,age)
				txt(429,222,"东侧 · 月门开启",12,JADE,181,1)
		if c.fade>0:rect(0,0,640,360,Color(INK,c.fade*2.35))
	if c.left>0 and mode in ["walk","bag","cards","pause","title","select"]:
		rect(140,57,360,24,NIGHT)
		center(74,c.notice,12,GOLD)
	c=null

func title():
	for i in 80:rect(i*6,0,6,360,Color(INK,.97-i*.012))
	txt(48,57,"第 一 章    /    客 栈 惊 梦",14,GOLD)
	rect(49,74,38,2,RED)
	txt(43,139,"浮生劫",54)
	txt(50,172,"血  月  轮  回",18,GOLD)
	txt(50,201,"「你以为，这是第一次醒来。」",12)
	var items=c.entries()
	for i in items.size():button(50+i%2*130,227+floori(i/2.)*38,120,29,items[i],i)
	if r:txt(50,332,"回溯 %02d   ·   %s   /   %s"%[c.book.memory.loops,C.HERO[r.hero],C.ROOMS[r.room]],11,JADE)
func roster():
	rect(0,0,640,360,Color("0b1324aa"))
	txt(34,43,"谁在梦中醒来",23)
	close()
	frame(34,69,246,212)
	portrait(c.index,157,175,205)
	txt(322,112,C.HERO[c.index],28,GOLD)
	txt(324,145,C.STYLE[c.index],14)
	txt(324,175,"本命线索　·　"+E.TRAITS[c.index][0],12,JADE)
	for i in 7:button(319+i%4*73,204+floori(i/4.)*35,69,29,C.HERO[i],i,11)
	center(323,"方向键选择　　回车或点击角色启程　　西窗挂画藏着你的过去",11)
func cinema(time):
	var opening=c.mode=="intro"
	var lines=["又失败了么……","罢了。","下一次，可别让我等太久。"] if opening else S.ENDS[r.ending]
	var i=mini(int(time/4),lines.size()-1)
	var u=fposmod(time,4.)
	if not opening and i==lines.size()-1:
		c.world.person(c,"return",r.hero,238,280,1,false,false,c.t)
	elif not opening and r.ending=="梦未醒" and i==1:
		for j in 7:
			rect(j*94,49,95,242,Color(INK,clampf((u-j*.43)*2.,0.,.85)))
	elif not opening and r.ending=="故人不识" and i==2:
		for s in [-1,1]:
			var p=Vector2(320+s*106*exp(-u*1.65),174)
			c.draw_arc(p,41,-PI*.5 if s>0 else PI*.5,PI*.5 if s>0 else PI*1.5,36,JADE,19)
			c.draw_circle(p+Vector2(23*s,0),5,GOLD)
	elif i==1 or (not opening and i==0):
		c.draw_colored_polygon(PackedVector2Array([Vector2(15,50),Vector2(246,50),Vector2(205,298),Vector2(-25,298)]),NIGHT)
		face_panel(4,111,175,205+u*6,true)
	else:c.world.person(c,"moon",4,420+time*2,280,-1,false,false,c.t)
	rect(0,0,640,49,INK)
	rect(0,291,640,69,INK)
	txt(26,31,"序  /  血月残梦" if opening else "终  /  "+r.ending,15,GOLD)
	txt(524,30,"跳过  Esc",11)
	center(328,lines[i],14,Color(PAPER,minf(1.,u*3)))
	if not opening and (i==lines.size()-1 or r.ending=="又一次"):
		for j in 27:
			var frac=fposmod(time*.54+j*.41,1.)
			var p=Vector2(320,174)+Vector2.from_angle(j*2.4-time*.44)*frac*325
			c.draw_line(p,p+Vector2(-7,4)*frac,Color(GOLD,1.-frac),2)
		if r.ending=="故人不识":
			for j in 2:
				var pts=PackedVector2Array()
				for x in 161:pts.append(Vector2(x*4,180+sin(x*.081+time+j*.6)*26+cos(x*.16)*9))
				c.draw_polyline(pts,RED,2.0)
	var f=clampf(time-lines.size()*4+1,0,2)
	if f>0:
		for j in 42:
			var h=f*360*(.72+.28*sin(j*44))
			rect(j*16,0,16,h,INK)
			rect(j*16,360-h,16,h,INK)
		center(188,"第一章 · 客栈惊梦" if opening else "原来，你已经来过这里。",22,GOLD)
func summary():
	frame(65,34,510,292)
	center(68,"第一章 · 客栈惊梦　完成",15)
	center(108,"「 "+r.ending+" 」",27,GOLD)
	center(136,"原来，你已经来过这里。",13)
	center(167,"回溯 %d 次　·　探索 %d / 9　·　记忆线索 %d　·　%s"%[c.book.memory.loops,r.seen.size(),c.book.memory.clues.size(),"腕上红绳" if c.book.memory.thread else "无信物"],12,JADE)
	var marks=[]
	for pair in [["child","纸鸢"],["help","护狐"],["seal","密室"],["trial","守夜"]]:marks.append(pair[1]+(" · 成" if r.flags.has(pair[0]) else " · 缺"))
	center(192,"　　".join(marks))
	center(217,"武学　"+"  ".join(r.arts.map(func(k):return A.ALL[k].name)),11)
	center(248,"轮回，并未结束。",14,GOLD)
	for i in 3:button(105+146*i,271,138,32,c.entries()[i],i)


func hud():
	var balcony=c.upper and r.room=="hall"
	if balcony:c.draw_set_transform(Vector2(0,141))
	rect(11,11,189,38,NIGHT)
	txt(21,28,C.HERO[r.hero]+"   "+str(r.hp)+" / 100",11)
	rect(21,35,166,6,Color("4f3544"))
	rect(21,35,r.hp*1.66,6,RED)
	txt(125,28,"%d 文"%r.coins,11,GOLD)
	rect(366,11,263,38,NIGHT)
	txt(376,26,"听泉竹径 · 石桥" if c.high_path() else ("水帘洞 · 高径" if r.room=="path" else "无名客栈 · 二楼") if c.upper else C.ROOMS[r.room],11,GOLD)
	txt(376,41,C.goal(r.flags),11)
	var guide=(["foot","回主路"] if r.flags.has("page1") else ["cavern","寻水声"]) if c.high_path() else (["down","下楼"] if r.room=="hall" else ["descent","下山"]) if c.upper else E.lead(r)
	for o in c.objects:
		if o.id!=guide[0]:continue
		var dx=o.x-r.x
		var side="→" if dx>42 else "←" if dx< -42 else "◆"
		txt(492,26,guide[1]+" "+side,11,JADE,125,2)
		if not balcony and absf(dx)<255 and absf(dx)>44:
			var dot=Vector2(o.x-c.cam,o.y-84+sin(c.t*4)*2)
			c.draw_polyline(PackedVector2Array([dot+Vector2(-5,-4),dot,dot+Vector2(5,-4)]),JADE,2)
	if r.room=="room" and c.book.memory.loops:
		rect(10,53,185,20,NIGHT)
		txt(20,67,"再醒 · "+("红线已解" if r.flags.has("echo") else "床边有东西在发亮"),11,GOLD)
	if balcony:c.draw_set_transform(Vector2.ZERO)
	if c.near!="" and c.t-c.lock_times.get("seal",-10.)>2.35:
		for o in c.objects:
			if o.id==c.near:
				var x=clampf(o.x-c.cam-68,5,499)
				var label_y=107 if balcony else o.y+14 if c.high_path() else o.y-102
				if o.type=="npc":label_y=156
				if o.id in ["vault","wind","water","chime"]:label_y=101
				if o.id in ["prev","next"]:label_y=287
				frame(x,label_y,136,24)
				txt(x,label_y+17,"E   "+o.label,11,GOLD,136,1)
	rect(0,327,640,33,NIGHT)
	txt(12,348,"A D 移动　Shift 跑　W 跳跃　E 调查",11)
	for i in 4:
		var x=294+i*85
		txt(x,348,["B 行囊","N 任务","M 地图","Esc 菜单"][i],11,JADE)
		c.boxes.append([Rect2(x,327,78,33),-2,["bag","log","map","pause"][i]])
func dialogue():
	var id={"玄一":4,"玄铃":6,"拳术师":1,"青崖剑使":5,"砚秋":3,"守夜残影":0}.get(c.who,-1)
	if c.who==E.TRAITS[r.hero][0]:id=r.hero
	if id>=0:
		var x=122.-56.*exp(-c.elapsed*10.)
		var low=c.line.contains("……") or c.line.contains("疼") or c.line.contains("弟弟")
		var col=RED if id==4 else JADE if id==6 else GOLD
		var card=PackedVector2Array([Vector2(0,83),Vector2(x+122,83),Vector2(x+88,247),Vector2(0,247)])
		c.draw_colored_polygon(card,NIGHT)
		c.draw_line(card[0],card[1],col,2)
		c.draw_line(card[1],card[2],col,3)
		face_panel(id,x,166+sin(c.t*2)*1.3,218,low)
	frame(10,245,620,105)
	rect(24,231,120,27,RED)
	txt(24,250,c.who+(" · 残影" if id==r.hero and c.who!=E.TRAITS[r.hero][0] else ""),13,PAPER,120,1)
	text_lines(28,280,c.line.left(int(c.shown)),42)
	txt(29,337,"H 对话记录　　Tab 跳过已读",10,JADE)
	c.boxes.append([Rect2(22,320,82,28),-2,"history"])
	if not c.options:txt(529,337,"继续  E",11,GOLD)
	else:
		for i in c.options.size():button(396,231-31*(c.options.size()-i),228,27,c.options[i][0],i)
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
		seal(x+89,y+43,A.ALL.keys().find(r.cards[i]),col)
		txt(x,y+91,art.name,19,col,178,1)
		text_lines(x+17,y+119,art.desc,13,11)
		button(x+16,y+158,146,30,art.rare+"  ·  领悟",i)
	center(328,"本次冒险生效　 /　 每式只可领悟一次",11)
func menu():
	rect(0,0,640,360,Color("090e20b4"))
	var id=c.mode
	close()
	var titles={pause="暂 歇",bag="行 囊",log="行 记",map="山 水 志",history="前 尘",arts="武 学",sound="音 律"}
	frame(56,42,528,283)
	txt(79,75,titles[id],19,GOLD)
	rect(78,85,481,1,Color("475162"))
	var items=c.entries()
	match id:
		"pause":
			for i in 7:button(197,94+i*31,246,26,items[i],i)
		"bag":
			txt(367,70,"%d 文   /   蓄气 +%d"%[r.coins,r.charge],12,JADE)
			for i in items.size():
				var key=items[i]
				button(77+i%3*166,95+floori(i/3.)*32,154,27,C.ITEMS[key][0]+" × "+str(r.bag[key]),i,11)
			if items:
				seal(105,281,C.ITEMS.keys().find(items[c.index]))
				txt(132,285,C.ITEMS[items[c.index]][1],12)
				txt(448,305,"回车使用",11,GOLD)
			else:center(181,"行囊空空")
		"log","history","arts":
			var lines=C.tasks(r) if id=="log" else r.history.slice(-8) if id=="history" else r.arts.map(func(k):return A.ALL[k].name+"　　"+A.ALL[k].desc)
			if id=="history":
				lines=[]
				for entry in r.history:
					for offset in range(0,entry.length(),43):
						lines.append(entry.substr(offset,43))
				lines=lines.slice(-10)
			if not lines:center(185,"尚无记录")
			for i in lines.size():
				txt(80,108+i*22,lines[i].left(43),11,JADE if i==0 else PAPER)
		"map":
			for i in C.ROAD.size():
				var k=C.ROAD[i]
				var x=120+(i if i<4 else 7-i)*130
				var y=131 if i<4 else 220
				if i!=3 and i!=7:rect(x if i<4 else x-130,y,130,1,GOLD)
				if i==3:rect(x,y,1,89,GOLD)
				c.draw_circle(Vector2(x,y),7,RED if r.room==k else GOLD if k in r.seen else INK)
				txt(x-59,y+26,C.ROOMS[k] if k in r.seen else "未至",11,JADE if r.room==k else PAPER,118,1)
			if "vault" in r.seen:txt(317,280,"↳ 地宫 · 逆刻",12,RED if r.room=="vault" else GOLD)
			txt(78,306,"朱砂标记为当前位置　·　沿路步行回访",11)
		"sound":
			for i in items.size():
				var y=94+i*36
				button(105,y,315,29,items[i]+"    "+str(c.music.adjust(i,0))+" %",i)
				for j in 2:
					txt(448+j*48,y+20,"－" if j==0 else "＋",16,GOLD)
					c.boxes.append([Rect2(432+j*48,y,43,32),-3,(-5 if j==0 else 5),i])


# Portrait overlays are in the native crop's 300-unit design coordinates.
func face_panel(id,x,y,w,quiet):
	portrait(id,x,y,w)
	if id not in [1,4,6]:return
	var closed=(quiet and c.elapsed<1.12) or fposmod(c.elapsed,3.8)<.105
	var eye={1:[197,78,.52,12,100],4:[167,68,-.14,16,113.5],6:[191,74,.52,12,84.5]}[id]
	var scale_factor=w/300.
	var base=Vector2(x-w*.5,y-eye[4]*scale_factor)
	if closed:
		var pos=base+Vector2(eye[0],eye[1])*scale_factor
		c.draw_set_transform(pos,eye[2],Vector2.ONE*scale_factor)
		var width=eye[3]
		c.draw_colored_polygon(PackedVector2Array([Vector2(-width,-2),Vector2(0,-4),Vector2(width,-1),Vector2(width-2,5),Vector2(0,8),Vector2(-width+1,5)]),Color("f2ac8a" if id==1 else "efafaa"))
		c.draw_polyline(PackedVector2Array([Vector2(-width,1),Vector2(0,4),Vector2(width,1)]),Color("321327"),2.2)
		c.draw_set_transform(Vector2.ZERO)
	if c.mode=="talk" and c.shown<c.line.length() and sin(c.elapsed*24)>.15:
		var lip={1:Vector2(198,107),4:Vector2(790-600,102),6:Vector2(198,102)}[id]
		var end=base+lip*scale_factor
		c.draw_line(end-Vector2(4,1),end+Vector2(4,0),Color("7a2731"),2.2)

