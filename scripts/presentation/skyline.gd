extends Node2D
## The city is shared with map preview and the lobby. Cache its rail, cable
## curves and deck independently of the moving lights in venues.gd.
const SKY := preload("res://assets/ui/duel/duel_sky.webp")

func box(x:float,y:float,w:float,h:float,c:Color):
	draw_rect(Rect2(x,y,w,h),c)

func _draw() -> void:
	draw_texture(SKY,Vector2.ZERO)
	var navy:=Color("211f41")
	var rim:=Color("ee987d")
	# Cold foreground at the actors' feet, warm lights above the skyline.
	for y in 16:
		box(0,195+y*6,640,6,Color("251d44",y*.016))
	for i in 2:
		draw_set_transform(Vector2(640*i,0),0,Vector2(1-i*2,1))
		var top:=77 if i==0 else 89
		box(17,top,6,280-top,navy)
		box(23,top,1,280-top,Color("be6275"))
		for k in [6,24]:
			box(5,top+k,31,3,navy)
			for x in [9,29]:
				box(x,top+k-5,3,6,navy)
				box(x,top+k-4,3,1,rim)
		for k in 2:
			for j in range(-18,82):
				var y:=top+3+k*18-roundi(1.12*j+.006*j*j)
				box(30+j,y,1,2,navy)
		box(16,top-1,9,4,navy)
		box(18,top-3,5,2,Color("f69384"))
		box(12,253,17,27,navy)
		box(11,253,19,1,rim)
		box(14,256,13,23,Color("433659"))
		for y in 4:box(16,258+y*3,8,1,navy)
		for y in [top+42,top+46,218,222]:
			box(16,y,9,3,navy)
			box(19,y,6,1,Color("88607b"))
	draw_set_transform(Vector2.ZERO)
	for x in range(0,640,40):
		box(x-1,244,4,37,navy)
		box(x,244,3,1,rim)
		box(x+2,245,1,32,Color("76506a"))
	for y in [246,258,269]:
		box(0,y,640,2,navy)
		box(0,y-1,640,1,Color("f8a08282"))
	box(0,274,640,8,Color("2a2446"))
	box(0,278,640,2,Color("fab988"))
	box(0,280,640,80,Color("17182e"))
	box(0,280,640,20,Color("594869"))
	for j in range(0,18):
		box(0,281+j,640,1,Color("281c3f",j*.022))
	for x in range(-32,672,32):
		draw_line(Vector2(x,280),Vector2(x+(x-320)*.08,300),navy,1)
		box(x+5,282,19,1,Color("f199834e"))
	box(0,294,640,1,Color("392e50"))
	box(0,297,640,1,Color("9d6174"))
	box(0,300,640,2,Color("352e51"))
	box(0,302,640,1,Color("d38379"))
	for x in range(0,640,64):
		box(x,304,62,55,Color("22203c"))
		box(x+2,306,58,5,Color("322b4c"))
		box(x+4,309,54,1,Color("514063"))
		for d in [4,54]:
			box(x+d,313,4,2,Color("423353"))
	for x in [10,582]:
		box(x,306,48,5,Color("f37b69"))
		box(x+2,307,44,2,Color("ffe0a8"))
