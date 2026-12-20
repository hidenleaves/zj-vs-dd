extends SceneTree
## Build import-sized WebPs from the lossless originals in the accompanying art kit.
## Run with --headless --path . --script res://tools/review/bake_duel.gd -- <art>
const DEST="res://assets/ui/duel/"
const VENUE="res://assets/arena/duel/"
const SHEETS={
	"overdrive":[2,["magnet",-148],["ion",-92],["surge",-116],["wake",-70]],
	"pillars":[4,["post_tea",342],["post_jade",342],["post_stone",342],["post_rail",342]],
	"eaves_clear":[3,["lantern",32],["pennant",29],["bell",21],["jars",22],["parasol",43],["orange_tree",32]],
	"neighbors":[3,["porter_a",36],["porter_b",35],["porter_c",36],["baker",39],["cat",15],["stretch",13]],
	"messengers":[2,["crane_a",-34],["crane_b",-34],["courier_a",-32],["courier_b",-32]],
	"capacitor":[2,["gauntlet",-16],["sabatons",-16],["coil",-72],["arc_flash",-56]],
}
var source=""
var errors=0

func bake(key:String,width:int):
	var file=source.path_join(key+".png")
	if not FileAccess.file_exists(file):return
	var img=Image.load_from_file(file)
	if img==null or img.is_empty():
		errors+=1
		return
	var size=img.get_size()
	if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
	var has_alpha=img.detect_alpha()!=Image.ALPHA_NONE
	if has_alpha:img.fix_alpha_edges()
	if width>0 and img.get_width()>width:
		img.resize(width,roundi(width*size.y/float(size.x)),Image.INTERPOLATE_LANCZOS)
	if has_alpha:img.fix_alpha_edges()
	else:img.convert(Image.FORMAT_RGB8)
	if img.save_webp(DEST+key+".webp",true,.959)!=OK:errors+=1
	print(key," ",size," -> ",img.get_size()," alpha=",has_alpha)

func sheet(key:String):
	var path:=source.path_join(key+".png")
	if not FileAccess.file_exists(path):return
	var specs:Array=SHEETS[key]
	var art:=Image.load_from_file(path)
	if art==null or art.detect_alpha()==Image.ALPHA_NONE:
		errors+=1
		return
	var cell:=art.get_size()/Vector2i(specs[0],(specs.size()-1)/specs[0])
	for idx in range(specs.size()-1):
		var region:=Rect2i(Vector2i(idx%specs[0],idx/specs[0])*cell,cell)
		if key=="capacitor":
			region.position.y=0 if idx<2 else 554
			region.size.y=554 if idx<2 else art.get_height()-554
		var part:=art.get_region(region)
		var extent:=part.get_size()
		var mask:=BitMap.new()
		mask.create_from_image_alpha(part,.45)
		# Derive the crop from opaque artwork, ignoring faint transparent margin noise.
		var box:=Rect2i()
		for y in extent.y:
			for x in extent.x:
				if mask.get_bit(x,y):
					if not box.has_area():box=Rect2i(x,y,1,1)
					else:box=box.expand(Vector2i(x,y))
		if not box.has_area() or box.grow(1).intersection(Rect2i(Vector2i.ZERO,extent))!=box.grow(1):
			push_error("Check margin "+str(specs[idx+1]))
			errors+=1
			continue
		var sprite:=part.get_region(box.grow(2).intersection(Rect2i(Vector2i.ZERO,extent)))
		var dim:int=specs[idx+1][1]
		var ratio:=float(sprite.get_width())/sprite.get_height()
		var w:=-dim if dim<0 else roundi(dim*ratio)
		var h:=roundi(-dim/ratio) if dim<0 else dim
		sprite.fix_alpha_edges()
		sprite.resize(w,h,Image.INTERPOLATE_LANCZOS)
		sprite.fix_alpha_edges()
		var item:String=specs[idx+1][0]
		if sprite.save_png(VENUE+item+".png")!=OK:errors+=1
		print(item," ",box," => ",sprite.get_size())

func _initialize():
	source=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(DEST)
	DirAccess.make_dir_recursive_absolute(VENUE)
	for key in SHEETS:sheet(key)
	for row in [["mentor",592],["summit",1280],["trophy",640],["duel_sky",640],["knockout",420]]:
		bake(row[0],row[1])
	quit(int(errors!=0))
