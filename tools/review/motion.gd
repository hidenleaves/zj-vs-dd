extends "res://tools/review/screens.gd"
## Input-driven capture matrix for the six original fighters and every floor.
## Positions, HP and meter are initial fixtures only. No pose or hit is forced.
const SLOTS:=[0,1,2,4,5,6]
const NAMES:=["zj","boxer","xuanling","yanqiu","xuanyi","qingya"]
const KINDS:=[0,1,0,3,4,5]
const CAST={"skill":true,"ultimate":true}
var log_file:FileAccess
var group_name:=""
var idx:=0
var every:=false
var visits:={}
var previous:=[]
var worst_jump:=0.
var invalid:=0
var total:=0
var perf:=0

func run():
	if not prepare():quit(2);return
	log_file=FileAccess.open(dest+"/frames.csv",FileAccess.WRITE)
	log_file.store_line("clip,frame,tick,x0,y0,x1,y1,z,cx,cy,pos0x,pos0y,pos1x,pos1y,move,age,state,state1,best,impacts,freeze,cast,valid,delta,tag_gap")
	every="continuous" in args
	if "intro" in args:await intro()
	if "casts" in args:await casts()
	if "corners" in args:await corners()
	if "elevated" in args:await elevated()
	if "levels" in args:await levels()
	if "sky" in args:await sky()
	if "actions" in args:await actions()
	if "impact" in args:await impacts()
	if "results" in args:await results()
	if "distance" in args:await distance()
	if "reduced" in args:await reduced()
	if "weather" in args:await weather()
	log_file.close()
	print("MOTION inputs=",total," invalid=",invalid," biggest_move=",snappedf(worst_jump,.1)," perfect=",perf)
	if invalid:errors+=1
	await finish()

func setup(label:String,m:int,a:int,b:int,x:int,y:int,solo:=false,skip:=true,quiet:=false):
	group_name=label
	visits.clear()
	previous=[]
	idx=0
	actors(solo,false,m)
	g.roster=[KINDS[a],KINDS[b]]
	g.xuanling=[a==2,b==2]
	g.flash=not quiet
	g.shake=not quiet
	await clear()
	stage=load("res://scenes/arena.tscn").instantiate()
	stage.force_intro_for_test=true
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.capture.abort()
	stage.hud.reduced=quiet
	if not skip:return
	if stage.intro_active:stage.sync_online_intro(stage.battle_intro.duration)
	stage.players[0].x=x
	stage.players[1].x=y
	stage.players[0].energy=100
	stage.players[1].energy=100
	for j in 64:stage._advance_match([{},{}])
	await settle(2)

func snap():
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var label:=group_name+"_%03d"%idx
	if image==null or image.is_empty() or image.save_png(dest+"/"+label+".png")!=OK:
		errors+=1
		printerr("FAIL saving ",label)
	count+=1
	if count%120==0:print("captured ",count," at ",label)

func intro():
	await setup("00_intro",0,4,5,160,480,false,false)
	await settle(2)
	var u=stage.battle_intro
	var beats:=[0,u.duration/2,u.duration-1,u.duration,u.duration+1,u.duration+8]
	for start in [u.cast.FIRST,u.cast.REPLY]:
		for phase in [0,16,35,u.cast.ACCENT,81,97,116,u.cast.LENGTH-1]:
			beats.append(start+phase)
	for j in u.duration+9:
		idx=j
		if idx>u.duration:stage._advance_match([{},{}])
		elif idx:stage._entrance_tick(1)
		if every or j in beats:await snap()

