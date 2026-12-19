extends SceneTree
# Rear deck height, visual horizon profile (11 equally spaced samples).
const CUT={
 "room":[.695,[72,74,74,72,182,177,177,170,84,70,70]],
 "hall":[.697,[84,79,78,79,80,217,81,81,81,80,80]],
 "town":[.704,[25,30,57,83,110,188,180,151,125,77,42]],
 "path":[.731,[14,23,54,164,206,211,211,191,140,125,36]],
 "grove":[.738,[31,56,140,196,205,197,186,65,43,27,30]],
 "temple":[.757,[24,57,211,90,2,0,0,161,202,157,125]],
 "shrine":[.752,[84,193,210,212,201,180,200,211,209,173,85]],
 "vault":[.733,[31,52,196,212,168,161,165,206,185,54,24]],
 "roof":[.738,[45,55,91,135,189,203,201,198,183,117,54]],
 "cave":[.73,[22,55,144,185,197,209,216,198,150,52,35]]
}
func _initialize():
 var src=OS.get_cmdline_user_args()[0]
 for key in CUT:
  if not FileAccess.file_exists(src+"/"+key+".png"):continue
  var a=Image.load_from_file(src+"/"+key+".png")
  a.convert(Image.FORMAT_RGBA8)
  var h=roundi(a.get_height()*CUT[key][0])
  var sky=a.get_region(Rect2i(0,0,a.get_width(),h))
  var deck=a.get_region(Rect2i(0,h,a.get_width(),a.get_height()-h))
  sky.resize(1280,249,Image.INTERPOLATE_LANCZOS)
  deck.resize(1280,111,Image.INTERPOLATE_LANCZOS)
  var mid=Image.create(1280,249,false,Image.FORMAT_RGBA8)
  var edge=Image.create(1280,56,false,Image.FORMAT_RGBA8)
  for x in 1280:
   var i=x/128
   var k=roundi(lerpf(CUT[key][1][i],CUT[key][1][i+1],float(x%128)/128))
   mid.blit_rect(sky,Rect2i(x,k,1,249-k),Vector2i(x,k))
   var y=roundi(85-26*pow(absf(x-640)/640,5)+3*sin(x*.054))
   edge.blit_rect(deck,Rect2i(x,y,1,111-y),Vector2i(x,y-55))
   for row in range(y,111):deck.set_pixel(x,row,deck.get_pixel(x,y-1))
  for part in [["far",sky],["mid",mid],["floor",deck],["front",edge]]:
   assert(part[1].save_webp("res://assets/inn/stages/"+key+"_"+part[0]+".webp",true,.94)==OK)
 var sheet=Image.load_from_file(src+"/props.png")
 var w=sheet.get_width()/3
 var rows=[0,402,786,sheet.get_height()]
 for i in 9:
  var r=i/3
  var tile=sheet.get_region(Rect2i(w*(i%3),rows[r],w,rows[r+1]-rows[r]))
  tile.resize(64,64,Image.INTERPOLATE_LANCZOS)
  tile.save_webp("res://assets/inn/stages/prop"+str(i)+".webp",false)
 for id in ["waiter","gate"]:
  var im=Image.load_from_file(src+"/"+id+".png")
  im.convert(Image.FORMAT_RGBA8)
  if id=="waiter":
   im.resize(192,128,Image.INTERPOLATE_LANCZOS)
   for y in 128:
    for x in 192:
     var px=im.get_pixel(x,y)
     px.a=smoothstep(.63,.88,px.a)
     im.set_pixel(x,y,px)
  else:im.resize(96,96,Image.INTERPOLATE_LANCZOS)
  im.save_webp("res://assets/inn/stages/"+id+".webp",false)
 var portal=Image.load_from_file("res://assets/inn/stages/vault_far.webp").get_region(Rect2i(532,115,216,134))
 portal.convert(Image.FORMAT_RGBA8)
 portal.resize(82,82,Image.INTERPOLATE_LANCZOS)
 for y in 82:
  for x in 82:
   if Vector2(x-40.5,y-40.5).length()>40.5:portal.set_pixel(x,y,Color.TRANSPARENT)
 portal.save_webp("res://assets/inn/stages/passage.webp",false)
 quit()
