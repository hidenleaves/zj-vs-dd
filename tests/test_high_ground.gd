extends SceneTree
## Full 60 Hz input comparison. Damage, active windows and hurt pixels
## must travel together between flat ground and a real one-way roof.
const Duel=preload("res://scripts/combat/duel.gd")
const Stages=preload("res://scripts/combat/stage_platforms.gd")
const Wire=preload("res://scripts/net/protocol.gd")
const HEIGHT:=-94
var failures:=0
var checks:=0
var sampled:=0

func check(ok:bool,name:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",name)

func _initialize():
	call_deferred("run")

func match_at(mode:String,side:int,base:int,gap:int):
	var d=Duel.new()
	d.map_id=3 if base<0 else 0
	d.platforms=Stages.for_map(d.map_id)
	var p=d.players[side]
	var q=d.players[1-side]
	p.select(3 if mode=="seal" else 1 if mode=="uppercut" else 0,mode not in ["uppercut","seal"])
	p.energy=100
	p.x=220 if side==0 else 420
	q.x=p.x+(1-2*side)*gap
	for a in d.players:
		a.y=base
		a.support_y=base
	return d

func read_move(mode:String,n:int,p,sent:Dictionary)->Dictionary:
	if mode=="chain":
		var go:bool=n==0 or (p.state==p.State.ATTACK and p.confirmed and p.move in [1,2,3] and not sent.has(p.move))
		if go and n>0:sent[p.move]=true
		return {"attack":go}
	if n:return {}
	if mode in ["beam","seal"]:return {"ranged":true}
	return {"skill":true,"ultimate":mode=="breath"}

func state_at(d,base:int)->Array:
	var out:=[d.tick,d.freeze,d.result]
	for a in d.players:
		out.append([a.x,a.y-base,a.vy,a.state,a.age,a.move,a.contact,a.hits,a.energy,a.health,a.lock])
	if d.impacts and d.freeze==0:
		for event in d.impacts:
			out.append([event.move,event.source,event.pos.x,event.pos.y-base,event.blocked])
	return out

func compare_layer(mode:String,side:int,gap:int,expected:int):
	var ground=match_at(mode,side,0,gap)
	var high=match_at(mode,side,HEIGHT,gap)
	var peer=match_at(mode,side,HEIGHT,gap)
	var sent:={}
	var miss:=-1
	var desync:=-1
	var contact_ticks:=[]
	var last_hp:=100
	var foe=high.players[1-side]
	for n in 198:
		var pair:=[{},{}]
		pair[side]=read_move(mode,n,ground.players[side],sent)
		for d in [ground,high,peer]:d.advance(pair)
		if state_at(ground,0)!=state_at(high,HEIGHT) and miss==-1:
			miss=n
			print("layer variation ",mode," ",side," @",n," ",state_at(ground,0)," ",state_at(high,HEIGHT))
		if Wire.digest(high)!=Wire.digest(peer) and desync==-1:desync=n
		if foe.health!=last_hp:
			contact_ticks.append(n)
			last_hp=foe.health
		sampled+=1
	var label:="%s seat%d"%[mode,side]
	print(label," hp=",foe.health," contacts=",contact_ticks)
	check(miss==-1,label+" same frames on roof and floor")
	check(desync==-1,label+" matching peer digest")
	check(foe.health==expected and ground.players[1-side].health==expected,label+" damage")
	check(foe.y==HEIGHT and high.players[side].y==HEIGHT,label+" landing")
	if mode=="breath":check(contact_ticks.size()==8,label+" eight contacts")

func separation(mode:String,side:int,to_floor:bool):
	var d=match_at(mode,side,HEIGHT,129)
	var floor_actor=d.players[1-side if to_floor else side]
	floor_actor.support_y=0
	floor_actor.y=0
	var keys:=[{},{}]
	keys[side]=read_move(mode,0,d.players[side],{})
	for n in 180:d.advance(keys if n==0 else [{},{}])
	check(d.players[1-side].health==100,"%s s%d different levels down=%s"%[mode,side,to_floor])

func exchange(side:int):
	var d=match_at("seal",side,HEIGHT,160)
	var p=d.players[side]
	var enemy=d.players[1-side]
	var pair:=[{},{}]
	pair[side]={"ranged":true}
	d.advance(pair)
	var initial:int=p.ink.x
	check(p.ink.y==HEIGHT,"seal stores platform height")
	for _tick in 42:d.advance([{},{}])
	check(enemy.health==92,"initial strike hits raised target")
	# Move the owner off the platform after casting. The echo belongs to
	# the point the owner leaves, even if the seal is at a different height.
	p.y=0
	p.support_y=0
	var from:int=p.x
	d.advance(pair)
	check(p.x==initial and p.y==HEIGHT and p.support_y==HEIGHT,"exchange returns to actual seal")
	check(p.ink.x==from and p.ink.y==0,"echo occupies old position")
	for n in 14:
		if p.ink_box().has_area():
			check(p.ink_box().position.y==-36,"echo now belongs to ground")
			return
		d.advance([{},{}])
	check(false,"missing echo on return")

func wolf_drop(side:int):
	var d=match_at("wolf",side,HEIGHT,159)
	d.map_id=5
	d.platforms=Stages.for_map(5)
	var p=d.players[side]
	p.y=-129
	p.support_y=-129
	p.x=174 if side==0 else 444
	var foe=d.players[1-side]
	foe.x=316
	foe.y=-31
	foe.support_y=-31
	var layers:={}
	var pair:=[{},{}]
	pair[side]={"skill":true}
	var last:=-129
	var smooth:=true
	for n in 140:
		d.advance(pair if n==0 else [{},{}])
		var w=d.wolves[side]
		if w.is_empty():continue
		var y:int=w.get("y",0)
		if y<last or y-last>16:smooth=false
		last=y
		layers[y]=true
	check(layers.has(-129) and layers.has(-31) and smooth,"wolf follows gravity to next platform")
	check(foe.health<100 and foe.health>=82,"wolf attack on destination platform")

func run():
	for side in 2:
		for info in [["breath",143,68],["beam",161,92],["seal",160,92],["wolf",96,82],["chain",48,77],["uppercut",70,82]]:
			compare_layer(info[0],side,info[1],info[2])
		for mode in ["breath","beam","seal","wolf"]:
			for down in [true,false]:separation(mode,side,down)
		exchange(side)
		wolf_drop(side)
	var isolated=match_at("beam",0,HEIGHT,120)
	isolated.map_id=0
	isolated.advance([{"ranged":true},{}])
	check(not isolated.players[0].raised_casts,"authored mode independent of surfaces")
	print("HIGH_GROUND sampled=%d checks=%d failures=%d"%[sampled,checks,failures])
	quit(int(failures!=0))
