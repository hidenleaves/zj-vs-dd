extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
# Offline lookdev overlay. Coordinates still come from YanqiuMotion.
const SIZE:=Vector2(96,104)
const BANK={&"idle":[0,18], &"play":[18,24], &"run":[42,72], &"start":[114,6], &"stop":[120,6], &"turn":[126,12], &"guard":[162,12], &"block":[174,6], &"jump":[222,24], &"land":[246,8], &"dash":[254,14], &"air_kick":[270,36], &"attack_1":[306,12], &"attack_2":[318,14], &"attack_3":[332,14], &"attack_4":[346,14], &"attack_5":[360,18], &"hurt":[402,12], &"fly":[414,12], &"down":[438,12], &"rise":[450,13], &"ko":[463,17]}
const MOVE_PAGES=["ih06-chase-art","ih06-rise-art","ih06-descent-art","ih06-change-art","ih07-settle-art-ih08r3","ih08-defend-r3","ih07-chain-ih08r3","ih07-pivot-art","ih10-up","ih10-step","ih11-air","ih11-ground","ih12-chain0","ih15-ink1","ih15-ink2","ih15-ink3","ih13-respond","ih13-contact","ih13-lift","ih13-loss","ih16-brake"]
const PAGE_COUNTS=[24,24,24,24,24,24,24,12,24,24,24,12,24,24,24,24,24,24,12,18,6]
static var images:Array[Texture2D]=[]
static var frames:Dictionary={}
# Slots 18..23 are six independent in-betweens. Pose time remains the native clock.
const PLAY_FIRST := [0,0,0,1,1,18,2,19,19,3,3,20,21,4,4,5,5,22,6,6,23,7,7,7,8,8,8]
# Five native attack clips share a visual-only suspended brush.
# Local x points toward the opponent. Angles are relative to a downward nib.
const SWINGS=[&"attack_1",&"attack_2",&"attack_3",&"attack_4",&"attack_5"]
const ATTACK_CLOCK=&"_ih12_clock"
const PREV_QUILL=&"_ih12_quill"
const RELAY=&"_ih12_link"
const ACTIVE_AT=[5,6,7,7,10]
const QUILL=[
 [[0,-44.,-29.,.29],[1,-35.,-27.,-.16],[2,-15.,-24.,-.65],[3,9.,-24.,-1.12],[4,29.,-26.,-1.43],[5,42.,-29.,-1.59],[6,43.,-30.,-1.66],[7,42.,-31.,-1.69],[8,40.,-32.,-1.72],[10,29.,-37.,-1.48],[12,8.,-42.,-1.14],[14,-20.,-41.,-.56],[16,-40.,-32.,.11],[17,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-37.,-30.,.06],[2,-25.,-28.,-.31],[3,-8.,-22.,-.9],[4,13.,-19.,-1.33],[5,34.,-21.,-1.68],[6,47.,-26.,-1.91],[7,49.,-29.,-2.02],[8,50.,-32.,-2.12],[9,48.,-35.,-2.21],[10,44.,-38.,-2.25],[12,35.,-43.,-1.98],[14,19.,-48.,-1.53],[16,-10.,-44.,-.92],[18,-34.,-36.,-.19],[20,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-38.,-26.,-.15],[2,-26.,-23.,-.52],[3,-13.,-19.,-.89],[4,4.,-16.,-1.21],[5,22.,-14.,-1.49],[6,39.,-16.,-1.81],[7,51.,-22.,-2.09],[8,54.,-27.,-2.22],[9,56.,-34.,-2.39],[10,55.,-40.,-2.53],[11,52.,-46.,-2.60],[13,42.,-51.,-2.53],[15,30.,-54.,-2.16],[17,12.,-54.,-1.66],[19,-13.,-50.,-.87],[21,-34.,-38.,-.16],[23,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-39.,-32.,.05],[2,-28.,-36.,-.38],[3,-13.,-38.,-.89],[4,5.,-38.,-1.34],[5,24.,-34.,-1.63],[6,41.,-30.,-1.78],[7,50.,-29.,-1.77],[8,51.,-29.,-1.69],[9,51.,-30.,-1.62],[10,50.,-31.,-1.54],[11,48.,-32.,-1.5],[13,41.,-35.,-1.35],[15,31.,-39.,-1.16],[17,13.,-41.,-.94],[19,-9.,-41.,-.61],[21,-29.,-38.,-.13],[23,-42.,-32.,.21],[24,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-39.,-36.,.22],[2,-30.,-45.,.09],[3,-18.,-54.,-.15],[4,-3.,-60.,-.36],[5,14.,-64.,-.41],[6,28.,-63.,-.36],[7,40.,-58.,-.22],[8,45.,-49.,-.13],[9,47.,-36.,-.04],[10,47.,-22.,0.],[11,47.,-22.,0.],[12,47.,-22.,0.],[13,47.,-22.,0.],[14,47.,-23.,.05],[16,46.,-25.,.11],[18,42.,-30.,.26],[20,34.,-35.,.53],[22,21.,-40.,.91],[24,3.,-43.,1.27],[26,-17.,-43.,1.11],[28,-34.,-38.,.79],[30,-42.,-32.,.48],[32,-44.,-29.,.29]]]
const LINKS=[
 [],
 [[0,0.,0.,0.],[1,-5.,-3.,-.14],[2,-12.,-3.,-.16],[3,-14.,2.,-.03],[4,-9.,7.,.18],[5,-3.,7.,.09]],
 [[0,0.,0.,0.],[1,-4.,-1.,-.02],[2,-10.,2.,.1],[3,-17.,6.,.24],[4,-18.,14.,.4],[5,-9.,16.,.53],[6,-4.,12.,.33]],
 [[0,0.,0.,0.],[1,-5.,-3.,-.02],[2,-13.,-6.,.13],[3,-19.,-6.,.32],[4,-19.,-3.,.52],[5,-13.,2.,.61],[6,-7.,5.,.71]],
 [[0,0.,0.,0.],[1,-5.,-4.,.18],[2,-10.,-10.,.33],[3,-16.,-18.,.54],[4,-19.,-24.,.7],[5,-16.,-30.,.82],[6,-11.,-32.,1.04],[7,-6.,-28.,1.22]]]
