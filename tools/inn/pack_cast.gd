extends SceneTree
## Export only display art. Adventure opponents keep their unaltered Duel profiles
## and collision masks. Usage: godot --headless -s tools/inn/pack_cast.gd -- <sources>
const TARGET="res://assets/inn/scroll/"
const CELL=Vector2i(192,144)
const ROOT=Vector2i(96,138)
var src:String
var proof:String

func _initialize():
	var args=OS.get_cmdline_user_args()
	src=args[0].trim_suffix("/")+"/"
	proof=src.trim_suffix("/").get_base_dir()+"/export/"
	DirAccess.make_dir_recursive_absolute(TARGET)
	DirAccess.make_dir_recursive_absolute(proof)
	if args.size()==1 or args.has("watchman"):watchman()
	if args.size()==1 or args.has("verdict"):verdict()
	if args.size()==1 or args.has("faces"):faces()
	if args.size()==1 or args.has("civilians"):civilians()
	if args.size()==1 or args.has("hollow"):bell()
	if args.size()==1 or args.has("stray"):stray()
	if args.size()==1 or args.has("undertow"):undertow()
	if args.size()==1 or args.has("sketches"):sketches()
	if args.size()==1 or args.has("host"):host()
	if args.size()==1 or args.has("guest"):guest()
	quit()

func source(id:String)->Image:
	var im=Image.load_from_file(src+id+".png")
	assert(im!=null,id)
	im.convert(Image.FORMAT_RGBA8)
	return im

func output(id:String,im:Image,lossy:=false):
	assert(im.save_webp(TARGET+id+".webp",lossy,.951)==OK)
	assert(im.save_png(proof+id+".png")==OK)

func clean(im:Image,threshold:=.57)->Image:
	for y in im.get_height():
		for x in im.get_width():
			var pixel=im.get_pixel(x,y)
			if pixel.a<threshold:im.set_pixel(x,y,Color.TRANSPARENT)
			elif pixel.a>.9:
				pixel.a=1.
				im.set_pixel(x,y,pixel)
	var bounds=im.get_used_rect()
	assert(bounds.has_area())
	im=im.get_region(bounds)
	im.fix_alpha_edges()
	return im

func watchman():
	# Four inhalation poses, eight steps, guard, hit, take-off, fall and
	# twelve battle drawings. The pressure arm uses the actual stroke endpoint.
	var wait=source("watchman")
	var strike=source("hammer")
	var atlas=Image.create(768,1008,false,Image.FORMAT_RGBA8)
	var h=[55,55,56,56,51,50,50,50,51,50,50,49,49,49,52,52,54,51,46,58,48,49,53,46,49,27,44,43]
	var pivot=[0,0,0,0,-2,0,0,-2,0,-2,1,0,0,2,0,1,1,-6,-5,-2,0,-6,0,-3,1,0,0,-2]
	for i in 28:
		var part:Image
		if i<16:
			var rows=[0,319,620,905,1246]
			var row=i/4
			part=wait.get_region(Rect2i(i%4*315,rows[row],315,rows[row+1]-rows[row]))
		else:
			var col=int(i%4)
			var x=[0,380,783,1150,1536]
			part=strike.get_region(Rect2i(x[col],(i-16)/4*341,x[col+1]-x[col],341))
		part=clean(part)
		var height:int=h[i]*2
		var width=roundi(float(part.get_width())*height/part.get_height())
		part.resize(width,height,Image.INTERPOLATE_LANCZOS)
		var px=width/2+2*pivot[i]
		var dest=ROOT-Vector2i(px,height)
		assert(dest.x>=1 and dest.x+width<=191)
		atlas.blit_rect(part,Rect2i(Vector2i.ZERO,part.get_size()),dest+Vector2i(i%4,i/4)*CELL)
	output("watchman",atlas)
	var arm=clean(strike.get_region(Rect2i(670,115,108,63)))
	arm.resize(46,24,Image.INTERPOLATE_LANCZOS)
	output("piston",arm)

func verdict():
	var src_ui=source("verdict")
	for i in 5:
		var part:Image
		if i<2:
			part=src_ui.get_region(Rect2i(0,i*393,1254,373))
		else:
			part=src_ui.get_region(Rect2i((i-2)*418,755,418,499))
		part=clean(part,.35)
		if i<2:part.resize(640,178 if i==0 else 148,Image.INTERPOLATE_LANCZOS)
		else:part.resize(104,104,Image.INTERPOLATE_LANCZOS)
		output(["cranes","embers","clock","folded","eclipsed"][i],part)

