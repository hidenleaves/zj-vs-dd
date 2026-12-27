extends SceneTree
const Draft=preload("res://scripts/net/selection_sync.gd")
const Relay=Draft.Relay
const R=Draft.Editor.Roster
var failed:=0
var total:=0

func check(ok:bool,why:String):
	total+=1
	if ok:return
	failed+=1
	if failed<8:printerr("FAIL ",why)

func see(auth,seat:int)->Dictionary:
	if auth.has_method("for_seat"):return auth.for_seat(seat)
	return auth.packet()

func _initialize():
	var auth:=Draft.new()
	var cases:=0
	var rows:=[[4,2,0],[8,9,5]]
	for a in R.COUNT:
		for b in R.COUNT:
			for c in R.COUNT:
				if a==b or c==a or b==c:continue
				cases+=1
				auth.open()
				auth.state.teams=[rows[0].duplicate(),[a,b,c]]
				auth.state.refresh_preview()
				var display:=[]
				for slot in R.ORDER:
					if slot in [a,b,c]:display.append(slot)
				var pkt:=see(auth,0)
				check(Draft.valid(pkt) and pkt.team_rows==[rows[0],display],"stable order")
				check(pkt.choices[1]==Relay.encode(display) and pkt.team_codes[1]==Relay.encode(display),"all aliases redacted")
				var view:=Draft.Editor.new()
				auth.copy_view(view,0)
				check(view.teams==pkt.team_rows and auth.state.teams[1]==[a,b,c],"host UI cannot expose direct order")
				var guests:=[Draft.new(),Draft.new()]
				for i in 2:
					check(guests[i].install(see(auth,i),true)>0,"install")
				var receipt:Array=guests[0].state.config().ticket
				var before:=auth.state.revision
				var order:=cases%2
				for j in 2:
					var i:=(j+order)%2
					var ballot:Dictionary=guests[i].propose(i,Draft.Action.VOTE,1)
					check(auth.accept(i,ballot),"ready ticket references visible roster")
					for k in 2:
						var fresh:=see(auth,k)
						check(guests[k].install(fresh)>0 and not guests[k].waiting(),"both ACK")
					if j==0:check(guests[0].state.teams[1]==display and not auth.state.can_start(),"keep secret until second")
				check(guests[0].state.config()==auth.state.config() and guests[1].state.config()==auth.state.config(),"reveal both exact")
				check(auth.state.can_start() and auth.state.revision==before+1 and not auth.matches(receipt),"never accept a redacted loader receipt")
				check(guests[0].install(pkt)==Draft.Result.OLD,"late edit cannot hide a reveal")
				auth.state.reset_locks()
				check(see(auth,0).team_rows==auth.state.teams,"rematch is already public")
				auth.invalidate()
				check(see(auth,0).team_rows[1]==display,"start over safely")
	auth.open()
	auth.state.teams=rows.duplicate(true)
	auth.state.teams[1]=[9,4]
	check(see(auth,0).team_rows[1]==[4,9] and see(auth,0).choices[1]==-1,"partial rows redacted")
	auth.open(true)
	auth.state.teams=rows.duplicate(true)
	check(see(auth,0).team_rows==rows,"CPU team disclosed")
	check(cases==R.COUNT*(R.COUNT-1)*(R.COUNT-2),"each legal permutation")
	print("ORDER cases=",cases," checks=",total," failures=",failed)
	quit(int(failed>0))
