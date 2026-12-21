extends SceneTree
## Offline sprite import. Each entry is a crop from a reviewed transparent
## painting. Source files live outside res://, never in a game or Web pack.
const MENU := "res://assets/ui/select_fx/"
const BATTLE := "res://assets/vfx/painted/"
const WATER := "res://assets/characters/yanqiu/painted/"
var masters: String
var errors := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass the PNG master folder after --")
		quit(2)
		return
	masters = args[0]
	for folder in [MENU, BATTLE, WATER]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))

	# The atlas frame anchors are aligned by eye on the original work.
	sheet("versus", MENU, 1, Vector2i(220,144), [Rect2i(0,246,1254,824)])
	sheet("wipe", MENU, 1, Vector2i(1088,448), [Rect2i(0,0,1774,887)])
	sheet("lock", MENU, 2, Vector2i(256,88), bands([228,510,784,1072],216,639,2))
	sheet("stages", BATTLE, 2, Vector2i(576,212), bands([210,502,798],276,768,2))
	sheet("burst", BATTLE, 3, Vector2i(208,208), [
		Rect2i(12,0,493,512), Rect2i(510,0,469,512), Rect2i(988,0,548,512),
		Rect2i(0,512,509,512), Rect2i(512,512,508,512), Rect2i(1024,512,512,512)])
	sheet("banners", BATTLE, 1, Vector2i(864,192), [
		Rect2i(0,2,1536,381),Rect2i(0,392,1536,279),Rect2i(0,684,1536,306)])
	sheet("koi", WATER, 2, Vector2i(120,48), [
		Rect2i(0,1,768,282), Rect2i(768,1,768,282),
		Rect2i(0,284,768,235),Rect2i(768,284,768,235),
		Rect2i(0,520,768,256),Rect2i(768,520,768,256),
		Rect2i(0,778,768,246),Rect2i(768,778,768,246)], [26,22,22,24])
	sheet("tide", WATER, 2, Vector2i(172,160), bands([294,891],568,627,2))
	sheet("river", WATER, 1, Vector2i(544,80), [
		Rect2i(0,44,1536,192),Rect2i(0,242,1536,136),Rect2i(0,382,1536,222),
		Rect2i(0,615,1536,186),Rect2i(0,810,1536,192)], [41,60,80,73,70])
	sheet("needle", BATTLE, 1, Vector2i(232,48), bands([144,298,452,606,761,915],128,1536,1))
	sheet("sky", BATTLE, 1, Vector2i(232,400), [Rect2i(64,0,896,1536)])
	var crest := [Rect2i(0,14,754,228),Rect2i(768,14,768,228),
		Rect2i(0,253,754,228),Rect2i(768,253,768,228),
		Rect2i(0,482,735,268),Rect2i(743,482,793,268),
		Rect2i(0,755,743,260),Rect2i(760,755,776,260)]
	sheet("crest",BATTLE,2,Vector2i(288,96),crest)
	sheet("contact",BATTLE,4,Vector2i(128,128),bands([155,463,771,1085],300,313,4))
	sheet("titles",BATTLE,2,Vector2i(308,136),bands([182,490,788,1088],275,627,2))
	sheet("sword_arc",BATTLE,2,Vector2i(192,208),bands([312,936],622,627,2))
	sheet("fingers", BATTLE,1,Vector2i(32,72),[Rect2i(128,158,640,1470)])
	quit(errors)

func bands(centers: Array, height: int, width: int, columns: int) -> Array:
	var regions := []
	for cy: int in centers:
		for j in columns:
			regions.append(Rect2i(j*width, cy-height/2, width, height))
	return regions

func sheet(stem:String, folder:String, cols:int, cell:Vector2i, cuts:Array, heights:Array=[]) -> void:
	var source := Image.load_from_file(masters.path_join(stem+".png"))
	if source==null or source.detect_alpha()==Image.ALPHA_NONE:
		printerr("Missing alpha or master ",stem)
		errors+=1
		return
	var atlas := Image.create_empty(cols*cell.x,cuts.size()/cols*cell.y,false,Image.FORMAT_RGBA8)
	for i in cuts.size():
		var crop:Rect2i = cuts[i]
		if not Rect2i(Vector2i.ZERO,source.get_size()).encloses(crop):
			printerr("Outside master ",stem," ",crop)
			errors+=1
			return
		var tile := source.get_region(crop)
		tile.convert(Image.FORMAT_RGBA8)
		tile.fix_alpha_edges()
		var h:int = heights[i/cols] if heights else cell.y
		if stem=="koi": h=roundi(crop.size.y*cell.x/float(crop.size.x))
		tile.resize(cell.x,h,Image.INTERPOLATE_LANCZOS)
		var top:= (cell.y-h)/2
		if stem=="koi": top=heights[i/cols]-roundi(h*([165,403,645,893][i/cols]-crop.position.y)/float(crop.size.y))
		atlas.blit_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),Vector2i(i%cols*cell.x,i/cols*cell.y+top))
	var path := folder + stem + ".png"
	if atlas.save_png(path)!=OK:
		errors+=1
	print(path," ",atlas.get_size()," ",cuts.size()," drawings")
