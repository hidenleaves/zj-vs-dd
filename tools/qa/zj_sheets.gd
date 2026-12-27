extends SceneTree
## Pack three original transparent source sheets. Never replace the simulation
## mask in arena/robot.webp. In particular the firing poses use separate wrists.
const ROOT="res://assets/characters/zj/"
const CELL=128
const COUNT=16
# Height in 2x drawing pixels. Stand on pivot (64,122); retain the drop of the
# hips on a loaded leg, and the gap between toe and deck on suspension frames.
const HEIGHT:=[
	108,104,108,110, 98,96,99,100, 98,96,100,89, 104,92,112,99,
	99,97,100,89, 99,86,104,99, 101,104,100,100, 97,76,42,82,
	111,111,104,111, 79,87,85,104, 103,94,99,92, 54,52,32,52]
const OFFSET:={
	5:Vector2i(-1,0),6:Vector2i(1,0),7:Vector2i(0,-3),11:Vector2i(0,-11),
	14:Vector2i(0,-3),15:Vector2i(2,-6),18:Vector2i(1,0),19:Vector2i(0,-11),
	22:Vector2i(7,0),24:Vector2i(3,0),25:Vector2i(7,0),26:Vector2i(10,0),
	27:Vector2i(4,-6),28:Vector2i(-4,0),29:Vector2i(0,-9),30:Vector2i(0,0),
	31:Vector2i(-2,0),37:Vector2i(0,-5),38:Vector2i(2,0),42:Vector2i(3,0)}
static func origin(id:int)->Vector2i:
	return Vector2i(id%8,id/8)*CELL

func _initialize():
	var sheets=OS.get_cmdline_user_args()
	if sheets.size()!=4:
		printerr("Pass chassis, actions core and volts PNGs in this order")
		quit(1)
		return
	var atlas:=Image.create_empty(CELL*8,CELL*7,false,Image.FORMAT_RGBA8)
	for set_id in 3:
		var src=Image.load_from_file(sheets[set_id])
		if src==null or src.get_size()!=Vector2i(1254,1254):quit(1);return
		src.convert(Image.FORMAT_RGBA8)
		for i in COUNT:
			var id:=set_id*COUNT+i
			var start=Vector2i(int(i%4*313.5),[0,318,625,933][i/4])
			if id==42:start.x-=9
			var cell=Rect2i(start,Vector2i(313,[318,307,308,321][i/4]))
			var im=src.get_region(cell)
			var bitmap:=BitMap.new()
			bitmap.create_from_image_alpha(im,.57)
			var r=Rect2i()
			for poly in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO,im.get_size()),.5):
				if poly.size()<7:continue
				var bounds:=Rect2i(poly[0],Vector2i.ONE)
				for pt in poly:bounds=bounds.expand(pt)
				if bounds.get_area()>r.get_area():r=bounds
			if r.get_area()<5000:
				printerr("Missing pose ",id)
				quit(1)
				return
			im=im.get_region(r)
			var h:int=HEIGHT[id]
			var w:=roundi(float(r.size.x)*h/r.size.y)
			im.resize(w,h,Image.INTERPOLATE_LANCZOS)
			# Alpha is binary in the game. Discard the matte and any isolated dust.
			for y in h:
				for x in w:
					var c=im.get_pixel(x,y)
					if c.a<.72:
						im.set_pixel(x,y,Color(0,0,0,0))
					else:
						im.set_pixel(x,y,Color(c,1))
			var offset=Vector2i(64-w/2,122-h)+OFFSET.get(id,Vector2i.ZERO)
			if id>=44:offset.y=64-h/2
			if offset.x<0 or offset.x+w>CELL or offset.y<0 or offset.y+h>CELL:
				printerr("Sprite overlap ",id)
				quit(1)
				return
			atlas.blit_rect(im,Rect2i(0,0,w,h),origin(id)+offset)
			if id>=44:print("hardware ",id," ",Rect2i(offset.x,offset.y,w,h))
	# Cuffs on poses with an extended piston. The fist and toe are separate
	# sprites in these six poses, so there is never a third hand or foot.
	var sockets:={
		24:[Rect2i(90,38,38,33)],
		25:[Rect2i(94,0,34,49)],
		26:[Rect2i(91,35,37,66)],
		27:[Rect2i(89,41,39,37),Rect2i(78,90,50,38)],
		42:[Rect2i(87,31,41,42)],
		43:[Rect2i(88,38,40,41)],
		23:[Rect2i(81,54,47,23),Rect2i(91,48,37,6)]}
	for j in sockets.size():
		var id:int=sockets.keys()[j]
		var piece:=atlas.get_region(Rect2i(origin(id),Vector2i(CELL,CELL)))
		for area in sockets[id]:piece.fill_rect(area,Color(0,0,0,0))
		atlas.blit_rect(piece,Rect2i(Vector2i.ZERO,piece.get_size()),origin(48+j))
	var err:=atlas.save_png(ROOT+"chassis.png")
	if err!=OK:quit(1);return
	var fx:=Image.load_from_file(sheets[3])
	if not fx or fx.get_size()!=Vector2i(1254,1254):quit(1);return
	fx.convert(Image.FORMAT_RGBA8)
	# Individual cells have different centres. Gutters keep neighbouring
	# flashes out of the draw when the turbine rotates behind the pilot.
	var tiles:=Image.create_empty(640,640,false,Image.FORMAT_RGBA8)
	var cuts:=[Rect2i(26,174,604,302),Rect2i(682,133,530,371),
		Rect2i(33,660,570,514),Rect2i(623,730,627,366)]
	for i in cuts.size():
		var piece=fx.get_region(cuts[i])
		piece.fix_alpha_edges()
		piece.resize(312,312,Image.INTERPOLATE_LANCZOS)
		tiles.blit_rect(piece,Rect2i(0,0,312,312),Vector2i(i%2*320+4,i/2*320+4))
	quit(int(tiles.save_png(ROOT+"volts.png")!=OK))
