extends RefCounted
## One ledger per victim. Keys are stable move families, values identify a cast,
## never an animation frame. All entries expire together at an actionable gap.
const Roster = preload("res://scripts/characters/roster.gd")
const PERCENT := [100,100,85,70,55,40,20,0]

static func family(owner, move:int) -> String:
	var key:=Roster.character_id(owner.kind,owner.spirit)+"/"+str(move)
	if owner.kind==7 and owner.umbrella.phase==2:key+="/night"
	if move==8 and (owner.flying_sword or owner.spear_counter):key+="/guard"
	return key

static func accept(target, family_id:String, serial:int, impact:Dictionary) -> void:
	if target.health<=0 or target.state!=target.State.STUN or impact.blocked:
		return
	var history:Dictionary=target.control_history
	var entry:Vector2i=history.get(family_id,Vector2i(-1,0))
	if entry.x!=serial:
		entry=Vector2i(serial,mini(PERCENT.size(),entry.y+1))
		history[family_id]=entry
	var pct:int=PERCENT[entry.y-1]
	impact.family=family_id
	impact.instance=serial
	impact.repeat_count=entry.y
	impact.retention=pct
	# Round once, after armor, landing extensions and character modifiers.
	if pct<100:
		target.lock=(target.lock*pct+50)/100
		if target.lock==0:
			target.fallen=false
			target.juggled=false
			target.recoil=0
			# A zero-frame hit may interrupt the animation, never launch or
			# ground the target again. Keep STUN until the next input sample.
			if target.y==target.support_y and target.vy<0:
				target.grounded=true
				target.vy=0
	impact.control_frames=target.lock
