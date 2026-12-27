extends RefCounted
## Presentation-only actors. Never animate the live pose: it also supplies pixel contacts.
const D=preload("res://scripts/combat/duel.gd")
const F=D.Fighter
const S=F.State
const Blades=preload("res://scripts/presentation/intro_blades.gd")
const Fighters=preload("res://scripts/presentation/intro_fighters.gd")
const Page=preload("res://scripts/presentation/intro_art.gd")
const Dialogue=preload("res://scripts/presentation/intro_dialogue.gd")
const FIRST:=6
const REPLY:=FIRST+D.BoutClock.SOLO_ENTRANCE
const SOLO:=FIRST
const LENGTH:=D.BoutClock.SOLO_ENTRANCE-18
const ACCENT:=60
const SETTLE:=D.BoutClock.SOLO_ENTRANCE-FIRST-LENGTH
var duration:=D.BoutClock.ENTRANCE
var actors:=[]
var motions:=[]
var lines:Array[Dictionary]=[]
var bond:=""
var elapsed:=0
var entrants:=3
var left:=0
var origin:=0
var _ids:Array[String]=[]
var pages:Array[Page]=[]


func start(d,mask:int):
	actors.clear()
	motions.clear()
	_ids.clear()
	pages.clear()
	entrants=mask
	lines.clear()
	var a=d.players[0]
	var b=d.players[1]
	# The fox recognizes the fan only in a full opening. No extra line.
	var schedule:=D.BoutClock.bond_for(D.Roster.character_id(a.kind,a.spirit),D.Roster.character_id(b.kind,b.spirit)) if mask!=0 else ""
	duration=D.BoutClock.entrance_for(mask,schedule)
	bond=schedule if mask==3 or Dialogue.BONDS.has(schedule) else ""
	elapsed=0
	origin=d.tick
	left=0 if d.players[0].x<=d.players[1].x else 1
	for i in 2:
		var live:F=d.players[i]
		var p:=F.new(live.x)
		p.right_wall=live.right_wall
		p.select(live.kind,live.spirit)
		p.y=live.y
		p.support_y=live.support_y
		p.grounded=live.grounded
		p.face=live.face
		p.direction=p.face
		if mask!=0:
			p.set_meta(&"entrance_origin",origin)
			if live.kind==0 and not live.spirit:p.set_meta(&"entry_duration",duration)
		p.aim_x=d.players[1-i].x
		p.aim_y=d.players[1-i].y
		if not live.umbrella.is_empty():
			p.umbrella=live.umbrella.duplicate(true)
			p.moves=live.moves.duplicate(true)
		if p.works:
			if live.works.seat>=0:p.works.inherit_companion(p,i,live.works)
			else:p.works.reset(p,i)
			Fighters.sync_bird(p,0,origin,duration)
		var id:=D.Roster.character_id(p.kind,p.spirit)
		_ids.append(id)
		pages.append(Page.new(id,p) if ((mask & (1<<i)) or sword_relay()) and id in D.Roster.ENTRY else null)
		if pages[i]:
			pages[i].duel_pair=bond=="sword"
			pages[i].answer=i!=left
			pages[i].relay_pair=sword_relay()
		# The gameplay idle has a fox baked into it. The bell must ring before
		# the first fox is visible, including when waiting for the right reply.
		if pages[i] and id=="xuanling":pages[i].wait_for_bell(p,first_tick(i))
		actors.append(p)
		var pose=D.motion_for(p)
		if id=="yanchi":
			# Phase the six idle cels so the final full shot hands the exact
			# first fighting drawing back to the arena, including on relay.
			pose.time=posmod(-duration,48)
		if pose:pose.advance(p)
		# A waiting entrant stays offstage. A surviving Yan Chi stays visible.
		if id=="yanchi" and (entrants & (1<<i)):
			pose.set_meta(&"lance_entry",Blades.Spear.new(p))
		motions.append(pose)
	# Single exchanges use short edits of the matching original voices.
	if sword_relay():
		lines=Dialogue.sword_relay(_ids,left)
		return
	if mask==3:
		for i in 2:
			actors[i].set_meta(&"intro_bond",bond)
	for i in [left,1-left]:
		var begin:=first_tick(i)
		if begin<0:continue
		var order:=2 if mask!=3 else int(i!=left)
		var line:=Dialogue.phrase(_ids[i],i,order,"sword" if bond=="sword" else "",_ids[left],begin,LENGTH)
		if not line.is_empty():lines.append(line)


func sword_relay()->bool:
	return entrants in [1,2] and bond=="sword"


func line_index()->int:
	for n in lines.size():
		var line:=lines[n]
		if elapsed>=line.cue-Dialogue.LEAD and elapsed<line.end:return n
	return -1


func first_tick(i:int)->int:
	if not (entrants & (1<<i)):return -1
	if entrants!=3:return SOLO
	# Center the same drawings and sounds in each actor's allotted interval.
	return FIRST if i==left else REPLY


func local_tick(i:int)->int:
	var begin:=first_tick(i)
	var t:=elapsed-begin
	return t if begin>=0 and t>=0 and t<LENGTH else -1


func active_side()->int:
	if local_tick(0)>=0:return 0
	return 1 if local_tick(1)>=0 else -1


func sync(target:int):
	# Sample missed poses in order on catch-up. The art samplers have local
	# wrist, sleeve and companion clocks independent of combat state.
	while elapsed<target:
		elapsed+=1
		for i in 2:
			var p:F=actors[i]
			var pose=motions[i]
			var t:=local_tick(i)
			var page:=pages[i]
			if page:page.rest(p)
			p.state=S.FREE
			p.age=0
			p.move=0
			if p.works:Fighters.sync_bird(p,elapsed,origin,duration)
			if t>=0:
				p.set_meta(&"entrance_tick",t)
			elif p.has_meta(&"entrance_tick"):
				p.remove_meta(&"entrance_tick")
				if p.works:pose.age=-1
				elif _ids[i]=="yanqiu":pose.time=-1
			if _ids[i]=="yanqiu":pose.rest=0
			if t<0 and _ids[i]=="shenbaiye":
				# Rest >42 invites the butterfly. Only the soloist may do that.
				pose.actions.rest=0
			if elapsed>=duration-SETTLE and page and page.part==Fighters:
				Fighters.settle(_ids[i],pose,duration-elapsed)
			if pose:pose.advance(p)
			if page:
				# Continue holding the recognition pose through the other
				# close-up until both actors re-enter the same shot.
				if page.relay_pair:t=elapsed
				elif page.duel_pair and elapsed>=first_tick(i)+LENGTH:
					t=elapsed-first_tick(i) if page.id=="qingya" else LENGTH-1
				var shared:=elapsed-D.BoutClock.ENTRANCE if not bond.is_empty() else -1
				if page.id=="xuanling" and elapsed<first_tick(i):
					page.wait_for_bell(p,first_tick(i)-elapsed)
				else:page.sample(p,pose,t,shared)
			if elapsed>=duration-SETTLE and page and page.part==Blades:
				Blades.settle(_ids[i],pose,duration-elapsed)
