extends RefCounted
## Display-only articulation. The 13/14/15 contact cells and their pivots never change.
## The three source cells below are the character's own movement sheet drawings.
const State=preload("res://scripts/combat/fighter.gd").State
const SOURCE_HIP=Vector2(169,165)
const NEAR_KNEE=Vector2(145,216)
const FAR_KNEE=Vector2(216,204)
const HIP=Vector2(160,240)
# The pivot, shoulder roll, and separate knee/ankle rotations are specified in
# the original 313px drawing. Angles are absolute, so boots can plant as knees fold.
const BUCKLE=[
 [169,165,0,0,0,0,0,0],
 [165,166,-2,-12,13,-5,4,1],
 [157,171,-5,-28,22,-14,11,3],
 [147,179,-9,-50,29,-25,15,6],
 [137,189,-14,-75,25,-36,14,10],
 [132,200,-21,-94,14,-46,8,15],
 [134,211,-27,-111,-1,-56,-3,20],
 [137,222,-33,-125,-20,-60,-20,27],
 [141,231,-37,-133,-46,-63,-36,35],
 [147,238,-42,-130,-72,-65,-54,43],
]
const FLIGHT=[
 [169,165,0,0,0,0,0,0],
 [169,168,-6,-8,-1,-13,-6,5],
 [168,175,-12,-20,-6,-26,-15,11],
 [163,183,-18,-33,-14,-43,-23,16],
 [160,190,-25,-47,-24,-60,-30,23],
 [158,198,-30,-61,-34,-72,-35,27],
 [155,202,-34,-76,-44,-79,-39,31],
 [154,207,-36,-87,-53,-84,-50,36],
 [152,212,-39,-99,-63,-84,-61,37],
 [151,217,-41,-108,-71,-78,-67,38],
]
# 313px source silhouettes. All the mechanical plates, boots, scarf and facial
# details come from the equipped character, with overlap inside each joint.
const FAR_THIGH=[156,151,190,149,247,176,237,211,224,217,206,223,174,212,157,181]
const FAR_BOOT=[199,208,246,201,248,230,286,236,281,282,215,280,203,239]
const NEAR_THIGH=[142,161,162,150,180,154,189,179,195,204,187,219,167,233,153,231,136,226,124,220,130,193,137,186]
const NEAR_BOOT=[128,215,161,223,151,243,157,282,92,286,97,250]
const COAT=[84,25,169,27,180,95,182,114,191,117,197,141,215,156,207,171,187,164,172,169,143,171,130,190,120,176,114,132,88,118,47,86]
const GLOVE=[84,134,105,108,128,111,133,126,128,145,140,148,141,173,124,191,91,198,78,172]
const PALM=[169,117,188,113,191,77,238,77,251,115,185,151]
const SCARF=[4,91,59,90,84,107,108,107,102,126,84,157,71,187,46,194,11,175]
const LOW_TORSO=[1,154,121,153,143,176,162,176,173,187,186,205,178,239,164,252,139,252,111,248,94,257,94,272,69,277,0,286]
const LOW_ARM=[83,242,94,229,108,233,119,246,143,251,175,258,184,285,107,288,75,274]
const LOW_PANTS=[138,225,156,210,189,208,213,191,243,203,249,213,258,216,288,201,309,205,309,281,184,287,167,257,132,251]
var target:CanvasItem
var atlas:Texture2D
var color:Color
var sheet_size:Vector2

static func sample(p,m)->int:
 # KO slow motion repeats the same committed pose. Never advance on display time.
 if p.state==State.KO or (p.state==State.STUN and p.fallen):
  if not p.grounded:return _air(p)
  if m.landing_art>=0:return 12+m.landing_art
  return clampi(p.KO_FALL_FRAMES-p.lock if p.state==State.KO else m.age,0,14)
 if p.state==State.RISE:return 40+clampi(10-p.lock,0,9)
 return -1
static func _air(p)->int:
 var speed:int=p.vy
 if speed<=-13:return 20
 if speed<=-4:return 21+int((speed+12)/2)
 if speed<=1:return 26+int((speed+3)/2)
 if speed<=4:return 29
 return 30+mini(4,int((speed-5)/2))

func piece(id:int,coords:Array,pivot:Vector2,origin:Vector2,degrees:float,stretch:=Vector2.ONE):
 var base:=Vector2(id%4*313,id/4*313)
 var points:=PackedVector2Array()
 var uv:=PackedVector2Array()
 var xform:=Transform2D(deg_to_rad(degrees),stretch,0.,origin)
 for n in range(0,coords.size(),2):
  var src:=Vector2(coords[n],coords[n+1])
  points.append(xform*(src-pivot))
  uv.append((base+src)/sheet_size)
 target.draw_polygon(points,PackedColorArray([color]),uv,atlas)

func boot(coords:Array,knee:Vector2,at:Vector2,angle:float,air:bool):
 var highest:=0.
 if not air:
  var feet:=[Vector2(101,274),Vector2(108,281),Vector2(145,280),Vector2(147,272)] if knee==NEAR_KNEE else [Vector2(217,252),Vector2(224,270),Vector2(273,262),Vector2(272,248)]
  for point in feet:highest=maxf(highest,(point-knee).rotated(deg_to_rad(angle)).y)
 var fy:=1. if air else clampf((281.-at.y)/maxf(highest,1.),.68,1.12)
 # Rotate the boot, then limit its sole to the stage; never move the fighter.
 var top:=at
 if not air and at.y+highest*fy>281.:top.y-=at.y+highest*fy-281.
 piece(13,coords,knee,top,angle,Vector2.ONE*fy)

