extends Node2D
## Static stage. Draw commands are cached independently from combat.
func box(x: float,y: float,w: float,h: float,c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 621
	var stops := [Color("171735"),Color("554482"),Color("c36494"),Color("ff967c"),Color("ffce8b")]
	for y in range(0,280,3):
		var t := y/57.0
		var n := mini(3,int(t))
		box(0,y,640,3,stops[n].lerp(stops[n+1],minf(1,t-n)))
	for j in 58:
		box(rng.randi_range(0,639),rng.randi_range(4,103),1,1,Color("ffe7cf87"))
	for y in range(-67,68):
		if y > 6 and y%9 < 1+int(y/24.0):
			continue
		var half := floorf(sqrt(68*68-y*y))
		box(320-half,157+y,half*2,1,Color("fffbb9").lerp(Color("ffb275"),(y+67)/134.0))
	for j in 31:
		var x := rng.randi_range(-70,630)
		var y := rng.randi_range(92,192)
		var length := rng.randi_range(16,105)
		box(x,y,length,2,Color("ffdeb346"))
		box(x+12,y-2,length/3.0,2,Color("ffd6aa32"))
	for layer in 3:
		var x := -10
		var ink: Color = [Color("b36688"),Color("744c76"),Color("403859")][layer]
		while x<640:
			var w := rng.randi_range(13,34)+layer*7
			var top := 208+layer*23-rng.randi_range(0,36)-int(absf(x-320)*0.18)
			box(x,top,w,280-top,ink)
			box(x+4,top-5,w/2.0,5,ink)
			if rng.randf()<0.35:
				box(x+6,top-22,2,19,ink)
				box(x+6,top-23,2,2,Color("ff8b79"))
			box(x if x>320 else x+w-3,top,3,280-top,Color("ffb88255"))
			for row in range(top+5,271,7):
				for col in range(x+3,x+w-4,6):
					if rng.randf() < 0.26:
						box(col,row,3,2,Color("ffd99286"))
			x += w-1
	for x in [24,608]:
		box(x,65,7,216,Color("292440"))
		box(x-12,86,32,4,Color("292440"))
		box(x-7,81,3,6,Color("292440"))
		box(x+11,81,3,6,Color("292440"))
		box(x,64,7,2,Color("ff826f"))
		var sign_x := 1 if x<320 else -1
		for k in 2:
			for u in range(-40,172):
				box(x+sign_x*u,88+roundf(u*(172-u)*(0.004+k*0.0015)),1,1,Color("302440"))
		box(x+sign_x*172,88,3,100,Color("754565"))
	for x in range(0,640,40):
		box(x,247,3,33,Color("24233d"))
	for y in [248,258,268]:
		box(0,y,640,2,Color("302b48"))
	box(0,279,640,81,Color("131528"))
	box(0,279,640,3,Color("ffc394"))
	box(0,282,640,19,Color("50405d"))
	for x in range(-64,705,64):
		draw_line(Vector2(x,282),Vector2(x+(x-320)*0.08,301),Color("282338"),2)
	box(0,296,640,2,Color("2b273e"))
	box(0,301,640,2,Color("98617c"))
	for x in range(0,640,32):
		box(x,305,30,5,Color("272641"))
	for x in [15,575]:
		box(x,304,50,4,Color("f37b69"))
		box(x+2,305,46,2,Color("ffe0a8"))
