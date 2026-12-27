extends RefCounted
## Immutable snapshot used by the loading gate, arena and authoritative simulation.
## Only complete teams can produce a battle ticket or pass the loading gate.
const Series=preload("res://scripts/combat/match_series.gd")
const Relay = preload("res://scripts/combat/relay.gd")
const Stages = preload("res://scripts/combat/stage_platforms.gd")
const Roster = preload("res://scripts/characters/roster.gd")


static func create(mode:Variant, pair:Variant, map_id:Variant, revision:Variant, session:Variant=0, series:Variant=[]) -> Dictionary:
	if not Series.valid(series) or not Relay.valid_pair(pair,mode) or not Stages.valid(map_id):
		return {}
	if typeof(revision)!=TYPE_INT or revision<1 or typeof(session)!=TYPE_INT or session<0:
		return {}
	var teams:Array = pair.duplicate(true)
	var codes := Relay.codes(teams,mode)
	var unique := []
	for side in teams:
		side.make_read_only()
		for slot in side:
			if not unique.has(slot):
				unique.append(slot)
	teams.make_read_only()
	codes.make_read_only()
	unique.make_read_only()
	var ticket := [session,revision,mode,map_id,codes[0],codes[1]]
	var score:Array=series.duplicate()
	score.make_read_only()
	ticket.append_array(score)
	ticket.make_read_only()
	var out := {mode=mode, teams=teams, map_id=map_id, revision=revision, session=session,
			codes=codes, slots=unique, ticket=ticket, series=score}
	out.make_read_only()
	return out


static func from_ticket(ticket:Variant) -> Dictionary:
	if not ticket is Array or ticket.size() not in [6,11]:
		return {}
	for value in ticket:
		if typeof(value)!=TYPE_INT:
			return {}
	var pair := Relay.lineup([ticket[4],ticket[5]],ticket[2])
	return create(ticket[2],pair,ticket[3],ticket[1],ticket[0],ticket.slice(6))


static func valid(config:Variant) -> bool:
	if not config is Dictionary or config.is_empty():
		return false
	var copy := from_ticket(config.get("ticket"))
	return not copy.is_empty() and copy==config and Relay.valid_pair(config.get("teams"),config.get("mode"))


static func apply(duel, config:Dictionary) -> bool:
	if not valid(config) or duel.relay!=null or duel.tick!=0:
		return false
	duel.river_enabled = Roster.IDS.find("yanqiu") in config.slots
	duel.finisher_enabled = Roster.IDS.find("qingya") in config.slots
	duel.card_finishers = true
	duel.guard_steps_enabled = true
	duel.series=config.series.duplicate()
	duel.map_id = config.map_id
	duel.platforms = Stages.for_map(config.map_id)
	if config.mode==Relay.TEAM:
		return duel.start_team(config.teams)
	duel.clock.start()
	for i in 2:
		var slot:int = config.teams[i][0]
		duel.players[i].select(Roster.KINDS[slot],slot==Roster.SPIRIT_SLOT)
	return true
