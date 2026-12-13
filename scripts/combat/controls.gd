extends RefCounted

static func read(i: int) -> Dictionary:
	var prefix := "p%d_" % (i+1)
	var skill := Input.is_action_just_pressed(prefix+"skill")
	var guard := Input.is_action_pressed(prefix+"guard")
	return {axis=roundi(Input.get_axis(prefix+"left",prefix+"right")),
		jump=Input.is_action_just_pressed(prefix+"jump"), burst=Input.is_action_just_pressed(prefix+"dash"),
		attack=Input.is_action_just_pressed(prefix+"attack"), guard=guard and not skill,
		skill=skill, ultimate=skill and guard}

static func cpu(duel) -> Dictionary:
	var me = duel.players[1]
	var opponent = duel.players[0]
	var gap := int(opponent.x-me.x)
	var beat := int(duel.tick)%90
	if abs(gap)>me.moves[1].reach+6:
		return {axis=signi(gap),burst=abs(gap)>150 and beat==12}
	if beat>=64:
		return {guard=true}
	if beat==0 and me.energy>=50:
		return {skill=true,ultimate=me.energy==100}
	return {attack=beat in [10,19,29,50]}