static func turn_key(row)->Vector3:
 return Vector3(row[1],row[2],row[3])
static func normal_age(m)->int:
 return int(m.get_meta(ATTACK_CLOCK)) if m is Object and m.has_meta(ATTACK_CLOCK) else m.time+1
# Short-spacing brushwork. Aim is sampled at the press of each attack and kept
# while either actor recoils. Only the presentation remembers it.
const SHORT_RANGE=&"_ih15_range"
const TRACES=[
 [[0,-44.,-29.,.29],[1,-36.,-26.,.14],[2,-20.,-24.,-.09],[3,-2.,-22.,-.43],[4,13.,-24.,-.43],[5,21.,-29.,-.14],[6,22.,-31.,-.11],[7,23.,-33.,-.10],[8,24.,-35.,-.10],[10,19.,-39.,-.42],[12,5.,-43.,-.61],[14,-20.,-41.,-.41],[16,-40.,-32.,.12],[17,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-38.,-26.,.14],[2,-24.,-25.,-.18],[3,-8.,-21.,-.53],[4,5.,-22.,-.86],[5,17.,-28.,-.41],[6,24.,-32.,-.08],[7,25.,-35.,-.03],[8,26.,-38.,.01],[9,27.,-41.,.01],[10,28.,-43.,-.04],[12,20.,-48.,-.24],[14,8.,-50.,-.41],[16,-14.,-47.,-.54],[18,-34.,-36.,-.16],[20,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-39.,-27.,.07],[2,-27.,-23.,-.25],[3,-13.,-19.,-.68],[4,0.,-15.,-1.09],[5,10.,-16.,-1.57],[6,19.,-22.,-2.32],[7,27.,-30.,-2.88],[8,29.,-36.,-2.98],[9,30.,-41.,-3.04],[10,30.,-45.,-3.07],[11,29.,-49.,-3.08],[13,23.,-54.,-2.89],[15,11.,-56.,-2.40],[17,-3.,-55.,-1.82],[19,-20.,-48.,-.94],[21,-36.,-38.,-.12],[23,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-39.,-32.,.04],[2,-28.,-36.,-.37],[3,-14.,-38.,-.83],[4,2.,-37.,-1.31],[5,16.,-33.,-1.98],[6,25.,-30.,-2.59],[7,30.,-28.,-2.93],[8,31.,-28.,-2.99],[9,32.,-28.,-3.04],[10,32.,-29.,-3.03],[11,32.,-30.,-2.98],[13,29.,-33.,-2.75],[15,19.,-37.,-2.28],[17,6.,-41.,-1.70],[19,-10.,-41.,-.93],[21,-29.,-38.,-.22],[23,-42.,-32.,.19],[24,-44.,-29.,.29]],
 [[0,-44.,-29.,.29],[1,-39.,-36.,.22],[2,-30.,-45.,.09],[3,-18.,-54.,-.15],[4,-3.,-60.,-.36],[5,10.,-64.,-.41],[6,20.,-63.,-.36],[7,27.,-58.,-.20],[8,30.,-49.,-.06],[9,30.,-36.,.04],[10,30.,-22.,.09],[11,30.,-22.,.09],[12,30.,-22.,.09],[13,30.,-22.,.09],[14,30.,-23.,.11],[16,29.,-25.,.17],[18,26.,-30.,.33],[20,20.,-35.,.53],[22,13.,-40.,.91],[24,1.,-43.,1.27],[26,-17.,-43.,1.11],[28,-34.,-38.,.79],[30,-42.,-32.,.48],[32,-44.,-29.,.29]]]
const CONTINUE_CLOSE=[
 [],
 [[0,23.,-33.,-.10],[1,21.,-36.,-.20],[2,17.,-37.,-.23],[3,14.,-36.,-.26],[4,14.,-34.,-.27],[5,17.,-33.,-.09],[6,24.,-32.,-.08]],
 [[0,27.,-41.,.01],[1,24.,-37.,-.17],[2,18.,-31.,-.48],[3,12.,-24.,-1.03],[4,10.,-18.,-1.65],[5,13.,-16.,-2.10],[6,20.,-22.,-2.59],[7,27.,-30.,-2.88]],
 [[0,30.,-45.,-3.07],[1,28.,-47.,-3.17],[2,25.,-46.,-3.26],[3,22.,-43.,-3.35],[4,21.,-38.,-3.38],[5,23.,-33.,-3.27],[6,26.,-30.,-3.09],[7,30.,-28.,-2.93]],
 [[0,32.,-29.,-3.03],[1,30.,-35.,-3.04],[2,25.,-44.,-2.95],[3,19.,-54.,-2.70],[4,14.,-62.,-2.25],[5,13.,-67.,-1.70],[6,18.,-66.,-1.05],[7,24.,-59.,-.49],[8,29.,-49.,-.12],[9,30.,-36.,.04],[10,30.,-22.,.09]]]
static func watch_range(m,p)->void:
 if m.clip in SWINGS:
  if p.age<=1 or not m.has_meta(SHORT_RANGE):
   var gap=90.
   if "aim_x" in p and "x" in p:gap=absf(p.aim_x-p.x)
   m.set_meta(SHORT_RANGE,gap)
 elif m.has_meta(SHORT_RANGE):m.remove_meta(SHORT_RANGE)