func sample(pair:Array,selected:bool):
	stage._advance_match(pair)
	var duel=stage.duel
	var a=stage.players[0]
	var b=stage.players[1]
	if a.state==a.State.ATTACK:visits[a.move]=true
	var z:float=stage.camera_zoom
	var tracking=[stage.hud.projected[0],stage.hud.projected[1]]
	var ok:=true
	var biggest:=0.
	var tag_gap:=0.
	if not previous.is_empty():
		for j in 2:biggest=maxf(biggest,tracking[j].distance_to(previous[j]))
	previous=tracking
	var cast:int=duel.cinematic.get("player",-1)
	if cast<0 and duel.result=="":
		var tags:Array=stage.ArenaRenderer.tag_positions(stage)
		tag_gap=tags[0].distance_to(tags[1])
		for j in 2:
			var at:Vector2=tracking[j]
			if at.x<25 or at.x>615 or at.y>299 or at.y-61*z<59 or tags[j].y<60:ok=false
		if not ok:invalid+=1
	if cast<0:worst_jump=maxf(biggest,worst_jump)
	total+=1
	for event in duel.impacts:
		if event.get("perfect",false) and duel.freeze==0:perf+=1
	log_file.store_csv_line(PackedStringArray([group_name,str(idx),str(duel.tick),str(a.x),str(a.y),str(b.x),str(b.y),
		str(z),str(stage.position.x),str(stage.position.y),str(tracking[0].x),str(tracking[0].y),str(tracking[1].x),str(tracking[1].y),
		str(a.move),str(a.age),str(a.state),str(b.state),str(stage.hud.best[0]),str(duel.impacts.size()),str(duel.freeze),str(cast),str(int(ok)),str(snappedf(biggest,.01)),str(snappedf(tag_gap,.01))]))
	if (every or selected or (not ok and invalid<15)):await snap()
	idx+=1

func casts():
	for i in 6:
		await setup("10_cast_"+NAMES[i],i,i,(i+1)%6,226,385 if i not in [0,1] else 280,true)
		for j in 163:
			await sample([CAST if j==0 else {},{}],j in [1,11,23,34,47,51,62,71,82,104,121,137])
			if j>53 and stage.players[0].state==stage.State.FREE and stage.duel.cinematic.is_empty():break
		print(group_name," ",visits.keys()," frames=",idx," HP ",stage.players[1].health)

func corners():
	for side in 2:
		await setup("11_wall_%d"%side,1+side*4,4,5,32 if not side else 608,128 if not side else 508)
		for j in 107:await sample([CAST if j==0 else {},{}],j in [0,9,16,28,46,50,60,76,94])
	for j in 3:
		await setup("12_simultaneous_%d"%j,2+j,2*j,2*j+1,155,485)
		for k in 66:await sample([CAST,CAST] if k==0 else [{},{}],k in [4,11,25,36,47,60])

func place(p,x,y):
	p.x=x
	p.y=y
	p.support_y=y
	p.vy=0
	p.grounded=true

func elevated():
	# Full motion and impact on a rooftop. Alternate the caster and the
	# direction for the left upper deck, the ridge and the right shop.
	for i in 6:
		var map_ids:=[5,1,3,5,3,1]
		var lefts:=[83,500,105,112,264,496]
		var right:int=lefts[i]+(62 if i in [0,1,3,5] else 143)
		var roof:int={5:-129,3:-94,1:-135}[map_ids[i]]
		var side:=i%2
		await setup("13_upper_"+NAMES[i],map_ids[i],i if not side else (i+2)%6,i if side else (i+2)%6,lefts[i],right)
		place(stage.players[0],lefts[i],roof)
		place(stage.players[1],right,roof)
		for k in 64:stage._advance_match([{},{}])
		for j in 167:
			await sample([CAST if not j and not side else {},CAST if not j and side else {}],
				j in [0,9,16,25,32,37,46,55,62,70,86,99,113,126,141,156])
			if j>58 and stage.players[side].state==stage.State.FREE and stage.duel.cinematic.is_empty():break
		print(group_name," frames=",idx," HP ",stage.players[1-side].health)
	for i in 6:
		await setup("14_mirror_"+NAMES[i],5,i,i,115,499)
		place(stage.players[0],115,-129)
		place(stage.players[1],499,-129)
		for k in 64:stage._advance_match([{},{}])
		for j in 114:
			await sample([CAST,CAST] if not j else [{},{}],j in [0,5,16,21,29,35,37,48,55,63,75,93,106,113])
		print(group_name," frames=",idx," HP ",stage.players[0].health," ",stage.players[1].health)

