extends RefCounted
## V2 hit-confirm paths, sampled only by the public simulation input queue.
## No rule reads wall time, current animation, the opponent's command, or a HUD.
const R=preload("res://scripts/characters/roster.gd")
const WINDOWS:={
	# Skill sources, ultimate sources, awarded energy on a clean skill hit.
	"zj":[[1,2],[2],3], "boxer":[[1,2,3],[3],4],
	"xuanling":[[1,2],[2],3], "naruto":[[1,2],[2],3],
	"yanqiu":[[2,10],[10],4], "xuanyi":[[1,2],[2],3],
	"qingya":[[1,2],[2],3], "yanchi":[[1,2,3],[3],4],
	"shenbaiye":[[1,2,3,7,10],[7],0], "moqianji":[[1,2,3,7],[7],0],
}
const EXACT_INPUTS:=3

static func row(p)->Array:
	return WINDOWS[R.character_id(p.kind,p.spirit)]

static func observe(p,input:Dictionary,enabled:bool)->void:
	p.versus_flow=enabled
	if not enabled or p.state!=p.State.ATTACK or not p.moves[p.move].link:return
	# The tick of contact is zero. Hit stop still consumes one real sample
	# per committed frame. A network stall never reaches this method.
	if p.flow.has("since"):p.flow.since+=1
	if not input.get("skill",false):return
	p.flow.tries=mini(2,int(p.flow.get("tries",0))+1)
	var since:=int(p.flow.get("since",-1))
	var accent:=maxi(1,int(p.moves[p.move].pause))
	p.flow.timed=(p.flow.tries==1 and not input.get("ultimate",false) and
		since>=accent and since<accent+EXACT_INPUTS)

static func arm(p,event:Dictionary)->void:
	if p.hits==1 and not event.blocked and event.spec.link:
		p.flow.since=0

static func interval(p,spec:Dictionary)->Vector2i:
	var start:=int(spec.get("link_start",spec.start+spec.active))
	var end:=int(spec.get("link_end",spec.start+7))
	if p.spirit and p.move==2:return Vector2i(14,19)
	if p.kind==2:return Vector2i(spec.start+spec.active,mini(end,int(spec.end)))
	return Vector2i(start,mini(end,int(spec.end)))

static func consume(p,spec:Dictionary)->bool:
	if not p.versus_flow or not p.confirmed or p.command not in [4,5] or not spec.link:return false
	var cfg:=row(p)
	var id:=int(p.command)
	if p.move not in cfg[id-4]:return false
	var window:=interval(p,spec)
	if p.age<window.x or p.age>window.y or not p.grounded:return false
	if p.kind==7:
		if not p.Moves.RULES.shenbaiye.can_start(p,id):return false
	elif p.energy<(100 if id==5 else 50):return false
	var bonus:=int(cfg[2]) if id==4 and p.flow.get("timed",false) else 0
	var old:=int(p.action_serial)
	p.begin(id)
	if old==p.action_serial:return false
	if bonus:p.flow.bonus=bonus
	return true