static func nearness(m)->float:
 var gap:float=m.get_meta(SHORT_RANGE) if m is Object and m.has_meta(SHORT_RANGE) else 90.
 return 1.-smoothstep(53.,82.,gap)
static func swing_nib(m)->Vector3:
 var mix=nearness(m)
 if mix<=.0:return range_nib(m)
 var s=SWINGS.find(m.clip)
 var age=normal_age(m)
 var link:bool=m.has_meta(RELAY) and s>0 and age<ACTIVE_AT[s]
 var knots=CONTINUE_CLOSE[s] if link else TRACES[s]
 var close=turn_key(knots[-1])
 for j in range(1,knots.size()):
  if age<=knots[j][0]:
   var first=knots[j-1]
   var next=knots[j]
   close=turn_key(first).lerp(turn_key(next),float(age-first[0])/(next[0]-first[0]))
   break
 var hold=1.-smoothstep(0.,float(ACTIVE_AT[s]),float(age))
 if hold>0. and m.has_meta(PREV_QUILL):
  var past:Vector3=m.get_meta(PREV_QUILL)
  close+=(past-turn_key(knots[0]))*hold
 if mix<1.:close=range_nib(m).lerp(close,mix)
 return close
static func range_nib(m)->Vector3:
 var s=SWINGS.find(m.clip)
 var a=normal_age(m)
 var path=QUILL[s]
 var pose=turn_key(path[-1])
 for j in range(1,path.size()):
  var k=path[j]
  if a>k[0]:continue
  var before=path[j-1]
  pose=turn_key(before).lerp(turn_key(k),float(a-before[0])/(k[0]-before[0]))
  break
 if m is Object and m.has_meta(PREV_QUILL) and a<ACTIVE_AT[s]:
  var prior:Vector3=m.get_meta(PREV_QUILL)
  var link=LINKS[s]
  if m.has_meta(RELAY) and a<link.size():
   var weight=smoothstep(float(ACTIVE_AT[s])*.36,float(ACTIVE_AT[s])-.6,float(a))
   return (prior+turn_key(link[a])).lerp(pose,weight)
  if m.has_meta(RELAY):return pose
  var ratio=(1.-smoothstep(0.,float(ACTIVE_AT[s]),float(a)))
  return pose+(prior-Vector3(-44.,-29.,.29))*ratio
 return pose
static func remember_swing(m,key:StringName,side:int)->void:
 var prev=SWINGS.find(m.clip)
 var next=SWINGS.find(key)
 var endpoint=Vector3(-44.,-29.,.29)
 if next>=0:
  if prev>=0:endpoint=swing_nib(m)
  elif m.clip in [&"guard",&"block",&"start",&"run",&"stop",&"turn",&"dash",&"air_kick"] or release_pose(m)>=0:
   endpoint=nib(m,Vector2(-44.,-29.),.29)
  if pen_facing(m)!=side:
   endpoint.x*=-1.
   endpoint.z*=-1.
 if m.has_meta(RELAY):m.remove_meta(RELAY)
 if m.has_meta(PREV_QUILL):m.remove_meta(PREV_QUILL)
 if next>=0:
  if prev>=0 and next==prev+1 and side==m.facing:m.set_meta(RELAY,normal_age(m))
  m.set_meta(PREV_QUILL,endpoint)
# Drawing slots selected by the sampled combat clock; hold during hit stop.
const TIMELINE=[
 [0,1,2,3,4,5,5,6,6,7,7,8,8,9,10,10,11],
 [0,1,2,3,4,5,6,6,7,7,8,8,9,10,10,11,11,12,12,13],
 [0,1,2,2,3,4,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13],
 [0,1,2,3,4,5,6,6,6,7,7,8,8,8,9,9,10,10,11,11,12,12,13,13],
 [0,1,2,3,4,5,6,7,8,9,9,10,10,10,10,11,11,11,12,12,12,13,13,13,14,14,15,15,16,16,17,17]]
static func attack_pose(m)->int:
 var code=SWINGS.find(m.clip)
 var seq=TIMELINE[code]
 var time=clampi(normal_age(m)-1,0,seq.size()-1)
 if code==3 and m is Object and m.has_meta(RELAY) and int(m.get_meta(RELAY))>11 and time<3:
  return time+1
 return seq[time]
static func join_pose(m)->int:
 if not (m is Object and m.has_meta(RELAY)):return -1
 var at=normal_age(m)
 var before=int(m.get_meta(RELAY))
 match m.clip:
  &"attack_2":
   if at==1:return 312 if before<=7 else 313 if before<10 else 314
   if at==2:return 314 if before<10 else 315
  &"attack_3":
   if at==1:return 326 if before<=10 else 327
   if at==2:return 328 if before<12 else 329
  &"attack_5":
   if at==1:return 355 if before<=11 else 360
   if at==2 and before<=11:return 360
 return -1
# Read the floor under the current position without moving the fighter.
# No future input or state changes. A landing/interrupt always wins.
const BOOT=&"_ih14_boot"
const ABOVE_GAP=&"_ih14_above_gap"
const LEDGE=&"_ih14_edge"
const EDGE_FLOW=[388,392,393,394,395,481,482,483,484,485]
static func steps_to_floor(p)->int:
 if p.grounded or p.vy<0:return -1
 if p is Dictionary:return int(p.get("touch_in",-1))
 var tree=Engine.get_main_loop() as SceneTree
 var scene=tree.current_scene if tree else null
 var planes=[]
 if scene and "duel" in scene and scene.duel!=null:planes=scene.duel.platforms
 var surface=0
 for step in planes:
  if p.x>step.x_from and p.x<step.x_to and p.y<=step.y+1:surface=mini(surface,step.y)
 var next=int(p.y)
 for j in 4:
  next+=int(p.vy)+j
  if next>=surface:return j+1
 return -1
