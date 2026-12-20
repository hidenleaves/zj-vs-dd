extends RefCounted
## This class only handles the intervals between duels. Battle rules stay in Duel.
const Roster=preload("res://scripts/characters/roster.gd")
const HEROES:=[2,0,1,4,5,6]
const RIVALS:=[0,1,4,2,5,6]
const LEVELS:=[[0,1,1,2,2,3],[1,2,3,3,4,5]]
const STYLES:=["踏云","登峰"]
const TRAITS:={
	0:"近身连击  ·  钢铁之躯", 1:"贴身压制  ·  追击重拳",
	2:"灵狐助战  ·  四段追踢", 4:"墨印换位  ·  笔锋五连",
	5:"飞扇牵引  ·  血步突袭", 6:"剑意蓄势  ·  远近穿梭",
}
const ADVICE:={
	0:"拉开一步避过重拳，等对方收招再靠近。",
	1:"防住近身拳，趁对方收招时反击。",
	2:"看准上勾拳后的后撤，留意脚下的灵狐。",
	4:"盯住墨印的位置，换位时及时转身防御。",
	5:"飞扇离手后抓紧贴身，留意回旋的扇锋。",
	6:"剑光亮起时准备防御，留意对手的剑意。",
}
const SUPPLY:=35
const MAX_RETRIES:=2
var hero_index:=0
var difficulty:=0
var wins:=0
var hp:=100
var energy:=50
var retries:=MAX_RETRIES
var ticks:=0
var best_chain:=0
var last:Dictionary={}
var results:Array[Dictionary]=[]
var has_record:=false

func reset():
	wins=0
	hp=100
	energy=50
	retries=MAX_RETRIES
	ticks=0
	best_chain=0
	last={}
	has_record=false
	results.clear()

func hero()->int:
	return HEROES[hero_index]

func opponent()->int:
	return RIVALS[mini(wins,RIVALS.size()-1)]

func level()->int:
	return LEVELS[difficulty][mini(wins,RIVALS.size()-1)]

static func fighter(slot:int)->String:
	return Roster.CHARACTER_NAMES[Roster.IDS[slot]]

static func time_text(t:int)->String:
	return "%02d:%02d"%[t/3600,t/60%60]

func complete()->bool:
	return wins==RIVALS.size()

func summary()->Dictionary:
	return {"wins":wins,"ticks":ticks,"retries":retries,"hp":hp}

func finish(winner:String,health:int,played:int,combo:int) -> String:
	if complete() or winner not in ["P1 WINS","P2 WINS","DRAW"]:return ""
	ticks+=maxi(1,played)
	best_chain=maxi(best_chain,combo)
	last={"result":winner,"hp":health,"ticks":played,"combo":combo,"level":level(),"rival":opponent(),"stage":wins}
	results.append(last)
	if winner=="P1 WINS":
		hp=clampi(health,1,100)
		wins+=1
		return "clear" if complete() else "rest"
	return "lost" if retries>0 else "end"

func provision(heal:bool):
	if heal:hp=mini(100,hp+SUPPLY)
	energy=50 if heal else 100

func retry(spent_ticks:=0)->bool:
	if retries<=0 or complete():return false
	retries-=1
	hp=100
	energy=50
	ticks+=maxi(0,spent_ticks)
	return true