# Named images can be replaced individually. The badge always uses the same
# portrait as the encounter, with an independently sampled HUD resolution.
const ROSTER={
	"eclipse":["sleep","trial","guard",""],
	"riverfolk":["","guest","trader","child"],
	"wanderers":["monk","girl","boxer","bell"],
	"afterglow":["","kite","","help"],
	"oath":["reader","lead","","sword"],
	"witnesses":["teller","qian","host","host_echo"],
	"plain":["fan","cup","return",""],
	"companions":["dry","offered","knotted","worry"],
	"waving":["shade","smile","startled","trace"]
}
const BADGE={
	"trial":[.46,.31,.58],"guard":[.66,.43,.62],"shade":[.68,.39,.61],
	"boxer":[.67,.32,.58],"bell":[.65,.35,.65],"fan":[.59,.284,.56]
}
func faces():
	for name in ROSTER:
		var page=source(name)
		var size=page.get_size()/2
		for i in 4:
			var key=ROSTER[name][i]
			if not key:continue
			var cell=Rect2i(Vector2i(i%2,i/2)*size,size)
			if name=="companions" or name=="waving":
				var xs=[0,616,1254] if name=="companions" else [0,626,1254]
				var ys=[0,617,1254]
				cell=Rect2i(xs[i%2],ys[i/2],xs[i%2+1]-xs[i%2],ys[i/2+1]-ys[i/2])
				if name=="waving" and i>1:cell.size.y-=9
			var part=clean(page.get_region(cell),.41 if name in ["companions","waving"] else .34)
			cover(key,part)

func cover(key:String,im:Image):
	if key in BADGE:
		var face=BADGE[key]
		var w=im.get_width()
		var h=im.get_height()
		var d=roundi(h*face[2])
		var x=clampi(roundi(w*face[0])-d/2,0,w-d)
		var y=clampi(roundi(h*face[1])-d/2,0,h-d)
		var badge=im.get_region(Rect2i(x,y,d,d))
		badge.resize(72,68,Image.INTERPOLATE_LANCZOS)
		badge.flip_x()
		output("seal_"+key,badge)
	var width=560 if key=="fan" else 346
	im.resize(width,roundi(float(im.get_height())*width/im.get_width()),Image.INTERPOLATE_LANCZOS)
	output("speaker_"+key,im,true)

func civilians():
	for tag in ["account","xu_teller","sweeper","frost","host_fan","dry"]:
		var page=source(tag)
		var board=Image.create(576,288,false,Image.FORMAT_RGBA8)
		for i in 6:
			var at=Vector2i(i%3,i/3)
			var box=Rect2i(at*512,Vector2i(512,512))
			if tag=="frost":
				if i==4:box.size.x-=12
				if i==5:box.position.x-=12
			if tag=="account" and i==5:box.size.x=392
			if tag=="xu_teller" and i==3:box.size.x=351
			var npc=clean(page.get_region(box),.68)
			var target=124. if tag=="account" else 121. if tag=="xu_teller" else 118.
			var ratio=target/488.
			var pivot=0
			if tag=="dry":
				ratio=114./476.
				pivot=[0,0,0,0,2,3][i]
			if tag=="frost":ratio=94./456.
			if tag=="host_fan":ratio=124./494.
			if tag=="host_fan":pivot=[0,0,0,0,2,0][i]
			if tag=="sweeper":pivot=[0,4,9,3,4,4][i]
			if tag=="account":pivot=[-4,-4,-4,-5,-7,-6][i]
			if tag=="xu_teller":pivot=[1,2,-2,2,-10,0][i]
			var h=roundi(npc.get_height()*ratio)
			var w=roundi(npc.get_width()*ratio)
			npc.resize(w,h,Image.INTERPOLATE_LANCZOS)
			var dst=at*CELL+ROOT-Vector2i(w/2-pivot,h)
			board.blit_rect(npc,Rect2i(0,0,w,h),dst)
		output({"account":"host","sweeper":"qian","xu_teller":"board","frost":"frost","host_fan":"offering","dry":"dry"}[tag],board)
	var giant=clean(source("shouye"),.63)
	var bust=giant.get_region(Rect2i(5,0,925,735))
	bust.resize(380,302,Image.INTERPOLATE_LANCZOS)
	output("speaker_shouye",bust,true)
	giant.resize(186,282,Image.INTERPOLATE_LANCZOS)
	output("shouye",giant)

func bell():
	var im=clean(source("hollow"),.68)
	im.resize(257,205,Image.INTERPOLATE_LANCZOS)
	output("hollow",im)

# The cloth-wrapped leg and the diffuse leg have different silhouettes. Use
# stride centres, not the changing frame bounds, to register both feet.
func stray():
	var sheet=Image.create(768,1152,false,Image.FORMAT_RGBA8)
	var h=[56,57,58,59,56,55,56,55,55,55,55,55,53,52,43,46,
		54,52,42,53,57,52,37,37,44,29,42,47,56,52,44,36]
	var x=[0,0,0,0,0,1,1,1,1,2,0,0,0,-3,0,1,
		0,6,5,5,0,6,3,5,-3,0,0,3,0,4,10,5]
	for tag in ["papier","paper_strikes"]:
		var source_img=source(tag)
		for i in 16:
			var cx=i%4
			var cy=i/4
			var bound=Rect2i(roundi(cx*313.5),roundi(cy*313.5),313,313)
			var index=i if tag=="papier" else i+16
			var frame=clean(source_img.get_region(bound),.56)
			var height=h[index]*2
			var width=roundi(float(height)*frame.get_width()/frame.get_height())
			frame.resize(width,height,Image.INTERPOLATE_LANCZOS)
			var shift=ROOT+Vector2i(x[index]*2-width/2,-height)
			assert(shift.x>=2 and shift.x+width<191 and shift.y>=1)
			var dst=Vector2i(cx,index/4)*CELL+shift
			sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,frame.get_size()),dst)
	output("stray",sheet)