static func observe_landing(m,p)->void:
 if m.has_meta(BOOT):m.remove_meta(BOOT)
 if m.clip==&"dash" and not p.grounded:
  m.set_meta(ABOVE_GAP,true)
 elif m.has_meta(ABOVE_GAP):m.remove_meta(ABOVE_GAP)
 if m.clip not in [&"jump",&"air_kick"] or m.has_meta(LEDGE):return
 var left=steps_to_floor(p)
 if left<1 or left>4:return
 if m.clip==&"jump" and p.vy<=10:
  m.set_meta(BOOT,[378,480,482,484][4-left])
 if m.clip==&"air_kick" and p.age>=12 and p.vy<=10:
  m.set_meta(BOOT,386-left)
static func airborne_slot(m)->int:
 if not m is Object:return -1
 if m.clip==&"dash" and m.has_meta(ABOVE_GAP) and m.time>=5:
  return (389 if backwards(m) else 386)+mini(1,m.time-5)
 if m.clip==&"jump" and m.has_meta(LEDGE):
  if backwards_edge(m) and m.time==0:return 391
  return EDGE_FLOW[clampi(m.time,0,EDGE_FLOW.size()-1)]
 if m.clip in [&"air_kick",&"jump"] and m.has_meta(BOOT):return int(m.get_meta(BOOT))
 if m.clip==&"air_kick" and m.has_meta(CONTACT) and kick_tick(m)>=16:
  return 396+kick_tick(m)-16
 return -1
static func backwards_edge(m)->bool:
 return m is Object and m.has_meta(LEDGE) and bool(m.get_meta(LEDGE))
# Hit recovery, fall and KO. The previous air or ground path is retained
# through the native STUN -> DOWN hand-off. These tags belong to the pose only.
const FORCE_CLIPS=[&"hurt",&"fly",&"down",&"rise",&"ko"]
const FORCE_CLOCK=&"_ih13_fall"
const RECOVERING=&"_ih13_last"
const LOST_PEN=&"_ih13_cast_off"
const STAND=[450,451,446,452,453,454,455,456,457,458,459,460,461,462]
const KO_STEPS=[0,1,1,2,3,3,4,4,5,5,6,6,7,7,8,8,9,10,10,11,11,12,13,13,14,14,15,15,16,16]
const DROP_STEPS=[426,427,428,429,430,431,432,433,434,435,436,437,447,448,449]
static func pickup(m,key:StringName,side:int)->void:
 if m.has_meta(RECOVERING):m.remove_meta(RECOVERING)
 if m.clip==&"rise" and key==&"idle" and m.facing==side:
  m.set_meta(RECOVERING,1+m.time)
 if key in FORCE_CLIPS and m.clip not in FORCE_CLIPS:
  var before=nib(m,Vector2(-44.,-29.),.29)
  if pen_facing(m)!=side:
   before.x*=-1.
   before.z*=-1.
  m.set_meta(LOST_PEN,before)
 elif key not in FORCE_CLIPS and m.has_meta(LOST_PEN):m.remove_meta(LOST_PEN)
static func observe_force(m,p)->void:
 if m.clip not in FORCE_CLIPS:
  if m.has_meta(FORCE_CLOCK):m.remove_meta(FORCE_CLOCK)
  return
 var s=m.get_meta(FORCE_CLOCK) if m.has_meta(FORCE_CLOCK) else {}
 var was:StringName=s.get("clip",&"")
 var keep:bool=was==m.clip or (was in [&"fly",&"ko"] and m.clip in [&"down",&"ko"])
 if not keep:s={"air":false,"air_t":-1,"contact":-1,"carry":0,"lock":int(p.lock)+1,"left":int(p.lock),"elapsed":-1,"clock":-1}
 s.clip=m.clip
 s.elapsed+=1
 s.clock+=1
 if m.clip==&"hurt" and int(p.lock)>s.lock:
  s.clock=1
  s.left=int(p.lock)+1
 s.lock=int(p.lock)
 if not p.grounded:
  var prior_pose:int=s.carry
  s.air=true
  s.air_t+=1
  s.contact=-1
  var u:int=s.air_t
  var ticks=steps_to_floor(p)
  if u<4:s.carry=u
  elif p.vy<0:s.carry=mini(7,4+(u-4)/2)
  elif ticks>0:s.carry=12-ticks
  else:s.carry=mini(10,7+int(p.vy)/3)
  if u<4 and ticks>0:s.carry=mini(10,maxi(s.carry,7-ticks))
  s.carry=maxi(s.carry,prior_pose)
 else:
  s.contact+=1
  if m.clip==&"down" and was==&"":
   s.air=true
   s.contact=m.time
 m.set_meta(FORCE_CLOCK,s)
static func rise_phase(m)->int:
 if m.clip==&"rise":return mini(m.time,STAND.size()-1)
 if m.clip==&"idle" and m is Object and m.has_meta(RECOVERING):
  var phase=int(m.get_meta(RECOVERING))+m.time
  if phase<STAND.size():return phase
 return -1
