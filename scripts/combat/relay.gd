extends RefCounted
const R=preload("res://scripts/characters/roster.gd")
const F=preload("res://scripts/combat/fighter.gd")
const NET=[2,0,1,3,4,5,6]
const READY=66
const LIMIT=60*99
var teams:Array
var cursor:=[0,0]
var rows:=[[],[]]
var remaining:=LIMIT
var elapsed:=0
var ready:=0
var serial:=0
var ended:=""
var finish_move:=0
var timed:=false

static func valid(ids:Array)->bool:
	if ids.size()!=3:return false
	var seen:={}
	for id in ids:
		if typeof(id)!=TYPE_INT or id<0 or id>6 or seen.has(id):return false
		seen[id]=true
	return true

static func encode(ids:Array)->int:
	return 1000+ids[0]*49+ids[1]*7+ids[2] if valid(ids) else -1

static func decode(code:int)->Array:
	var v:=code-1000
	if v<0 or v>=343:return []
	var ids:=[v/49,(v/7)%7,v%7]
	return ids if valid(ids) else []

static func legal(code:int)->bool:
	return (code>=0 and code<7) or not decode(code).is_empty()

static func lead(code:int)->int:
	var ids:=decode(code)
	return code if ids.is_empty() else NET.find(ids[0])

static func lineup(codes:Array)->Array:
	if codes[0]<1000:return []
	var pair:=[]
	for code in codes:
		var ids:=decode(code)
		if ids.is_empty():
			var a:int=NET[code]
			ids=[a,(a+2)%7,(a+4)%7]
		pair.append(ids)
	return pair

func _init(pair:Array):
	teams=pair.duplicate(true)
	for i in 2:
		for id in teams[i]:
			rows[i].append({slot=id,hp=100,kills=0,damage=0,skills={},perfect=0,chain=0,best=0})

func current(i:int)->Dictionary:
	return rows[i][mini(2,cursor[i])]

func observe(d):
	remaining-=1
	for i in 2:current(i).hp=d.players[i].health
	for e in d.impacts:
		var r:=current(e.source)
		if e.get("perfect",false):current(1-e.source).perfect+=1
		var dealt:int=e.get("actual_damage",0)
		r.damage+=dealt
		r.skills[e.move]=int(r.skills.get(e.move,0))+dealt
		if not e.blocked and dealt>0:
			r.chain=r.chain+1 if e.get("continued",false) else 1
			r.best=maxi(r.best,r.chain)
			if not d.players[1-e.source].health:finish_move=e.move
	if remaining<=0 and d.pending_result=="":
		timed=true
		var diff:int=d.players[0].health-d.players[1].health
		d.result="DRAW" if diff==0 else "P1 WINS" if diff>0 else "P2 WINS"

func settle(d):
	ended=d.result
	for i in 2:
		current(i).hp=d.players[i].health
		if ended=="DRAW" or ended=="P%d WINS"%[2-i]:
			cursor[i]+=1
		else:
			current(i).kills+=1
	if cursor.max()>=3:
		d.result="DRAW" if cursor.min()==3 else "P1 WINS" if cursor[1]==3 else "P2 WINS"
		return
	d.result=""
	d.pending_result=""
	d.cinematic={}
	d.freeze=0
	d.guard_held=[false,false]
	d.wolves=[{},{}]
	d.impacts.clear()
	d.matrix_pre.clear()
	serial+=1
	ready=READY
	remaining=LIMIT
	for i in 2:
		var r:=current(i)
		var width:int=d.players[i].right_wall+32
		var p:=F.new(width/4*(1+2*i))
		p.select(R.KINDS[r.slot],r.slot==2)
		p.right_wall=width-32
		p.face=1-2*i
		p.energy=0
		p.health=mini(100,r.hp+15)
		r.hp=p.health
		r.chain=0
		d.players[i]=p
		d.poses[i]=d.motion_for(p)
		if d.poses[i]!=null:d.poses[i].advance(p)
