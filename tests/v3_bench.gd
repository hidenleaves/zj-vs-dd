extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const R=preload("res://scripts/characters/roster.gd")
class Bot extends "res://scripts/combat/ai_controller.gd":
	var delay:=6
	func _reaction_frames()->int:return delay
func _initialize():
	var out:=(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://v3_bench")
	var f:=FileAccess.open(out+".csv",FileAccess.WRITE)
	f.store_line("delay,p1,p2,result,hp1,hp2,frames")
	var specs={}
	var seed_offset:=int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size()>1 else 0
	for delay in [6,1]:
		for i in 7:
			for j in 7:
				var d=D.new()
				var bots=[]
				for k in 2:
					var id:int=[i,j][k]
					d.players[k].select(R.KINDS[id],id==2)
					d.poses[k]=D.motion_for(d.players[k])
					specs[R.IDS[id]]=d.players[k].moves
					var b=Bot.new(k,1,12345+seed_offset+k+7*i+j)
					b.delay=delay
					bots.append(b)
				for n in 2400:
					d.advance([bots[0].fight_input(d),bots[1].fight_input(d)])
					if d.result!="":break
				f.store_line("%d,%d,%d,%s,%d,%d,%d"%[delay,i,j,d.result,d.players[0].health,d.players[1].health,d.tick])
				f.flush()
	FileAccess.open(out+".json",FileAccess.WRITE).store_string(JSON.stringify(specs,"  "))
	quit()