static func force_slot(m)->int:
 var stage=rise_phase(m)
 if stage>=0:return STAND[stage]
 if m.clip not in FORCE_CLIPS:return -1
 var s=m.get_meta(FORCE_CLOCK) if m is Object and m.has_meta(FORCE_CLOCK) else {}
 if m.clip==&"hurt":
  var t:int=s.get("clock",m.time)
  var span:int=maxi(2,s.get("left",12))
  if t>=span:return 413
  if span<=12:return 402+clampi(roundi(11.*t/(span-1)),0,11)
  return 402+clampi(t if t<7 else 7+int((t-7)*5/(span-7)),0,11)
 if s.is_empty():
  if m.clip==&"down":return 438+mini(11,m.time)
  if m.clip==&"ko":return 463+KO_STEPS[clampi(m.time,0,29)]
  return 414+mini(m.time,11)
 if s.air:
  if s.contact<0:return 414+clampi(s.carry,0,11)
  return 438+clampi(s.contact,0,11)
 if m.clip==&"ko":return 463+KO_STEPS[clampi(m.time,0,29)]
 return DROP_STEPS[clampi(s.contact,0,DROP_STEPS.size()-1)]
static func force_nib(m)->Vector3:
 var s=m.get_meta(FORCE_CLOCK) if m is Object and m.has_meta(FORCE_CLOCK) else {}
 var u=rise_phase(m)
 if u>=0:
  var rise=smoothstep(.0,12.,float(u))
  return Vector3(-57.+13.*rise-3.2*sin(PI*rise),-6.8-22.2*rise-4.*sin(PI*rise),lerpf(1.394,.29,rise))
 var elapsed=float(s.get("elapsed",m.time))
 var t=float(s.get("contact",m.time))
 var pose=Vector3(-44.,-29.,.29)
 if m.clip==&"hurt":
  var ease=sin(PI*float(force_slot(m)-402)/11.)
  pose=Vector3(-44.-8.*ease,-29.-4.*ease,.29+.15*ease)
 elif s.get("air",false) and t<0.:
  var phase=float(s.get("carry",0))/11.
  pose=Vector3(-44.-12.*phase,-29.+1.5*phase-7.*sin(PI*phase),.29+.67*phase)
 elif s.get("air",m.clip==&"down"):
  var settle=smoothstep(.0,10.,t)
  pose=Vector3(-56.-settle,-27.5+20.7*settle,.96+.434*settle)
 elif m.clip==&"ko":
  var drop=smoothstep(2.,18.,t)
  var rebound=sin(PI*clampf((t-18.)/5.,0.,1.))
  pose=Vector3(-44.-13.*drop-1.5*rebound,-29.+22.2*drop*drop-3.8*rebound,.29+1.104*drop-.1*rebound)
 else:
  var settle=smoothstep(.0,13.,t)
  pose=Vector3(-44.-13.*settle-4.*sin(PI*settle),-29.+22.2*settle,.29+1.104*settle)
 if m is Object and m.has_meta(LOST_PEN) and elapsed<7.:
  var prior:Vector3=m.get_meta(LOST_PEN)
  var portion=smoothstep(.0,8.,elapsed+1.)
  pose=prior.lerp(pose,portion)
  if prior.x>0.:pose.y-=9.*sin(PI*portion)
 return pose
const CONTACT=&"_ih11_grounded"
const TUCKED=&"_ih11_tuck"
const AGE=&"_ih11_t"
const KICK_FLOOR=[0,0,1,2,3,3,4,4,5,5,6,7,7,8,8,9,9,10,10,11,11,11]
static func kick_tick(m)->int:
 return clampi(int(m.get_meta(AGE)) if m is Object and m.has_meta(AGE) else int(m.time),0,21)
static func kick(m)->int:
 var t=kick_tick(m)
 if m is Object and m.has_meta(CONTACT):return 24+KICK_FLOOR[t]
 if m is Object and m.has_meta(TUCKED):
  if t in [0,1,2]:return 20+t
  if t==10:return 23
 return mini(t,19)
const SPEED=&"_ih10_vy"
const DASH_BACK=&"_ih10_back"
const FLIGHT_END=&"_ih10_recover"
const DASH_TICKS=[0,1,1,2,2,3,3,4,4,5,5,6]
static func backwards(m)->bool:
 return m is Object and m.clip==&"dash" and m.has_meta(DASH_BACK)
static func observe(m,p)->void:
 # Only read simulation data, after native sampling. No changes to p or m.frame.
 observe_landing(m,p)
 observe_force(m,p)
 watch_range(m,p)
 if m.clip in SWINGS:m.set_meta(ATTACK_CLOCK,p.age)
 elif m.has_meta(ATTACK_CLOCK):m.remove_meta(ATTACK_CLOCK)
 if m.clip==&"air_kick":
  m.set_meta(AGE,maxi(0,p.age-1))
  if p.grounded:m.set_meta(CONTACT,true)
  elif m.has_meta(CONTACT):m.remove_meta(CONTACT)
 else:
  if m.has_meta(AGE):m.remove_meta(AGE)
  if m.has_meta(CONTACT):m.remove_meta(CONTACT)
 if m.clip==&"jump":m.set_meta(SPEED,int(p.vy))
 elif m.has_meta(SPEED):m.remove_meta(SPEED)
 if m.clip==&"dash" and (m.time==0 or not m.has_meta(DASH_BACK)) and p.face!=m.facing:m.set_meta(DASH_BACK,true)
 elif m.clip!=&"dash" and m.has_meta(DASH_BACK):m.remove_meta(DASH_BACK)
static func flight_end(m)->int:
 if not (m is Object and m.has_meta(FLIGHT_END)):return -1
 var path=m.get_meta(FLIGHT_END)
 return int(path[m.time]) if m.time>=0 and m.time<path.size() else -1
