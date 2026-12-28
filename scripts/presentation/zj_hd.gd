extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
# External HQ trial. All clips are read-only and use the match clock.
static var images:Array[Texture2D]=[]
static var sheets:Dictionary={}
const IDLE=[0,1,2,5,3,6,4,7,8,9,10,11,12,13,14,15,16,17,18,19]
# Private presentation history. This is updated only after ticks that advanced.
const RAIL=&"_machine_sheet"
static func observe(p,tick:int):
 if not Engine.has_meta("hd_action_sheets") or p.kind!=0 or p.spirit:return
 var old=p.get_meta(RAIL,[-1,-1,0,0,0,1])
 if tick==old[0]:return
 var mode=4 if p.state==p.State.DASH else 3 if not p.grounded else 2 if p.state==p.State.FREE and p.moving else 1 if p.state==p.State.FREE else 0
 var age=old[2]+1 if old[1]==mode else 0
 var route=old[3] if age>0 else old[1]
 var phase=old[4]
 if mode==2:
  if old[1]!=2:phase=20
  elif old[5]!=p.visual_facing:
   var track=posmod(phase+1,14)
   phase=posmod(12-track,14)+(14 if phase<14 else 0)
  else:phase=posmod(phase+1,28)
 p.set_meta(RAIL,[tick,mode,age,route,phase,p.visual_facing])
static func index(p,tick:int,pose:int)->int:
 if pose<0:return -1
 var s=p.get_meta(RAIL,[-1,-1,0,-1,posmod(tick,28),p.visual_facing])
 if p.state==p.State.DASH:
  return (65 if p.direction==p.face else 73)+clampi(6-p.dash,0,6)
 if p.state!=p.State.FREE:return -1
 if not p.grounded:
  return 48+[1,2,2,58,4,4,5,5,6,6,7,7,8,8,8,8,9,9,9,9,10,10,10,11,11,11,12,12][clampi(p.vy+13,0,27)]
 if p.moving and pose in [4,5,6,10,11,16,17,18,7,19]:
  if s[1]==2 and s[2]<8 and s[3]==1:return 80+s[2]
  return 20+s[4]
 if pose>3 or p.moving:return -1
 if s[1]==1:
  if s[3]==3 and s[2]<6:return [61,61,62,62,63,63][s[2]]
  if s[3]==2 and s[2]<8:
   if posmod(s[4],14) in [4,5,6,7,8,9]:return [112,113,114,115,116,117,118,119][s[2]]
   return 88+s[2]
  if s[3]==4 and s[2]<4:return [92,93,94,95][s[2]]
 return IDLE[posmod(tick,80)/4]
static func facing(p)->int:
 if Engine.has_meta(&"hd_action_sheets") and p.state==p.State.DASH and p.direction!=p.face:return p.face
 return p.visual_facing
static func page(p,tick:int,pose:int)->Texture2D:
 if not Engine.has_meta(&"hd_action_sheets"):return null
 var i=index(p,tick,pose)
 if i<0:return null
 var bank=5 if i>=112 else 4 if i>=104 else 3 if i>=96 else 2 if i>=48 else 1 if i>=20 else 0
 if not sheets.has(bank):
  var raw=Sheets.image(Sheets.ROOT+"/ZJHD/"+["idle","march21","airslide21","joint25","cushion26","plant30_atlas"][bank]+".png")
  if not raw or raw.get_size()!=[Vector2i(1440,1152),Vector2i(2352,1152),Vector2i(2016,2304),Vector2i(1344,576),Vector2i(1344,576),Vector2i(1344,576)][bank]:return null
  raw.generate_mipmaps()
  var tex=ImageTexture.create_from_image(raw)
  sheets[bank]=tex
  images.append(tex)
  Sheets.track(tex,sheets,[bank],images)
 Sheets.use(sheets[bank])
 return sheets[bank]
static func rect(p,tick:int,pose:int)->Rect2:
 var i=index(p,tick,pose)
 if i>=112:
  return Rect2((i-112)%4*336,(i-112)/4*288,336,288)
 if i>=104:
  return Rect2((i-104)%4*336,(i-104)/4*288,336,288)
 if i>=96:
  return Rect2((i-96)%4*336,(i-96)/4*288,336,288)
 if i>=48:
  var s=i-48
  return Rect2(s%6*336,s/6*288,336,288)
 if i>=20:
  var s=i-20
  return Rect2(s%7*336,s/7*288,336,288)
 return Rect2(i%5*288,i/5*288,288,288)
static func dest(p,tick:int,pose:int)->Rect2:
 if index(p,tick,pose)>=20:return Rect2(-168./4.5,-61,336./4.5,64.)
 return Rect2(-32,-61,64,64)
