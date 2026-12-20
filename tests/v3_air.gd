extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const R=preload("res://scripts/characters/roster.gd")
func _initialize():
	var f=FileAccess.open((OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://v3_air.csv"),FileAccess.WRITE)
	f.store_line("a,b,range,press,hit,lock_end_if_uninterrupted,land,ready,jab_active,chained,damage")
	for a in 7:
		for b in 7:
			for gap in [40,52,76,-40]:
				for press in [3,16,20,23]:
					var d=D.new()
					var p=d.players[0]
					var q=d.players[1]
					for k in 2:
						var id:int=[a,b][k]
						d.players[k].select(R.KINDS[id],id==2)
						d.poses[k]=D.motion_for(d.players[k])
					q.x=608 if gap<0 else 240
					p.x=q.x-absi(gap)
					var hit=-1
					var end=-1
					var land=-1
					var ready=-1
					var active=-1
					var chain=false
					for n in 80:
						var t=d.tick
						var jab=hit>0 and p.grounded and ready<0
						d.advance([{"jump":n==0,"attack":t==press or jab},{}])
						if d.tick==t:continue
						if p.grounded and land<0:land=d.tick
						if p.move==1 and p.state==p.State.ATTACK:
							if ready<0:ready=d.tick
							if p.age==p.moves[1].start:active=d.tick
						for e in d.impacts:
							if e.move==6:hit=d.tick;end=d.tick+q.lock
							if e.move==1:chain=e.continued
						if active>0 and d.tick>active+4:break
					f.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"%[a,b,gap,press,hit,end,land,ready,active,int(chain),100-q.health])
	quit()