static func remember_flight(m,key:StringName,side:int)->void:
 if m.has_meta(LEDGE):m.remove_meta(LEDGE)
 if m.clip==&"dash" and key==&"jump" and m.has_meta(ABOVE_GAP):m.set_meta(LEDGE,backwards(m))
 if m.has_meta(TUCKED):m.remove_meta(TUCKED)
 if m.clip==&"jump" and key==&"air_kick" and m.frame>=3 and m.frame<=7:m.set_meta(TUCKED,true)
 if m.has_meta(FLIGHT_END):m.remove_meta(FLIGHT_END)
 if m.clip==&"land" and key==&"idle" and m.frame==3 and side==m.facing:m.set_meta(FLIGHT_END,[250,251,252,253])
 if m.clip!=&"dash":return
 if backwards(m) and side!=m.facing and key==&"turn":
  m.set_meta(FLIGHT_END,[269,0,0,0,1,1])
 elif backwards(m) and side==m.facing and key==&"start":
  m.set_meta(FLIGHT_END,[132,133,134,135,136,137])
 elif not backwards(m) and key==&"idle" and side==m.facing:m.set_meta(FLIGHT_END,[268])
static func local_frame(m)->int:
 if m.clip in SWINGS:return attack_pose(m)
 if m.clip==&"air_kick":return kick(m)
 if m.clip==&"jump":
  if m.frame<0 or m.frame>11:return -1
  var speed:int=int(m.get_meta(SPEED)) if m is Object and m.has_meta(SPEED) else int(m.time)-13
  if speed>=-13 and speed<=14 and int((speed+14)*12/28)==m.frame or speed in [14,15] and m.frame==11:
   return clampi(int((speed+13)*23.+13.)/27,0,23)
  return 2*m.frame
 if m.clip==&"dash":
  if m.frame<0 or m.frame>11:return -1
  return DASH_TICKS[m.frame]+(7 if backwards(m) else 0)
 if m.clip==&"guard":
  if m.frame<0 or m.frame>=12:return -1
  if m is Object and m.has_meta(GUARD_OFFSET):return mini(11,m.frame+int(m.get_meta(GUARD_OFFSET)))
  return m.frame
 if m.clip==&"play":
  if m.frame<0 or m.frame>=18:return -1
  if m.time>=0 and m.time<PLAY_FIRST.size() and m.frame==int(m.time/3):return PLAY_FIRST[m.time]
 if m.clip==&"run":
  if m.frame<0 or m.frame>=36:return -1
  return m.frame*2+(int(m.time)&1)
 if m.clip==&"turn":
  if m.frame<0 or m.frame>=6:return -1
  return m.frame+(6 if m.rest==0 else 0)
 return m.frame
# Visual sampler only. Remember the outgoing hop before YanqiuMotion replaces clip/time.
# All six original stop/turn ticks remain interruptible.
const LINK=&"_ih07_brake"
const DROP={
 12:[11,8,3,0,0,0],20:[18,13,5,0,0,0],28:[25,18,8,0,0,0],34:[31,23,10,0,0,0],
 40:[37,28,14,0,0,0],48:[44,33,17,0,0,0],56:[52,38,20,0,0,0],64:[60,44,24,0,0,0],
 72:[67,49,26,0,0,0],78:[72,54,29,0,0,0],84:[78,58,31,0,0,0],90:[84,63,34,0,0,0],
 96:[89,66,35,0,0,0],100:[93,70,38,0,0,0],104:[96,73,40,0,0,0],106:[98,74,41,0,0,0],
 108:[100,76,42,0,0,0],110:[102,77,43,0,0,0],112:[104,78,44,0,0,0]}
# Guard, hit-stop, recovery, and a second guard share the same brush path.
const INK_WARD=&"_ih11_ward"
const WARD_X=[-44.,-41.,-32.,-20.,-6.,8.,21.,28.]
const WARD_Y=[-29.,-32.,-39.,-48.,-51.,-47.,-39.,-34.]
const WARD_A=[.29,.43,.74,1.14,1.42,1.07,.52,.15]
static func ward_phase(m)->int:
 if m is Object and m.has_meta(INK_WARD):
  return clampi(int(m.get_meta(INK_WARD))+(-m.time if m.clip==&"idle" else m.time),0,7)
 if m.clip==&"block":return 7
 if m.clip==&"guard":return clampi(1+local_frame(m),0,7)
 return 0
static func ward(m)->Vector3:
 var phase=ward_phase(m)
 if phase==7 and m.clip==&"block":
  var t=clampi(m.frame,0,5)
  return Vector3(BRACE_X[t],BRACE_Y[t],BRACE_ANGLE[t])
 return Vector3(WARD_X[phase],WARD_Y[phase],WARD_A[phase])
const GUARD_OFFSET=&"_ink_hold"
const RELEASING=&"_ink_release"
static func release_pose(m)->int:
 if not (m is Object and m.clip==&"idle" and m.has_meta(RELEASING)):return -1
 var stage=int(m.get_meta(RELEASING))+m.time
 return stage if stage>=0 and stage<6 else -1
static func remember_guard(m,key:StringName,side:int)->void:
 var release=release_pose(m)
 var cursor=ward_phase(m)
 if m.has_meta(INK_WARD):m.remove_meta(INK_WARD)
 if key in [&"guard",&"block"]:m.set_meta(INK_WARD,mini(7,cursor+1) if m.facing==side else 1)
 elif key==&"idle" and m.clip in [&"guard",&"block"] and m.facing==side:m.set_meta(INK_WARD,maxi(cursor-1,0))
 var progress=local_frame(m) if m.clip==&"guard" else 11
 if m.has_meta(RELEASING):m.remove_meta(RELEASING)
 if m.has_meta(GUARD_OFFSET):m.remove_meta(GUARD_OFFSET)
 if m.facing!=side:return
 if key==&"guard":
  if m.clip==&"block":m.set_meta(GUARD_OFFSET,11)
  elif release>=0:m.set_meta(GUARD_OFFSET,[11,10,4,3,2,1][release])
 elif key==&"idle" and m.clip in [&"guard",&"block"]:
  m.set_meta(RELEASING,[5,4,3,2,1,0][clampi(progress,0,5)])
