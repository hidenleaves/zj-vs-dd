extends SceneTree
# Offline packing from the three 4x4 transparent sheets and separate portrait.
const OUT="res://assets/inn/folio/"
const HEIGHTS=[
 [61,62,61,60,60,61,60,61,40,53,56,41,60,61,44,61],
 [56,59,59,55,56,56,52,56,54,46,40,44,55,55,60,46],
 [43,45,49,49,55,55,44,24,18,33,42,46,59,58,54,61]]
const ANCHORS=[
 [6,6,6,6,1,4,0,4,4,0,5,3,-2,-3,1,5],
 [0,1,2,0,-1,-5,-8,0,3,-8,-12,1,2,-6,1,2],
 [0,2,2,1,0,0,-4,0,0,0,0,0,-5,0,-5,2]]
func _initialize():
 var folder=OS.get_cmdline_user_args()[0]+"/"
 var atlas=Image.create(384,12*72,false,Image.FORMAT_RGBA8)
 for page in 3:
  var path=folder+["travel","martial","action"][page]+".png"
  if not FileAccess.file_exists(path):continue
  var img=Image.load_from_file(path)
  var size=img.get_size()/4
  for i in 16:
   var tile=img.get_region(Rect2i(Vector2i(i%4,i/4)*size,size))
   tile.convert(Image.FORMAT_RGBA8)
   for y in size.y:
    for x in size.x:
     if tile.get_pixel(x,y).a<.65:tile.set_pixel(x,y,Color.TRANSPARENT)
   tile=tile.get_region(tile.get_used_rect())
   var h=HEIGHTS[page][i]
   var w=mini(78,roundi(h*float(tile.get_width())/tile.get_height()))
   tile.resize(w,h,Image.INTERPOLATE_LANCZOS)
   atlas.blit_rect(tile,tile.get_used_rect(),Vector2i(i%4*96+48-w/2-ANCHORS[page][i],page*288+i/4*72+69-h))
 atlas.save_png(folder+"poses.png")
 atlas.save_webp(OUT+"shengui_pose.webp",false)
 if FileAccess.file_exists(folder+"portrait.png"):
  var art=Image.load_from_file(folder+"portrait.png")
  art=art.get_region(art.get_used_rect())
  art.resize(roundi(540.*art.get_width()/art.get_height()),540,Image.INTERPOLATE_LANCZOS)
  art.save_webp(OUT+"shengui.webp",true,.94)
  art.save_png(folder+"cut.png")
  var badge=art.get_region(Rect2i(353,12,210,210))
  badge.resize(108,108,Image.INTERPOLATE_LANCZOS)
  badge.save_webp(OUT+"shengui_badge.webp",false)
 quit()