func sky():
	for m in [1,3,4,5]:
		var platforms=load("res://scripts/combat/stage_platforms.gd").for_map(m)
		for i in platforms.size():
			var s=platforms[i]
			var x=roundi((s.x_from+s.x_to)*.5)
			await setup("20_jump_%d_%d"%[m,i],m,4 if i%2==0 else 5,2,x,523 if x<320 else 98)
			place(stage.players[0],x,s.y)
			for j in 32:stage._advance_match([{},{}])
			for j in 33:await sample([{"jump":j==0},{}],j in [0,5,13,24,31])
	for m in [1,3,5]:
		await setup("21_twin_%d"%m,m,2,3,500,554)
		var y=-135 if m==1 else -94 if m==3 else -129
		place(stage.players[0],500,y)
		place(stage.players[1],554,y)
		for j in 64:stage._advance_match([{},{}])
		for j in 39:await sample([{"jump":j==0},{"jump":j==0}],j in [2,7,14,21,29])
	await setup("22_vertical",1,5,4,529,484)
	place(stage.players[0],529,-135)
	for j in 64:stage._advance_match([{},{}])
	for j in 37:await sample([{"jump":j==0},{"axis":1 if j<9 else 0}],j in [3,12,19,30])

func levels():
	for id in ["pounce","beam","wolves","drop","ink","uppercut"]:
		var role:=3 if id=="ink" else 1 if id=="uppercut" else 2
		var gap:=48 if id=="pounce" else 70 if id=="uppercut" else 159
		var drop:bool=id=="drop"
		await setup("23_layer_"+id,5 if drop else 3,role,0,220,220+gap)
		place(stage.players[0],174 if drop else 220,-129 if drop else -94)
		place(stage.players[1],316 if drop else 220+gap,-31 if drop else -94)
		for n in 55:stage._advance_match([{},{}])
		var sent:=[]
		var p=stage.players[0]
		for j in (151 if id in ["wolves","drop"] else 101 if id in ["pounce","ink"] else 60):
			var keys:={}
			if id=="pounce":
				var fire:bool=j==0 or (p.state==p.State.ATTACK and p.confirmed and not sent.has(p.move))
				if fire and j:sent.append(p.move)
				keys={"attack":fire}
			elif id in ["ink","beam"]:keys={"ranged":not j or (id=="ink" and j==47)}
			else:keys={"skill":not j}
			await sample([keys,{}],j in [1,6,9,13,20,28,30,33,40,44,47,48,50,55,65,79,98,118,136])
		print(group_name," ",visits.keys()," frames=",idx," HP ",stage.players[1].health)

func actions():
	for i in 6:
		await setup("30_chain_"+NAMES[i],i,i,(i+2)%6,272,323,true)
		var sent:=[]
		var p=stage.players[0]
		for j in 148:
			var attack:bool=j==0 or (p.state==p.State.ATTACK and p.confirmed and not sent.has(p.move))
			if attack and j>0:sent.append(p.move)
			await sample([{"attack":attack},{}],j%10==3)
			if j>15 and p.state==p.State.FREE:break
		print(group_name," moves=",visits.keys()," hits=",stage.hud.best[0])
		for k in (2 if i>=2 else 1):
			await setup(("31_skill_" if k==0 else "32_ranged_")+NAMES[i],i,i,(i+2)%6,211,391 if k>0 or i in [2,4] else 287)
			for j in 113:
				var input:Dictionary={}
				if j==0:input={"skill":true} if k==0 else {"ranged":true}
				if k==1 and i==3 and j==48:input={"ranged":true}
				await sample([input,{}],j%13==4)
				if j>49 and stage.players[0].state==stage.State.FREE and stage.duel.wolves[0].is_empty() and stage.players[0].fan.is_empty() and (k==0 or i!=3 or j>64):break
			print(group_name," moves=",visits.keys()," hits=",stage.hud.best[0])
		await setup("33_air_"+NAMES[i],i,i,(i+1)%6,176,347)
		for j in 63:
			await sample([{"axis":1 if j<23 else 0,"burst":j==0,"jump":j==13,"attack":j==29},{}],j in [1,6,13,17,26,33,45,56])
		print(group_name," moves=",visits.keys())

