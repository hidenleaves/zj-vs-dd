extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
var failures := 0

func _initialize():
	for side in 2:
		for guard in [false,true]:
			follow_up(side,guard)
		for mode in ["full","guard","perfect","air","platform","high","wall","close","cross","down","rise","moving"]:
			probe(side,mode)
	print("XUANYI_PULL cases=28 failures=",failures)
	quit(1 if failures else 0)


func probe(side:int, mode:String):
	var d := Duel.new()
	var a = d.players[side]
	var b = d.players[1-side]
	a.select(4)
	b.select(1)
	a.x=32 if side==0 else 608
	b.x=640-a.x
	if mode in ["wall","close"]:
		a.x=b.x-a.face*(44 if mode=="wall" else 40)
	if mode=="air":
		b.grounded=false
		b.y=-125
		b.vy=-4
	if mode in ["platform","high"]:
		var elevated = a if mode=="high" else b
		elevated.y=-94
		elevated.support_y=-94
		d.platforms=[{x_from=elevated.x-100,x_to=elevated.x+100,y=-94}]
	if mode=="cross":
		a.x=320
	if mode in ["down","rise"]:
		b.state=b.State.DOWN if mode=="down" else b.State.RISE
		b.lock=60
	var origin:int=b.x
	var hits:=0
	var perfect:=false
	var credits:=[]
	for frame in 48:
		if frame==6 and mode=="cross": b.x=640-b.x
		var keys:=[{},{}]
		keys[side]={skill=frame==0}
		keys[1-side]={guard=mode=="guard" or (mode=="perfect" and frame>=8),axis=-a.face if mode=="moving" and hits==0 else 0}
		var tick:=d.tick
		d.advance(keys)
		if d.tick==tick:continue
		for e in d.impacts:
			if e.perfect: perfect=true
			credits.append(e.get("meter_gain",0))
			hits+=1
	# One cast pays once. The later two contacts may still pull and damage.
	var gain:=0 if mode in ["perfect","down","rise"] else 1 if mode=="guard" else 4
	var ok:bool=a.energy==gain and credits==([] if mode in ["down","rise"] else [gain,0,0])
	if mode in ["guard","perfect"]:
		ok=ok and b.x==origin and hits==3 and perfect==(mode=="perfect")
	elif mode in ["down","rise"]:
		ok=ok and b.x==origin and hits==0 and b.health==100
	else:
		ok=ok and hits==3 and b.health==82 and b.y==a.y and b.grounded and (b.x-a.x)*a.face==(40 if mode=="close" else 44)
	if not ok:
		failures+=1
		printerr("FAIL ",[mode,side,a.x,b.x,a.y,b.y,hits,b.health,a.face,perfect,a.energy,credits])

func follow_up(side:int, guard:bool):
	var d := Duel.new()
	var a = d.players[side]
	var b = d.players[1-side]
	a.select(4)
	b.select(1)
	var window := -1
	var linked := false
	for frame in 48:
		var keys := [{},{}]
		keys[side] = {skill=frame==0,attack=window>0}
		keys[1-side] = {guard=guard or b.health==82}
		var tick := d.tick
		d.advance(keys)
		if tick==d.tick: continue
		if window<0 and a.state==a.State.FREE:
			window = b.lock if b.state==b.State.STUN else 0
		for e in d.impacts:
			if e.move==1 and e.continued and not e.blocked: linked=true
	if (guard and (window!=-1 or linked)) or (not guard and (window!=7 or not linked)):
		failures+=1
		printerr("FOLLOW_UP ",[side,guard,window,linked,b.health])
