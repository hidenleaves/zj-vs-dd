extends SceneTree
const DEST="res://assets/inn/folio/"
func _initialize():
 var dir=OS.get_cmdline_user_args()[0]+"/"
 var img=Image.load_from_file(dir+"ending.png")
 var size=img.get_size()/2
 for i in 4:
  var tile=img.get_region(Rect2i(Vector2i(i%2,i/2)*size+Vector2i(4,4),size-Vector2i(8,8)))
  tile.resize(800,450,Image.INTERPOLATE_LANCZOS)
  tile.save_webp(DEST+["moon","fan","rain","jade"][i]+".webp",true,.92)
 img=Image.load_from_file(dir+"paper.png")
 img.resize(640,360,Image.INTERPOLATE_LANCZOS)
 img.save_webp(DEST+"paper.webp",true,.92)
 for k in ["room","hall","town","path","grove","temple","shrine","roof","vault"]:
  var t=Image.load_from_file(dir+"../art/concepts/"+k+".png")
  var w=roundi(t.get_height()*1.96)
  var crop=t.get_region(Rect2i((t.get_width()-w)/2,0,w,t.get_height()))
  crop.resize(196,90,Image.INTERPOLATE_LANCZOS)
  crop.save_webp(DEST+k+".webp",true,.9)
 for hero in ["boxer","yanqiu","xuanling"]:
  var key="wander" if hero=="boxer" else hero
  img=Image.load_from_file(dir+hero+"_walk.png")
  size=img.get_size()/Vector2i(4,3)
  var sheet=Image.create(256,192,false,Image.FORMAT_RGBA8)
  for i in 12:
   var a=img.get_region(Rect2i(Vector2i(i%4,i/4)*size,size))
   a.convert(Image.FORMAT_RGBA8)
   for x in size.x:
    for y in size.y:
     if a.get_pixel(x,y).a<.58:a.set_pixel(x,y,Color.TRANSPARENT)
   a=a.get_region(a.get_used_rect())
   var h=[60,61,61,60,60,60,60,60,60,54,44,54][i]
   var w=roundi(float(h)*a.get_width()/a.get_height())
   a.resize(w,h,Image.INTERPOLATE_LANCZOS)
   sheet.blit_rect(a,Rect2i(0,0,w,h),Vector2i(i%4*64+32-w/2-[5,5,5,5,4,3,2,3,5,-4,-5,-4][i],i/4*64+62-h))
  sheet.save_webp(DEST+key+".webp",false)
  sheet.save_png(dir+key+".png")
 quit()
