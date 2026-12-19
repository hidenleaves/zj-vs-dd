extends SceneTree
# Seven-slot companion to benchmark_ai_shard, with matched seeds and per-cast telemetry.
const Duel=preload("res://scripts/combat/duel.gd")
const Roster=preload("res://scripts/characters/roster.gd")
const Stage=preload("res://scripts/combat/stage_platforms.gd")
class Pilot extends "res://scripts/combat/ai_controller.gd":
	var settings: Dictionary
	func profile() -> Dictionary:
		return settings
func _initialize():
	var args=OS.get_cmdline_user_args()
	var out=FileAccess.open(args[0],FileAccess.WRITE)
	var pairs=[]
	for a in 7:
		for b in range(a+1,7): pairs.append([a,b])
	if args.size()>4 and args[4]!="all":
		var chosen=[]
		for i in args[4].split(","): chosen.append(pairs[int(i)])
		pairs=chosen
	var sheet={}
	for k in 7:
		var f=Duel.Fighter.new(100)
		f.select(Roster.KINDS[k],k==2)
		sheet[Roster.IDS[k]]=f.moves
	if int(args[1])==0:
		var file=FileAccess.open(args[0]+".moves",FileAccess.WRITE)
		file.store_string(JSON.stringify(sheet,"  "))
		file.close()
	for idx in range(int(args[1]),int(args[3])*pairs.size(),int(args[2])):
		var n=int(idx/pairs.size())+(int(args[5]) if args.size()>5 else 0)
		var pair=pairs[idx%pairs.size()]
		var roles=[pair[n%2],pair[1-n%2]]
		var group=(n/2)%4
		var rng_seed=721000+pair[0]*100000+pair[1]*10000+n/2*43
		var d=Duel.new()
		d.map_id=0 if group!=2 else 1+(n/8)%5
		d.platforms=Stage.for_map(d.map_id)
		var distance=[70,155,310,418,238][(n/8)%5] if group==2 else 320
		var delay=1 if group==0 or (group>=2 and n/8%2==0) else 6
		var bots=[]
		var stats=[]
		for i in 2:
			var slot=roles[i]
			var f=d.players[i]
			f.select(Roster.KINDS[slot],slot==2)
			f.x=320+(-1 if i==0 else 1)*(distance/2)
			var ai=Pilot.new(i,4,rng_seed+slot*7)
			ai.settings=ai.PROFILE[4].duplicate()
			ai.settings.reaction=delay
			if group==3:
				ai.settings.aggression=0.93 if ((n/8)%2==i) else 0.32
			if args.size()>6 and args[6]=="hell":
				if slot==1:
					ai=preload("res://scripts/combat/boxer_six_frame_guard_ai.gd").new(i,5,rng_seed+slot*7)
					ai.six_frame_guard_enabled=true
					ai.pressure_enabled=true
					ai.pressure_reaction_frames=1
					ai.block_reply=true
					ai.ultimate_policy=&"reward"
					ai.jump_projectile=false
					ai.collect_attempts=false
					d.matrix_audit=true
				else:
					ai=preload("res://scripts/combat/ai_controller.gd").new(i,5,rng_seed+slot*7)
					if slot==2:
						ai.configure_params(preload("res://scripts/combat/ai_params.gd").load_file("res://resources/ai/xuanling_pso_champion.json"))
			bots.append(ai)
			stats.append({id=slot,damage={},uses={},connect={},blocked=0,perfect=0,control=0,lock=0,chain=0,best=0,spent=0,dash=0,dash_j=0,whiff={},guard=0,last_dash=-100})
		if args.size()>6 and args[6]=="hell":delay=-1
		var frame=0
		while d.result=="" and frame<2400:
			frame+=1
			var prev=d.tick
			var hp=[d.players[0].health,d.players[1].health]
			d.advance([bots[0].think(d),bots[1].think(d)])
			if d.tick==prev: continue
			for i in 2:
				var p=d.players[i]
				var s=stats[i]
				if p.state==p.State.ATTACK and p.age==1:
					s.uses[p.move]=s.uses.get(p.move,0)+1
					if p.move==1 and d.tick-s.last_dash<16:s.dash_j+=1
				if p.state==p.State.DASH:s.last_dash=d.tick
				if p.state==p.State.GUARD:s.guard+=1
				if p.state==p.State.STUN:
					s.lock+=1
					s.control=maxi(s.control,s.lock)
				else:s.lock=0
				if p.state==p.State.ATTACK and p.age==p.moves[p.move].end and not p.contact:
					s.whiff[p.move]=s.whiff.get(p.move,0)+1
			for hit in d.impacts:
				var i=hit.source
				var s=stats[i]
				var target=stats[1-i]
				var m=hit.move
				var loss=hp[1-i]-d.players[1-i].health
				hp[1-i]=d.players[1-i].health
				s.damage[m]=s.damage.get(m,0)+loss
				if hit.blocked:
					target.blocked+=1
					if hit.get("perfect",false):target.perfect+=1
				else:
					s.chain=loss+(s.chain if hit.get("continued",false) else 0)
					s.best=maxi(s.best,s.chain)
					var used=s.uses.get(m,0)
					if used>0 and s.get("land"+str(m),-1)!=used:
						s["land"+str(m)]=used
						s.connect[m]=s.connect.get(m,0)+1
		out.store_line(JSON.stringify([n,group,delay,d.map_id,distance,rng_seed,frame,d.tick,d.result,d.players[0].health,d.players[1].health,stats]))
		out.flush()
	out.close()
	quit()
