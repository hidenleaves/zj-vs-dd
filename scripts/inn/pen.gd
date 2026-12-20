extends RefCounted
## Apply type to the in-world paper, including the animated camera transform.
const SOOT=Color("3a2219")
const SEAL=Color("972f23")

static func vertical(v,x:int,y:int,words:String,h:int,ink:Color):
	for i in words.length():v.ink(x,y+i*(h+3),words[i],h,ink)

static func write(v,id:String,dest:Rect2,t:float):
	if id not in ["bluebook","backpage","ledgerpage","letterdawn","westward"]:return
	var c=v.c
	var transform=Transform2D(0.,dest.size/Vector2(640,360),0.,dest.position)
	c.draw_set_transform_matrix(transform)
	match id:
		"letterdawn":
			c.draw_set_transform_matrix(transform*Transform2D(Vector2(.96,-.26),Vector2(.57,.87),Vector2(301,221)))
			v.ink(0,0,"武陵镇　无名客栈　沈归 收",16,SOOT)
			v.ink(81,23,"沈归 寄　　七日后",13,Color("714334"))
		"ledgerpage":
			for i in 5:
				vertical(v,481-i*32,143,["二楼东厢","沈姓客","房钱已讫","代付","明日的客人"][i],17,SEAL if i==2 else SOOT)
		"backpage":
			for i in 6:
				var age=1. if c.shown>=c.line.length() else smoothstep(.01,.14,t-i*.086)
				var press=Color(SOOT,age)
				var place=Vector2(191+i*50,184+[0,2,-4,3,1,1][i])
				var width=[48,44,56,47,44,39][i]
				c.draw_set_transform_matrix(transform*Transform2D([-.094,.018,-.027,.062,-.084,0.][i],place))
				v.ink(-11,0,"别再杀他了。"[i],width,press)
				if i in [0,2,3]:v.ink(-10,0,"别再杀他了。"[i],width,Color(SOOT,age*.45))
		"bluebook":
			var mark=c.r.get("reading",["",0])
			var notes=["第六日","竹林","遇铃伢子玄铃","白狐阿霜"]
			if mark[0]=="leave":
				notes=["事由","查清持扇人之事","查明七日轮回","寄信人　沈归","收信人　沈归","备注","不要再杀他","问清楚再动手"]
			elif mark[0]=="register":
				notes+=["第七日","古寺地宫","镇界一号","守夜"]
				if mark[1]>0:notes+=["血月庭院","持扇人玄一","已死于我手"]
				if mark[1]>1:notes+=["下一次问清楚"]
			for i in notes.size():
				var x=482-i*26 if i<6 else 281-(i-6)*26
				var fresh=(mark[0]=="register" and mark[1]==2 and i==11) or (mark[0]=="leave" and i>=6)
				var ink=SEAL if fresh else SOOT
				if fresh:ink.a=smoothstep(.04,.54,t)
				vertical(v,x,115,notes[i],16,ink)
		"westward":
			# The thread stays on the left wrist, where it was tied.
			var wrist=transform*Transform2D(-.54,Vector2(55,181))
			c.draw_set_transform_matrix(wrist)
			c.world.dress.stamp(c,"tokens",5,Vector2(0,4),17.)
	c.draw_set_transform(Vector2.ZERO)
