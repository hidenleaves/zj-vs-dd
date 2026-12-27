extends SceneTree
## Offline sprite compiler. Cuts the transparent drawing, anchors the support
## foot (or a small companion's visual centre), resamples on a 2x game grid.
## Usage: godot --headless --script res://tools/review/entry_atlas.gd -- cells.json id ...
## The offline JSON describes each master, output, scale, cell, sole and
## 16 rectangles [x,y,width,height,absolute_anchor_x,individual_scale].
func _initialize():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2:
		printerr("Expected an offline cells.json and at least one page name")
		quit(2)
		return
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	for id in args.slice(1):
		var spec:Dictionary=data[id]
		var source:=Image.load_from_file(spec.path)
		if source==null:quit(2);return
		source.convert(Image.FORMAT_RGBA8)
		var size:=Vector2i(int(spec.cell[0]),int(spec.cell[1]))
		var out:=Image.create_empty(size.x*4,size.y*4,false,Image.FORMAT_RGBA8)
		var bounds:=[]
		if spec.rect.size()!=16:quit(2);return
		for i in 16:
			var box:Array=spec.rect[i]
			var rect:=Rect2i(int(box[0]),int(box[1]),int(box[2]),int(box[3]))
			var tile=source.get_region(rect)
			var anchor:=float(box[4])
			var scale:=float(spec.scale)*float(box[5])
			var w:=roundi(tile.get_width()*scale)
			var h:=roundi(tile.get_height()*scale)
			var dx:=roundi(size.x*.5-(anchor-rect.position.x)*scale)
			var dy:=int(spec.sole)-h if int(spec.sole)>0 else (size.y-h)/2
			if dx<0 or dy<0 or dx+w>size.x or dy+h>size.y:
				printerr("OUTSIDE ",id," frame=",i," ",Vector4i(dx,dy,w,h))
				quit(1);return
			tile.fix_alpha_edges()
			tile.resize(w,h,Image.INTERPOLATE_LANCZOS)
			# Enforce a hard pixel edge at the target resolution. Use RGB555
			# to suppress antialias speckling while retaining the source ramps.
			for y in h:
				for x in w:
					var c:Color=tile.get_pixel(x,y)
					if c.a<.477: c=Color(0,0,0,0)
					else: c=Color(roundf(c.r*31.)/31.,roundf(c.g*31.)/31.,roundf(c.b*31.)/31.,1.)
					tile.set_pixel(x,y,c)
			out.blit_rect(tile,Rect2i(0,0,w,h),Vector2i(size.x*(i%4)+dx,size.y*(i/4)+dy))
			bounds.append([dx,dy,w,h])
		var path:String=spec.output
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if out.save_png(path)!=OK:quit(3);return
		print("COMPILED ",id," ",out.get_size()," ",bounds)
	quit()