static func back_pen(m)->bool:
 if m.clip in FORCE_CLIPS or rise_phase(m)>=0:return true
 if m.clip in SWINGS:return true
 if m.clip==&"air_kick":return true
 if m.clip in [&"guard",&"block"]:return ward_phase(m)<7
 return flight_end(m) in [132,133,134,135,136,137] or (m.clip==&"turn" and flight_end(m)<0) or release_pose(m)>=0
# Optional kinetic links only. A new clip immediately cancels any idle follow-through.
const WEIGHT=&"_ih09_contact"
const TAIL=&"_ih09_tail"
const PIVOT=&"_ih09_arc"
const FOOT_X=[252,240,228,216,204,192,180,168,0,0,0,0,254,242,230,218,206,194,182,170]
static func follow(m)->int:
 if not (m is Object and m.has_meta(TAIL)):return -1
 var mode=int(m.get_meta(TAIL))
 if mode==0 and m.clip==&"idle" and m.time>=0 and m.time<5:return 197+m.time
 if mode==1 and m.clip==&"start" and m.time>=0 and m.time<3:return 208+m.time
 if mode==2 and m.clip==&"idle" and m.time>=0 and m.time<5:return 217+m.time
 return -1
static func keep_phase(m,key:StringName,side:int)->void:
 if m.has_meta(TAIL):m.remove_meta(TAIL)
 if m.has_meta(WEIGHT):m.remove_meta(WEIGHT)
 if m.facing==side and m.frame==5:
  if landing(m):
   var family=int(m.get_meta(LINK)[0])
   if family==1 and key==&"idle":m.set_meta(TAIL,0)
   if family==2 and key==&"start":m.set_meta(TAIL,1)
  elif m.has_meta(PIVOT) and key==&"idle":m.set_meta(TAIL,2)
 if m.has_meta(PIVOT):m.remove_meta(PIVOT)
 if m.clip!=&"run":return
 var t=local_frame(m)
 if key==&"stop" and t>=0 and t<FOOT_X.size() and FOOT_X[t]>=192:
  m.set_meta(WEIGHT,FOOT_X[t]-216)
 if key==&"turn" and t in [8,9,10,11,20,21,22,23] and m.rest>0:
  m.set_meta(PIVOT,true)
static func planted(m)->bool:
 return m is Object and m.clip==&"stop" and m.has_meta(WEIGHT)
static func lateral(m)->float:
 if planted(m):return float(m.get_meta(WEIGHT))*[1.,1.,1.,.65,.32,0.][clampi(m.frame,0,5)]*m.facing/4.
 return 0.
static func track(m,key:StringName,side:int)->void:
 if m.clip==key and m.facing==side:return
 pickup(m,key,side)
 remember_swing(m,key,side)
 remember_guard(m,key,side)
 keep_phase(m,key,side)
 remember_flight(m,key,side)
 if m.has_meta(LINK):m.remove_meta(LINK)
 if m.clip!=&"run" or key not in [&"stop",&"turn"]:return
 var t=local_frame(m)
 if t<24 or t>=72:return
 var old_height=AIR_PX[t-24]
 if old_height not in DROP:return
 var opposite:bool=(side!=m.facing)!=(t>=44 and t<55)
 var family=1 if opposite else 0
 if t>=41 and t<=43:family=3
 if t>=52 and t<=57:family=2
 m.set_meta(LINK,[family,old_height])
static func landing(m)->bool:
 return m is Object and m.clip in [&"stop",&"turn"] and m.frame>=0 and m.frame<6 and m.has_meta(LINK)
static func lift(m)->float:
 if not landing(m):return 0.
 var s=m.get_meta(LINK)
 return DROP[s[1]][m.frame]/4.
static func rect(m,feet:Vector2)->Rect2:
 return Rect2(feet-m.pivot()+Vector2(lateral(m),-lift(m)),SIZE)
static func index(m)->int:
 if m==null or m.clip not in BANK:return -1
 var loss=force_slot(m)
 if loss>=0:return loss
 var glide=airborne_slot(m)
 if glide>=0:return glide
 if m.clip in SWINGS:
  var bridge=join_pose(m)
  if bridge>=0:return bridge
 var release=release_pose(m)
 if release>=0:return 180+release
 var air=flight_end(m)
 if air>=0:return air
 var tail=follow(m)
 if tail>=0:return tail
 if m.clip==&"run" and local_frame(m) in [70,71]:return 186+local_frame(m)-70
 if planted(m):return 188+m.frame
 if m is Object and m.clip==&"turn" and m.has_meta(PIVOT):return 211+m.frame
 if landing(m):
  var family=int(m.get_meta(LINK)[0])
  if family==1 and m.frame>=3:return 194+m.frame-3
  if family==2:return 202+m.frame
  return 138+family*6+m.frame
 var row=BANK[m.clip]
 var f:int=local_frame(m)
 return row[0]+f if f>=0 and f<row[1] else -1

static func sheet_facing(m)->int:
 return -m.facing if flight_end(m)==269 or (backwards(m) and airborne_slot(m)>=0) else m.facing
static func pen_facing(m)->int:
 return -m.facing if backwards(m) else m.facing
