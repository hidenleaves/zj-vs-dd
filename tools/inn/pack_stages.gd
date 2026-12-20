extends SceneTree
# The projected backplate is visible through hand-traced windows in the scenery.
# Polygon units are half the in-game resolution, measured against the ten panoramas.
const SPLIT={room=.695,hall=.697,town=.704,path=.731,grove=.738,temple=.757,shrine=.752,vault=.733,roof=.738,cave=.73}
const WINDOWS={
 "room":[[297,23,347,23,347,29,359,29,359,43,365,43,365,29,378,29,378,23,423,23,423,84,297,84],[224,28,268,28,268,84,224,84],[449,26,472,26,472,66,449,66]],
 "hall":[[305,70,392,70,392,107,305,107],[238,71,269,71,269,97,238,97],[413,71,447,71,447,97,413,97]],
 "town":[[72,0,565,0,566,64,521,127,177,127,178,89,191,87,183,61,148,55,138,41,111,45,96,33,67,29,76,13]],
 "path":[[150,0,566,0,573,65,536,62,494,68,467,82,443,91,420,106,462,107,480,111,484,125,226,125,199,105,164,103,154,91,139,83],[507,124,518,96,542,88,563,100,553,125]],
 "grove":[[110,0,409,0,405,40,396,69,361,94,337,112,315,126,178,126,130,112,104,106,79,76,112,56,157,35]],
 "temple":[[61,0,238,0,217,31,207,66,194,99,161,88,129,71,107,98,84,87,63,54,45,51,64,30],[386,0,631,0,599,46,589,70,533,83,496,75,468,91,433,85,405,73]],
 "shrine":[[153,38,277,37,263,87,310,93,310,109,152,101],[370,37,495,36,495,104,329,111,329,99,378,88]],
 "vault":[[0,0,56,0,40,123,0,123],[102,19,168,13,168,83,143,108,109,107],[487,40,532,25,533,108,501,108,485,91],[588,0,639,0,639,124,601,124]],
 "roof":[[139,0,640,0,640,29,597,35,577,49,553,49,570,66,580,77,576,106,217,107,187,87,193,57,204,49,163,35,174,19]],
 "cave":[[17,42,95,1,138,0,141,38,91,52,76,85,39,99,26,69],[286,33,309,8,392,0,405,49,377,77,363,109,285,109],[208,84,239,53,259,62,240,94,212,97]]
}
func _initialize():
 var args=OS.get_cmdline_user_args()
 var src=args[0]
 for key in SPLIT:
  var a=Image.load_from_file(src+"/"+key+".png")
  if a==null:quit(1);return
  a.convert(Image.FORMAT_RGBA8)
  var h=roundi(a.get_height()*SPLIT[key])
  var sky=a.get_region(Rect2i(0,0,a.get_width(),h))
  var deck=a.get_region(Rect2i(0,h,a.get_width(),a.get_height()-h))
  sky.resize(1280,249,Image.INTERPOLATE_LANCZOS)
  deck.resize(1280,111,Image.INTERPOLATE_LANCZOS)
  if key=="vault" and args.size()==1:portal_from(sky)
  if key=="hall":lamp_chains(sky)
  var mid=Image.create(1280,249,false,Image.FORMAT_RGBA8)
  var far=Image.create(1280,249,false,Image.FORMAT_RGBA8)
  var edge=Image.create(1280,56,false,Image.FORMAT_RGBA8)
  var masks=[]
  for coords in WINDOWS[key]:
   var polygon=PackedVector2Array()
   for i in range(0,coords.size(),2):
    polygon.append(Vector2(coords[i]*2,coords[i+1]*2))
   masks.append(polygon)
  for y in 249:
   var last=-999
   for x in 1280:
    var p=sky.get_pixel(x,y)
    var distant=false
    for poly in masks:
     if Geometry2D.is_point_in_polygon(Vector2(x,y),poly):
      distant=true
      break
    if key=="grove" and y<168 and x<690 and (p.r>p.g*1.15 and p.r>.42 or p.r>.78 and p.g>.66):distant=false
    if key=="path" and x<482 and y<142 and (p.g>p.b*1.15 or p.g<.31):distant=false
    if key=="town" and x>870 and y<114 and p.b>p.g and p.r>p.g*1.12:distant=false
    if key=="roof" and y<89 and (x<540 or x>974) and p.r>p.b*1.12:distant=false
    if distant:
     if x-last>1:
      # Extend the unobstructed side into the occluder. Only the narrow guard band
      # is needed at the extreme camera offsets; the rest remains transparent.
      for j in range(1,mini(23,mini(x+1,(x-last+1)/2))):
       far.set_pixel(x-j,y,p.lerp(sky.get_pixel(x,y+1 if y<248 else y-1),.2))
     far.set_pixel(x,y,p)
     last=x
    else:
     mid.set_pixel(x,y,p)
     if x-last<=22:far.set_pixel(x,y,sky.get_pixel(last,y))
  pad_foliage(far)
  for x in 1280:
   var y=roundi(85-26*pow(absf(x-640)/640,5)+3*sin(x*.054))
   edge.blit_rect(deck,Rect2i(x,y,1,111-y),Vector2i(x,y-55))
   for row in range(y,111):
    if row-y<9:deck.set_pixel(x,row,deck.get_pixel(x,2*y-row-1))
    else:deck.set_pixel(x,row,Color.TRANSPARENT)
  for part in [["far",far],["mid",mid],["floor",deck],["front",edge]]:
   if part[1].save_webp("res://assets/inn/stages/"+key+"_"+part[0]+".webp",true,.96)!=OK:quit(1);return
 if args.size()>1:quit();return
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

 quit()

func portal_from(sky:Image):
 # The original mirror sampled the decoded V2 far layer at 94% quality.
 # Recreate that intermediate in memory, independently of the V3 windows.
 var original=Image.new()
 if original.load_webp_from_buffer(sky.save_webp_to_buffer(true,.94))!=OK:
  push_error("Could not rebuild the vault reflection")
  quit(1)
  return
 var portal=original.get_region(Rect2i(532,115,216,134))
 portal.convert(Image.FORMAT_RGBA8)
 portal.resize(82,82,Image.INTERPOLATE_LANCZOS)
 for y in 82:
  for x in 82:
   if Vector2(x-40.5,y-40.5).length()>40.5:portal.set_pixel(x,y,Color.TRANSPARENT)
 portal.save_webp("res://assets/inn/stages/passage.webp",false)


func lamp_chains(sky:Image):
 var strings=Image.create(160,116,false,Image.FORMAT_RGBA8)
 var anchors=[283,635,999,1261]
 for i in 4:
  var x=anchors[i]
  for y in 116:
   var width=5 if y>=83 else 9 if y>=74 else 18
   var left=sky.get_pixel(x-width-1,y)
   var right=sky.get_pixel(mini(x+width,1279),y) if i<3 else left
   for dx in range(-width,width):
    var p=sky.get_pixel(x+dx,y)
    strings.set_pixel(20+i*40+dx,y,p)
    sky.set_pixel(x+dx,y,left.lerp(right,float(dx+width)/(2*width)))
 strings.save_webp("res://assets/inn/stages/chains.webp",false)


# The moving tips may expose up to three rows above or below a canopy.
func pad_foliage(far:Image):
 var still=far.duplicate()
 for y in range(153):
  for x in 1280:
   if still.get_pixel(x,y).a>0.:continue
   for dy in [-1,1,-2,2,-3,3]:
    if y+dy>=0 and still.get_pixel(x,y+dy).a>0.:
     far.set_pixel(x,y,still.get_pixel(x,y+dy))
     break
