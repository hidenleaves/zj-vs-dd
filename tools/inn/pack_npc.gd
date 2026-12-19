extends SceneTree
const HEIGHT={host=59,guest=61,trader=58,child=44,monk=60}
func _initialize():
 var folder=OS.get_cmdline_user_args()[0]
 var proof=Image.create(384,320,false,Image.FORMAT_RGBA8)
 proof.fill(Color("505764"))
 var row=0
 for id in HEIGHT:
  var path=folder+"/source/"+id+".png"
  if not FileAccess.file_exists(path):continue
  var sheet=Image.load_from_file(path)
  sheet.convert(Image.FORMAT_RGBA8)
  var cell=sheet.get_size()/Vector2i(3,2)
  var atlas=Image.create(384,64,false,Image.FORMAT_RGBA8)
  var frames=[]
  var tallest=0
  for j in 6:
   var frame=sheet.get_region(Rect2i(Vector2i(j%3,j/3)*cell,cell))
   for y in cell.y:
    for x in cell.x:
     if frame.get_pixel(x,y).a<.55:frame.set_pixel(x,y,Color.TRANSPARENT)
   var bounds=frame.get_used_rect()
   print(id,j,bounds)
   if bounds.size.y==0:quit(1);return
   tallest=maxi(tallest,bounds.size.y)
   frames.append(frame.get_region(bounds))
  for j in 6:
   var frame:Image=frames[j]
   var h=HEIGHT[id]
   if id=="monk":h=roundi(h*float(frame.get_height())/tallest)
   var w=roundi(frame.get_width()*float(h)/frame.get_height())
   frame.resize(w,h,Image.INTERPOLATE_LANCZOS)
   var left=w
   var right=0
   for y in range(h-5,h):
    for x in w:
     if frame.get_pixel(x,y).a>.55:
      left=mini(x,left)
      right=maxi(x,right)
   var anchor=(left+right)/2
   var start=clampi(32-anchor,0,64-w)
   assert(w<=64)
   atlas.blit_rect(frame,Rect2i(0,0,w,h),Vector2i(j*64+start,62-h))
  atlas.save_webp("res://assets/inn/npc/"+id+".webp",false)
  proof.blend_rect(atlas,Rect2i(0,0,384,64),Vector2i(0,row*64))
  row+=1
 proof.resize(768,640,Image.INTERPOLATE_NEAREST)
 proof.save_png(folder+"/proof.png")
 quit()
