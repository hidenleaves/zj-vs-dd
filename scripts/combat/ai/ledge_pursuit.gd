extends RefCounted
## Navigation assistance for opponents on separate one-way floors. It only
## suggests ordinary input, never writes a fighter, contact, or movement state.
const Fighter=preload("res://scripts/combat/fighter.gd")
const APEX:=105 # normal jump velocity -14 followed by 1 gravity per tick
const NAV_FRAMES:=138
const MELEE_STEP:=24 # Short differences still allow a grounded exchange.
const DELAYS:=[114,101,90,78,68,60]
var active:=false
var target:=0
var from_y:=0
var goal_y:=0
var until:=0
var last_hp:=[100,100]
var stable_since:=0
var next_observe:=0
var last_tick:=-1
var observed_height:=0
var observed_x:=0
var direction:=1
var plans:=0

func steer(duel,seat:int,difficulty:int,raw:Dictionary,foe:Dictionary={})->Dictionary:
	# Never look up a live opponent from a route planner. Use the same delayed
	# observation as spacing and combat, even for health and platform changes.
	if foe.is_empty() or duel.platforms.is_empty() or duel.result!="" or duel.pending_result!="":return raw
	var now:int=duel.tick
	if now<last_tick:
		active=false
		stable_since=now
		next_observe=now
	last_tick=now
	var me:Fighter=duel.players[seat]
	if me.health!=last_hp[0] or foe.health!=last_hp[1]:
		last_hp=[me.health,foe.health]
		stable_since=now
		active=false
	if not duel.cinematic.is_empty() or duel.freeze>0:return raw
	if now>=next_observe:
		next_observe=now+9
		if foe.grounded:
			observed_height=foe.support_y
			observed_x=foe.x
		if me.grounded and foe.grounded and absi(me.support_y-foe.support_y)<MELEE_STEP and not active:
			active=false
			stable_since=now
		elif not active and foe.grounded and me.grounded and now-stable_since>=DELAYS[difficulty]:
			_plan(duel.platforms,me,now)
	if not active:return raw
	if now>=until:
		active=false
		stable_since=now
		return raw
	if me.state in [Fighter.State.STUN,Fighter.State.DOWN,Fighter.State.RISE,Fighter.State.BLOCK]:
		return raw
	if me.state==Fighter.State.ATTACK:
		return raw if me.confirmed else {}
	if me.grounded and absi(me.support_y-observed_height)<MELEE_STEP:
		if absi(me.x-observed_x)>46:return {"axis":signi(observed_x-me.x)}
		active=false
		stable_since=now
		return raw
	if me.grounded and me.support_y!=from_y:
		# Continue from the new floor before a normal can walk the fighter
		# off the lip of the bridge. Keep the last observed destination.
		active=false
		_plan(duel.platforms,me,now)
		if not active:return raw
	var dx:=target-me.x
	var axis:=signi(dx) if absi(dx)>2 else 0
	if not me.grounded:
		if not me.air_used and absi(me.y-observed_height)<=26 and absi(me.x-observed_x)<=49:
			return {"attack":true}
		return {"axis":axis}
	if goal_y<from_y:
		# On a broken span the desired landing may be farther than the usual
		# run-up. Use the last supported step, not a point over the gap.
		var at_lip:=false
		if from_y<0:
			for s:Dictionary in duel.platforms:
				if s.y!=from_y or me.x<=s.x_from or me.x>=s.x_to:continue
				var ahead:int=me.x+axis*4
				at_lip=ahead<=s.x_from or ahead>=s.x_to
				break
		if absi(dx)<=42 or at_lip:return {"jump":true,"axis":axis}
		return {"axis":axis}
	# The surfaces only catch downward motion. Reach a real edge before descending.
	return {"axis":direction,"burst":me.cooldown==0 and (absi(dx)>64 or absi(dx)<32)}

func _plan(surfaces:Array,me:Fighter,now:int):
	from_y=me.support_y
	goal_y=observed_height
	var best:=INF
	var found:=false
	for s:Dictionary in surfaces:
		var left:=maxi(32,s.x_from+3)
		var right:=mini(me.right_wall,s.x_to-3)
		if goal_y>from_y:
			if s.y!=from_y or me.x<=s.x_from or me.x>=s.x_to:continue
			for edge in [int(s.x_from)-12,int(s.x_to)+12]:
				if edge<32 or edge>me.right_wall:continue
				var cost:=absf(me.x-edge)+absf(observed_x-edge)*.28
				if cost<best:
					target=edge
					best=cost
					found=true
		else:
			if s.y>=from_y or s.y<from_y-APEX or s.y<observed_height:continue
			var same:bool=s.y==observed_height and observed_x>s.x_from and observed_x<s.x_to
			var facing:=1 if me.x<observed_x else -1
			var desired:=observed_x-facing*48 if same else observed_x
			var landing:=clampi(desired,left,right)
			if same and absi(landing-observed_x)<39:
				landing=clampi(observed_x+facing*48,left,right)
			var cost:=absf(observed_x-landing)*.65+absf(me.x-landing)*.30+absf(s.y-observed_height)*2.0
			if same:cost-=300.
			if cost<best:
				target=landing
				goal_y=s.y
				best=cost
				found=true
	if not found:
		stable_since=now
		return
	direction=1 if target>me.x else -1
	until=now+NAV_FRAMES
	active=true
	plans+=1