func impacts():
	for k in 3:
		await setup(["40_guard","41_perfect","42_finish"][k],3,5,4,274,322)
		var a=stage.players[0]
		var b=stage.players[1]
		if k==0:
			for n in 13:stage._advance_match([{},{"guard":true}])
		if k==2:
			b.health=2
			stage.hud.trail[1]=2
		for j in (135 if k==2 else 36):
			var delay:int=int(a.moves[1].start)-2
			var defend:bool=(k==0 or (k==1 and j>=delay))
			await sample([{"attack":j==0},{"guard":defend}],j in [1,6,12,21,29,35,52,75,99,112,132])
		print(group_name," perfect=",stage.hud.perfect[1]," blocks=",stage.hud.blocks[1]," result=",stage.duel.result)

func distance():
	await setup("50_track",0,0,1,32,608)
	for j in 192:
		var d:=1 if j<94 else -1
		await sample([{"axis":d},{"axis":-d}],j%12==0)

func results():
	for i in 7:
		var hero:=i%6
		var other:=(hero+2)%6 if i!=6 else 0
		var side:=i%2
		var label:String="43_victory_"+NAMES[hero] if i!=6 else "44_draw"
		await setup(label,hero,hero if not side else other,other if not side else hero,273,316,i in [1,4],true,i==4)
		if i==3 or i==5:
			var ledge:Dictionary=stage.duel.platforms[0 if i==3 else 1]
			place(stage.players[0],339 if i==3 else 128,ledge.y)
			place(stage.players[1],382 if i==3 else 171,ledge.y)
			for tick in 64:stage._advance_match([{},{}])
		stage.players[1-side].health=1
		stage.hud.trail[1-side]=1
		if i==6:
			stage.players[side].health=1
			stage.hud.trail[side]=1
		var marked:=false
		for tick in 244:
			var inputs=[{},{}]
			if not tick:
				inputs[side]={attack=true}
				if i==6:inputs[1-side]={attack=true}
			await sample(inputs,false)
			if not every and not marked and stage.duel.ko_slow_clock>=10:
				await shot(label+"_mark",1)
				marked=true
			if stage.duel.result!="":break
		print(group_name," winner=",stage.duel.result," expected=",side," tick=",idx)
		var expected:String="DRAW" if i==6 else "P%d WINS"%(1+side)
		if stage.duel.result!=expected:
			errors+=1
			printerr("FAIL ",group_name)
		if not every:await shot(label+"_settled")
		if i==1:
			nr.phase=nr.OVER
			nr.seat=1
			nr.votes=[true,false]
			await shot("45_offer")
			nr.votes=[false,true]
			await shot("45_wait")
			nr.votes=[false,false]
			nr.phase=nr.OFF
			nr.seat=0

func reduced():
	for i in 6:
		await setup("60_quiet_"+NAMES[i],i,i,(i+1)%6,220,391 if i>1 else 274,true,true,true)
		for j in 169:
			await sample([CAST if not j else {},{}],j in [0,12,27,38,51,65,72,83,99,109,126,145,152])
			if j>53 and stage.players[0].state==stage.State.FREE and stage.duel.cinematic.is_empty():break

func weather():
	for m in 6:
		await setup("70_venue_%d"%m,m,4,5,143,501)
		for j in 928:
			await sample([{},{}],j in [1,32,69,143,192,295,339,435,520,542,562,701,903])