func undertow():
	var layers=source("undertow")
	var rail=Image.create(1056,928,false,Image.FORMAT_RGBA8)
	for i in 3:
		var limits=[170,367,806,1232]
		var im=layers.get_region(Rect2i(0,limits[i],1254,limits[i+1]-limits[i]))
		for y in im.get_height():
			for x in im.get_width():
				var p=im.get_pixel(x,y)
				if p.a<.038:im.set_pixel(x,y,Color.TRANSPARENT)
		im=im.get_region(im.get_used_rect())
		im.fix_alpha_edges()
		var h=[114,310,354][i]
		im.resize(1056,h,Image.INTERPOLATE_LANCZOS)
		rail.blit_rect(im,Rect2i(0,0,1056,h),Vector2i(0,[4,143,508][i]))
	output("undertow",rail)
func sketches():
	var art=source("sketches")
	var atlas=Image.create(768,768,false,Image.FORMAT_RGBA8)
	for i in 16:
		var x=i%4
		var y=i/4
		var cuts=[0,315,624,922,1254]
		var rows=[0,322,624,930,1254]
		var box=Rect2i(cuts[x],rows[y],cuts[x+1]-cuts[x],rows[y+1]-rows[y])
		var cut=art.get_region(box)
		if i==9:
			# The left ear, middle mouth and right eye must match the temple.
			cut=Image.create(326,170,false,Image.FORMAT_RGBA8)
			for head in 3:
				var start=[316,425,518,617]
				var at=[0,2,1][head]
				cut.blit_rect(art,Rect2i(start[head],691,start[head+1]-start[head],170),Vector2i([0,112,219][at],0))
		var pic=clean(cut,.29)
		var scale=180./maxf(pic.get_width(),pic.get_height())
		var size=Vector2i(roundi(pic.get_width()*scale),roundi(pic.get_height()*scale))
		pic.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		var dest=Vector2i(x,y)*192+(Vector2i(192,192)-size)/2
		atlas.blit_rect(pic,Rect2i(Vector2i.ZERO,size),dest)
		pic.save_png(proof+"sketches_%02d.png"%i)
	output("sketches",atlas)

# Register the stool and feet, rather than the changing arm silhouette.
func host():
	var tree=clean(source("oldplum"),.5)
	tree.resize(480,270,Image.INTERPOLATE_LANCZOS)
	output("oldplum",tree,true)
	var raw=source("waiting")
	var atlas=Image.create(576,288,false,Image.FORMAT_RGBA8)
	for i in 6:
		var at=Vector2i(i%3,i/3)
		var frame=raw.get_region(Rect2i(at*512,Vector2i(512,512)))
		for y in 512:
			for x in 512:
				if frame.get_pixel(x,y).a<.5:frame.set_pixel(x,y,Color.TRANSPARENT)
		frame.fix_alpha_edges()
		frame.resize(108,108,Image.INTERPOLATE_LANCZOS)
		var dest=at*CELL+ROOT-Vector2i(60,104)
		atlas.blit_rect(frame,Rect2i(0,0,108,108),dest)
	output("waiting",atlas)
	var rise=source("risefan")
	var transfer=source("passing")
	var board=Image.create(576,432,false,Image.FORMAT_RGBA8)
	for i in 9:
		var at=Vector2i(i%3,i/3)
		var frame:Image
		if i<6:frame=clean(rise.get_region(Rect2i(at*512,Vector2i(512,512))),.54)
		else:
			var d=transfer.get_width()/3
			frame=clean(transfer.get_region(Rect2i(d*(i-6),0,d,transfer.get_height())),.54)
		var h=[98,99,99,107,118,123,109,111,115][i]
		var w=roundi(frame.get_width()*float(h)/frame.get_height())
		frame.resize(w,h,Image.INTERPOLATE_LANCZOS)
		var dst=at*CELL+ROOT+Vector2i(26-w,-h)
		board.blit_rect(frame,Rect2i(0,0,w,h),dst)
	output("risefan",board)

func guest():
	var sheet=source("paperwalk")
	var atlas=Image.create(288,192,false,Image.FORMAT_RGBA8)
	for i in 6:
		var at=Vector2i(i%3,i/3)
		var tile=clean(sheet.get_region(Rect2i(at*512,Vector2i(512,512))),.42)
		var h=[80,81,79,81,83,83][i]
		var w=roundi(tile.get_width()*float(h)/tile.get_height())
		var x=[0,1,0,0,-5,-5][i]
		tile.resize(w,h,Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(tile,Rect2i(0,0,w,h),at*96+Vector2i(48-w/2+x,89-h))
	output("paperwalk",atlas)
