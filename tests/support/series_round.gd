extends RefCounted
## Extra intermission scenario shared by dedicated peers and direct loopback.
static func enabled()->bool:
	return "--series" in OS.get_cmdline_user_args()

static func open(tree:SceneTree,net)->bool:
	if not enabled():return true
	if net.seat==0 and not net.choose_length(3):return false
	var end:=Time.get_ticks_msec()+4500
	while Time.get_ticks_msec()<end:
		if net.draft.state.series==[3,0,0,0,-1] and not net.draft.waiting():return true
		await tree.process_frame
	return false

static func resume(tree:SceneTree,net,result:String)->bool:
	if not enabled():return true
	var end:=Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<end and (net.phase!=net.ROOM or not net.draft.state.Series.active(net.draft.state.series)):
		await tree.process_frame
	if net.phase!=net.ROOM:return false
	var prior:int=["P1 WINS","P2 WINS"].find(result)
	var e=net.draft.state
	var expected:=[3,int(prior==0),int(prior==1),1,prior]
	if e.series!=expected or net.votes.has(true) or not net.sealed.is_empty():return false
	if net.mode==1 and prior>=0:
		var losing:=1-prior
		var old:int=e.singles[losing]
		var next:int=7 if old!=7 else 4
		if net.seat==losing and not net.choose(e.Roster.network_id(next),false):return false
		while (e.singles[losing]!=next or net.draft.waiting()) and Time.get_ticks_msec()<end:
			await tree.process_frame
		if e.singles[losing]!=next:return false
	print("SET_REOPEN phase=",net.phase," seat=",net.seat," score=",e.series," roster=",e.pair())
	return net.choose(net.choices[net.seat],true)
