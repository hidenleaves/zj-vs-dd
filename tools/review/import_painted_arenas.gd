extends SceneTree
# Import a set of six full paintings and two three-row ledge sheets in map order.
const OUT="res://assets/arena/painted/"
const NAMES=["neon","street","mirror","moon","falls","terminal"]
const CONTACT=[711,683,697,723,730,534]
const SPRITES=[Rect2i(46,177,1162,152),Rect2i(43,506,1171,253),Rect2i(43,927,1169,182),
	Rect2i(36,159,1183,160),Rect2i(35,580,1180,159),Rect2i(37,928,1176,155)]
func _initialize():
	var path:=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	for i in 6:
		var src:=Image.load_from_file(path.path_join(str(i)+".png"))
		print(i," ",src.get_size())
		var h:=roundi(src.get_height()*280./CONTACT[i])
		var w:=960 if i==5 else 640
		src.resize(w,h,Image.INTERPOLATE_LANCZOS)
		var bg:=src.get_region(Rect2i(0,0,w,360))
		bg.convert(Image.FORMAT_RGB8)
		if bg.save_webp(OUT+NAMES[i]+".webp",true,.94)!=OK:quit(1);return
		var sheet:=Image.load_from_file(path.path_join(str(6+i/3)+".png"))
		var strip:=sheet.get_region(SPRITES[i])
		strip.resize(440,roundi(440.*strip.get_height()/strip.get_width()),Image.INTERPOLATE_LANCZOS)
		if strip.save_webp(OUT+"ledge_%d.webp"%i,false)!=OK:quit(1);return
	var supports:=Image.load_from_file(path.path_join("8.png"))
	for j in 4:
		var post:=supports.get_region(Rect2i([46,344,638,934][j],70,278,1108))
		post.resize(60,240,Image.INTERPOLATE_LANCZOS)
		if post.save_webp(OUT+"post_%d.webp"%j,false)!=OK:quit(1);return
	quit()