func falling(key:Array,air:bool):
 var at:=Vector2(key[0],key[1])
 var twist:float=key[2]
 var hip_far:=Vector2(186,164)
 var far:=at+(hip_far-SOURCE_HIP).rotated(deg_to_rad(twist*.5))
 var next:=far+(FAR_KNEE-hip_far).rotated(deg_to_rad(key[5]))
 boot(FAR_BOOT,FAR_KNEE,next,key[6],air)
 piece(13,FAR_THIGH,hip_far,far,key[5])
 next=at+(NEAR_KNEE-SOURCE_HIP).rotated(deg_to_rad(key[3]))
 boot(NEAR_BOOT,NEAR_KNEE,next,key[4],air)
 piece(13,NEAR_THIGH,SOURCE_HIP,at,key[3])
 var scarf:=Vector2(93,113)
 var trail:=at+(scarf-SOURCE_HIP).rotated(deg_to_rad(twist))
 piece(13,SCARF,scarf,trail,twist+key[7]*(1.47 if air else 2.05))
 var far_arm:=Vector2(177,129)
 piece(13,PALM,far_arm,at+(far_arm-SOURCE_HIP).rotated(deg_to_rad(twist)),twist*.6)
 piece(13,COAT,SOURCE_HIP,at,twist)
 var shoulder:=Vector2(119,126)
 piece(13,GLOVE,shoulder,at+(shoulder-SOURCE_HIP).rotated(deg_to_rad(twist)),twist*1.12 if air else twist*1.12+minf(twist+26.,0.)*2.4)

func low(angle:float,dx:float,dy:float,shin:float,arm:float):
 var at:=HIP+Vector2(dx,dy)
 piece(14,LOW_PANTS,HIP,at,shin)
 piece(14,LOW_TORSO,HIP,at,angle)
 var socket:=Vector2(99,246)
 piece(14,LOW_ARM,socket,at+(socket-HIP).rotated(deg_to_rad(angle)),arm)

# Final push from a crouch. The toes remain planted while the brass hand
# rolls under the shoulder, then peels away on the way back to the guard.
const KNEEL_ROWS=[86,156,180,197,210,222,234,246,257,270,281,286]
const KNEEL_COLUMNS=[42,86,107,124,143,157,182,205,224,262]
var rise_frames:Dictionary={}
func rise(k:int):
 if not rise_frames.has(k):rise_frames[k]=_rise_mesh(k)
 target.draw_mesh(rise_frames[k],atlas,Transform2D.IDENTITY,color)

func _rise_mesh(k:int)->ArrayMesh:
 # Skin the crouch drawing on a shared mesh. The upper body is rigid and
 # rotates around the belt. The back heel, planted palm and boot have separate
 # ground contacts, with soft bends across the elbow, knees and ankles.
 var waist:=Vector2(142,226)
 var shift:=Vector2([5,1,0,-2,-2][k],[8,5,0,-12,-26][k])
 var lean:=deg_to_rad([-13.,-3.,0.,-6.,-12.][k])
 var body:=Transform2D(lean,waist+shift)
 var heel:=Vector2([37,13,0,-5,-12][k],0.)
 var palm:=Vector2([19,8,0,-8,-13][k],[0,0,0,-6,-20][k])
 var toe:=Vector2([18,6,0,0,0][k],0.)
 var vertices:=PackedVector2Array()
 var uvs:=PackedVector2Array()
 var indices:=PackedInt32Array()
 var cols:=KNEEL_COLUMNS.size()
 for row in KNEEL_ROWS.size():
  var y:float=KNEEL_ROWS[row]
  for col in KNEEL_COLUMNS.size():
   var x:float=KNEEL_COLUMNS[col]
   var pt:=Vector2(x,y)
   var into_hand:=smoothstep(78.,120.,x)
   var into_boot:=smoothstep(142.,189.,x)
   var d:=heel.lerp(palm,into_hand).lerp(toe,into_boot)
   var influence:=smoothstep(179.+11.*into_boot,279.,y)
   var i:=vertices.size()
   vertices.append((body*(pt-waist)).lerp(pt+d,influence))
   uvs.append((Vector2(939,939)+pt)/sheet_size)
   if row==0 or col==0:continue
   indices.append_array(PackedInt32Array([i-cols-1,i-cols,i,i-cols-1,i,i-1]))
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices
 arrays[Mesh.ARRAY_TEX_UV]=uvs
 arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 return mesh

func draw(c:CanvasItem,source:Texture2D,mark:int,shade:Color):
 target=c
 atlas=source
 color=shade
 sheet_size=source.get_size()
 if mark>=40:
  match mark:
   40:low(4.,0.,1.,-1.,3.)
   41:low(15.,-2.,2.,-2.,13.)
   42:low(29.,-4.,2.,-4.,25.)
   43:low(56.,-3.,3.,0.,59.)
   44:low(91.,-2.,6.,0.,91.)
   45,46,47,48,49:rise(mark-45)
 elif mark>=30:
  var k:=mark-30
  low(10.-2.*k,-4.+k,-25.+k*4.,-19.+k*2.,6.-k*2.)
 elif mark>=20:falling(FLIGHT[mark-20],true)
 elif mark>=10:
  match mark:
   10:low(9.,-4.,-6.,-10.,-5.)
   11:low(3.,-2.,-2.,-5.,-6.)
   12:low(0.,0.,0.,0.,0.)
   13:low(2.,1.,-2.,-2.,-2.)
   _:low(0.,0.,0.,0.,0.)
 else:falling(BUCKLE[mark],false)
 target=null
 atlas=null
