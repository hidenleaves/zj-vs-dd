extends SceneTree
const Roster=preload("res://scripts/characters/roster.gd")
func _initialize(): call_deferred("run")
func run():
	var dest=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	var prefs=root.get_node("GameInput")
	prefs.training=true
	prefs.shake=false
	prefs.map_id=0
	var a=load("res://scenes/arena.tscn").instantiate()
	root.add_child(a)
	a.set_physics_process(false)
	a.debug_suppress_combat_fx = OS.get_cmdline_user_args().has("clean")
	for slot in 7:
		prefs.roster=[Roster.KINDS[slot],1]
		prefs.xuanling=[slot==2,false]
		for move in [1,4,5,8,6]:
			a._restart()
			var f=a.players[0]
			if not f.moves.has(move):continue
			f.energy=100
			f.x=235
			a.players[1].x=235+({1:41,4:[78,81,120,52,48,142,107][slot],5:80,8:151,6:40}[move])
			if move==6:
				f.grounded=false
				f.y=-18
				f.vy=1
			var key=Roster.IDS[slot]+"_"+str(move)
			var n=0
			var damage=[]
			for i in 235:
				var input={}
				if i==0:input={attack=move in [1,6],skill=move in [4,5],ultimate=move==5,ranged=move==8}
				if move==1 and f.state==f.State.ATTACK and i>0 and i%2==0 and f.moves[f.move].link:input={attack=true}
				var hp=a.players[1].health
				a._advance_match([input,{}])
				if hp>a.players[1].health:damage.append([f.move,hp-a.players[1].health])
				if i%(4 if move==5 else 2)==0:
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(dest+"/"+key+"_%03d.png"%n)
					n+=1
				if i>12 and f.state==f.State.FREE and a.duel.wolves[0].is_empty() and (move!=8 or i>38):break
			print(key," ",n," ",a.players[1].health," ",damage)
	await preload("res://tests/support/arena_teardown.gd").release(a,a)
	quit()