static func cell(m,show_side:int=0)->Texture2D:
 if not Engine.has_meta(&"hd_action_sheets") or index(m)<0:return null
 var idx=index(m)
 var key="idle" if idx<18 else "play-v5"
 var offset=idx if idx<18 else idx-18
 var total=18 if idx<18 else 24
 if idx>=42:
  offset=idx-42
  var page=0
  while page<PAGE_COUNTS.size() and offset>=PAGE_COUNTS[page]:
   offset-=PAGE_COUNTS[page]
   page+=1
  if page>=PAGE_COUNTS.size():return null
  key=MOVE_PAGES[page]
  total=PAGE_COUNTS[page]
 key+="-left" if (sheet_facing(m) if show_side==0 else show_side)<0 else ""
 if not frames.has(key):
  var img=Sheets.image(Sheets.ROOT.path_join("InkHD/"+key+".png"))
  if not img or img.get_width()!=2304 or img.get_height()!=416*ceili(total/6.):
   push_error("Unexpected ink sheet "+key)
   return null
  img.generate_mipmaps()
  var sheet=ImageTexture.create_from_image(img)
  images.append(sheet)
  var strip=[]
  for i in total:
   var t=AtlasTexture.new()
   t.filter_clip=true
   t.atlas=sheet
   t.region=Rect2(i%6*384,i/6*416,384,416)
   strip.append(t)
  frames[key]=strip
  Sheets.track(sheet,frames,[key],images)
 Sheets.use(frames[key][offset].atlas)
 return frames[key][offset]



# Only the HD brush uses these placements. Body elevations are baked into the cells.
const AIR_PX=[0,1,4,7,12,20,28,34,40,48,56,64,72,78,84,90,96,100,104,106,108,110,112,112,112,110,108,106,104,100,96,90,84,78,72,64,56,48,40,34,28,20,12,7,4,1,0,2]
const READY_X=[-45.,-47.,-50.,-54.,-58.,-61.]
const READY_A=[.25,.07,-.38,-.77,-1.13,-1.32]
const SLOW_X=[-61.,-59.,-55.,-51.,-48.,-45.]
const SLOW_A=[-1.32,-1.16,-.86,-.43,.015,.22]
const TURN_X=[60.,43.,19.,-13.,-35.,-45.]
const TURN_X_MOVING=[44.,33.,13.,-15.,-36.,-45.]
const TURN_A=[1.29,1.16,.95,.68,.41,.29]
const TURN_A_MOVING=[-.29,-.2,-.08,.08,.2,.29]
const BRACE_X=[28.,27.,25.,24.,27.,28.]
const BRACE_Y=[-34.,-35.,-36.,-35.,-32.,-34.]
const BRACE_ANGLE=[.06,-.12,-.23,-.24,-.07,.15]
static func nib(m,pt:Vector2,angle:float)->Vector3:
 if m.clip in FORCE_CLIPS or rise_phase(m)>=0:return force_nib(m)
 if m.clip in SWINGS:return swing_nib(m)
 var finish=flight_end(m)
 if finish>=0:
  if finish in [132,133,134,135,136,137]:return Vector3(TURN_X_MOVING[m.time],-30.,TURN_A_MOVING[m.time])
  return Vector3(-45.,-29.,.29)
 var tail=follow(m)
 if tail>=208 and tail<=210:
  return Vector3(-53.-3.*m.time,-30.,[-.52,-.87,-1.12][m.time])
 var u=release_pose(m)
 if u>=0:return ward(m)
 var t=local_frame(m)
 if t<0:return Vector3(pt.x,pt.y,angle)
 match m.clip:
  &"air_kick":
   var i=kick_tick(m)
   var x=[-46.,-39.,-25.,-7.,13.,32.,44.,50.,52.,48.,40.,29.,17.,4.,-10.,-24.,-35.,-42.,-46.,-46.,-45.,-44.][i]
   var y=[-31.,-30.,-28.,-23.,-18.,-15.,-14.,-14.,-14.,-14.,-14.,-15.,-15.,-16.,-18.,-21.,-25.,-28.,-30.,-30.,-30.,-30.][i]
   return Vector3(x,y,[.15,-.32,-.79,-1.12,-1.34,-1.47,-1.57,-1.59,-1.6,-1.59,-1.54,-1.47,-1.36,-1.28,-1.11,-.9,-.57,-.2,.04,.18,.25,.29][i])
  &"jump":
   var s=sin(t*PI/23.)
   return Vector3(-46.-4.*s,-30.-4.*s,.29-.45*s)
  &"land":
   return Vector3(-46.,-29.+2.*sin(t*.64),.26)
  &"dash":
   var phase=t%7
   if backwards(m):
    return Vector3([-48.,-52.,-58.,-62.,-59.,-54.,-48.][phase],[-30.,-31.,-35.,-39.,-36.,-31.,-30.][phase],[.29,.52,.78,1.01,.83,.60,.35][phase])
   return Vector3([-48.,-54.,-60.,-63.,-60.,-55.,-47.][phase],[-30.,-30.,-30.,-28.,-30.,-29.,-29.][phase],[.06,-.53,-1.13,-1.34,-1.08,-.51,.0][phase])
  &"guard",&"block":return ward(m)
  &"run":
   var height=0. if t<24 else AIR_PX[t-24]/4.
   pt=Vector2(-61.,-30.-height+sin(t*TAU/24.)*1.35)
   angle=-1.32+.036*sin(t*TAU/24.)
  &"start":
   pt=Vector2(READY_X[t],-29.5)
   angle=READY_A[t]
  &"stop":
   pt=Vector2(SLOW_X[t],-30.)
   angle=SLOW_A[t]
  &"turn":
   if landing(m):
    t=m.frame
    if int(m.get_meta(LINK)[0])==2:
     return Vector3([58.,45.,21.,-10.,-35.,-50.][t],[-31.,-33.,-35.,-35.,-33.,-31.][t]-lift(m),[1.32,1.17,.9,.54,.10,-.23][t])
   angle=TURN_A[t] if t<6 else TURN_A_MOVING[t-6]
   pt=Vector2(TURN_X[t] if t<6 else TURN_X_MOVING[t-6],-29.-3.*sin(PI*(t%6)/5.))
 if landing(m):pt.y-=lift(m)
 return Vector3(pt.x,pt.y,angle)
