extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const R=D.Roster
var bad:=0
func _initialize():
	var f=FileAccess.open(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://v3_followups.csv",FileAccess.WRITE)
	if f==null:
		printerr("FAIL opening report ",FileAccess.get_open_error())
		quit(1)
		return
	f.store_line("attacker,target,trial,air_frame,guard,perfect,next_move,chain,damage,peak,ko")
	for a in R.COUNT:
		for b in R.COUNT:
			for trial in ["normal","skill","ranged","ultimate","guard","perfect","whiff","air","repeat","corner","buffer"]:
				var d=D.new()
				for i in 2:
					var id:int=[a,b][i]
					d.players[i].select(R.KINDS[id],id==R.SPIRIT_SLOT)
					if d.players[i].works:d.players[i].works.passive=true
				var p=d.players[0]
				var q=d.players[1]
				q.x=608 if trial=="corner" else 240
				p.x=q.x-(150 if trial=="whiff" else 40)
				p.energy=100
				var hit:=-1
				var block:=false
				var perfect:=false
				var chain:=false
				var next:=0
				var peak:=0
				var wait:=0
				for n in 260:
					var t:int=d.tick
					var input:={"jump":t==0,"attack":t==20}
					var target:={"jump":trial=="air" and t==0,"guard":trial=="guard" or (trial=="perfect" and t>=23)}
					if t==20 and trial=="air":input.attack=true
					if t>=29 and p.grounded:
						match trial:
							"skill":input.skill=true
							"ranged":input.ranged=true
							"ultimate":input.skill=true;input.ultimate=true
							"repeat":input.jump=p.state==p.State.FREE
							"buffer":input.attack=p.move==6 and p.age==p.moves[6].end-3
							_:input.attack=n%3==0
					if trial=="repeat" and t>40 and not p.grounded and p.vy>4:input.attack=true
					d.advance([input,target])
					if t==d.tick:continue
					if p.state==p.State.ATTACK and p.move!=6 and not next:next=p.move
					if q.state==q.State.STUN:wait+=1
					else:wait=0
					peak=maxi(wait,peak)
					for e in d.impacts:
						if e.move==6 and hit==-1:
							hit=d.tick
							block=e.blocked
							perfect=e.perfect
							if block and q.lock>9:bad+=1
						elif hit>0 and next and e.move==next and e.continued:chain=true
					if d.result!="":break
				if trial=="whiff" and hit>0:bad+=1
				if trial=="buffer" and hit>0 and next!=1:bad+=1
				f.store_line("%d,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d"%[a,b,trial,hit,int(block),int(perfect),next,int(chain),100-q.health,peak,int(q.health==0)])
	print("RISK pairs=",R.COUNT*R.COUNT," failures=",bad)
	quit(int(bad>0))
