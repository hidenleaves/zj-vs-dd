extends RefCounted

static func read(i: int) -> Dictionary:
	var prefix := "p%d_" % (i+1)
	var skill := Input.is_action_just_pressed(prefix+"skill")
	var guard := Input.is_action_pressed(prefix+"guard")
	return {axis=roundi(Input.get_axis(prefix+"left",prefix+"right")),
		jump=Input.is_action_just_pressed(prefix+"jump"), burst=Input.is_action_just_pressed(prefix+"dash"),
		attack=Input.is_action_just_pressed(prefix+"attack"), guard=guard and not skill,
		ranged=Input.is_action_just_pressed(prefix+"ranged"), skill=skill, ultimate=skill and guard}

static func cpu(duel) -> Dictionary:
	var me = duel.players[1]
	var opponent = duel.players[0]
	var gap := int(opponent.x-me.x)
	var beat := int(duel.tick)%90
	if me.kind==3:
		if me.state==me.State.ATTACK and me.confirmed and me.move in [1,2]:
			return {attack=true}
		if me.state==me.State.FREE and not me.ink.is_empty() and me.can_ranged() and me.ink.age>36:
			if absi(gap)<68 and absi(me.x-me.ink.x)>32:
				return {ranged=true}
		if me.state==me.State.FREE and me.ink_cooldown==0 and absi(gap)<=80 and beat==18:
			return {ranged=true}
	if me.kind==1 and me.state==me.State.ATTACK and me.confirmed and me.move in [1,2,3]:
		return {attack=true}
	if me.spirit:
		if me.state==me.State.FREE and me.energy==100 and abs(gap)<158 and beat%30==0:
			return {skill=true,ultimate=true}
		if me.state==me.State.ATTACK and me.confirmed and me.move in [1,2,3]:
			return {attack=true}
		if me.state==me.State.FREE and abs(gap)>95 and abs(gap)<215 and beat==18:
			return {ranged=true}
	elif me.kind==2 and me.state==me.State.FREE and abs(gap)>105 and abs(gap)<360 and beat==18:
		return {ranged=true}
	if abs(gap)>me.moves[1].reach+6:
		return {axis=signi(gap),burst=abs(gap)>150 and beat==12}
	if beat>=64:
		return {guard=true}
	if beat==0 and me.energy>=50:
		return {skill=true,ultimate=me.energy==100}
	return {attack=beat in [10,19,29,50]}
