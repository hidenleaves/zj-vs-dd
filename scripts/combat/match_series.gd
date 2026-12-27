extends RefCounted
## A ticket contains the score *before* the game. Re-rendering a result,
## reconnecting or receiving a duplicate packet can never add another win.
## BO1 retains the original six integers. Longer sets append five more:
## length, P1 score, P2 score, completed games, previous winner (-1 = draw).
const LENGTHS:=[1,3,5]
const TITLE:={1:"一局定胜",3:"三局两胜",5:"五局三胜"}

static func fresh(length:int)->Array:
	return [length,0,0,0,-1] if length in [3,5] else []

static func length_of(s:Array)->int:return 1 if s.is_empty() else s[0]
static func active(s:Array)->bool:return not s.is_empty() and s[3]>0
static func won(s:Array)->bool:return not s.is_empty() and maxi(s[1],s[2])>=int(s[0])/2+1

static func valid(s:Variant)->bool:
	if not s is Array:return false
	if s.is_empty():return true
	if s.size()!=5:return false
	for n in s:
		if typeof(n)!=TYPE_INT:return false
	if s[0] not in [3,5] or s[1]<0 or s[2]<0 or s[3]<0 or s[3]>=2147483647 or s[4] not in [-1,0,1]:return false
	if won(s) or s[1]+s[2]>s[3]:return false
	if s[4]==-1:return s[3]==0 or s[3]>s[1]+s[2]
	return s[1+s[4]]>0

static func after(s:Array,result:String)->Array:
	if s.is_empty() or result not in ["DRAW","P1 WINS","P2 WINS"]:return []
	var next:=s.duplicate()
	next[3]+=1
	next[4]=["P1 WINS","P2 WINS"].find(result)
	if next[4]>=0:next[1+next[4]]+=1
	return next

static func fixed(s:Array,side:int)->bool:
	# On a drawn game both rosters carry over. Neither player was defeated.
	return active(s) and (s[4]<0 or s[4]==side)

static func caption(s:Array)->String:
	if s.is_empty():return TITLE[1]
	return "%s  %d∶%d"%[TITLE[s[0]],s[1],s[2]]
