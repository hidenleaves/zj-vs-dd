extends RefCounted

# Send both commands through the same queued input path used by local controls.
# Never set positions or advance the simulation from the test harness.
static func check_drop(tree: SceneTree, net, height: int) -> bool:
	var arena = tree.current_scene
	var jumped := false
	var dropped := false
	for i in arena.battle_intro.duration+390:
		await tree.physics_frame
		if not is_instance_valid(arena) or net.phase != net.PLAY: return false
		if net.countdown > 0: continue
		if not jumped:
			net.actions.sample({jump=true})
			jumped=true
			continue
		var a=arena.players[0]
		var b=arena.players[1]
		if not a.grounded or not b.grounded: continue
		if not dropped and a.y==height and b.y==height:
			net.actions.sample({drop=true})
			dropped=true
		elif dropped and a.y==0 and b.y==0:
			print("DROP_REMATCH_OK seat=",net.seat," from=",height," tick=",arena.duel.tick)
			if net.seat==0: await tree.create_timer(.25).timeout
			return true
	return false
