extends SceneTree
const Duel=preload("res://scripts/combat/duel.gd")
func _initialize():
	for mode in ["kick","block","miss","wave","wolf","naruto"]:
		var d=Duel.new()
		var p=d.players[0]
		var q=d.players[1]
		p.select(0 if mode=="wolf" else 2 if mode=="naruto" else 1,mode=="wolf")
		q.select(2)
		p.energy=100
		q.x= p.x+ (450 if mode=="miss" else 240 if mode=="wave" else 42 if mode=="naruto" else 120)
		var hits=[]
		var height=0
		for j in 170:
			var hp=q.health
			d.advance([{attack=j==0 and mode=="naruto",skill=j==0 and mode!="naruto",ultimate=mode=="wave"},{guard=mode in ["wave","block"]}])
			if hp!=q.health:hits.append([j,q.health])
			height=mini(p.y,height)
		var expected={"kick":78,"block":100,"miss":100,"wave":58,"wolf":82,"naruto":94}
		if q.health!=expected[mode] or (mode=="wave" and hits[0][0]<60) or not d.wolves[0].is_empty() or (mode=="kick" and height>-50):
			printerr("FAIL ",mode,hits)
			quit(1)
			return
	var d=Duel.new()
	var a=d.players[0]
	var b=d.players[1]
	a.select(0,true)
	b.select(1)
	b.x=230
	for j in 11: d.advance([{skill=j==0},{}])
	assert(d.wolves[0].hp==30)
	b.energy=100
	b.begin(5)
	b.age=60
	d.advance([{},{}])
	assert(d.wolves[0].is_empty())
	print("SPECIALS_OK")
	quit()
