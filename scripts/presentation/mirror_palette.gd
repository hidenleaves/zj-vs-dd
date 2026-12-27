extends RefCounted
## Dark textile, lit textile and the counter-colour on ties / hardware.
## Keyed by the public character ID, never by team order or player settings.
const R=preload("res://scripts/characters/roster.gd")
# Material classes in thread.gdshaderinc are independent of the slot table.
const FABRIC:={"zj":1,"boxer":2,"xuanling":3,"yanqiu":5,"xuanyi":6,
	"qingya":7,"yanchi":8,"shenbaiye":9,"moqianji":10}
const GENERAL:=4
const DYES:={
	"zj":["48152a","e74232","ffd571"],
	"boxer":["062732","16a899","ef4356"],
	"xuanling":["0a343a","36c8bf","ffc24f"],
	"yanqiu":["351947","b7467d","4a9ef4"],
	"xuanyi":["083042","20c4ba","9aeeed"],
	"qingya":["401728","b83a43","ffac4c"],
	"yanchi":["102a42","238e9e","6ce4dc"],
	"shenbaiye":["151838","415393","29b4b1"],
	"moqianji":["102943","389bbd","fe4e58"]}
const FALLBACK:=["152141","5882ed","60e0fb"]
const NIGHT:=["112553","545fd5","87f0f7"]

static func variant_for(pair:Array)->int:
	if pair.size()!=2 or not pair[0] or not pair[1]:return -1
	var a=pair[0]
	var b=pair[1]
	if a.kind!=b.kind or a.spirit!=b.spirit:return -1
	var id:=R.slot_for(b.kind,b.spirit)
	if id<0:return -1
	if R.IDS[id]=="shenbaiye" and b.umbrella.phase==2:return R.COUNT+id
	return id


static func configure(mat:ShaderMaterial,index:int):
	var base:=index%R.COUNT
	var id:String=R.IDS[base]
	var night:=index>=R.COUNT
	var row:Array=NIGHT if night else DYES.get(id,FALLBACK)
	mat.set_shader_parameter("costume",FABRIC.get(id,GENERAL))
	mat.set_shader_parameter("after_dark",night)
	mat.set_shader_parameter("thread_dark",Color(row[0]))
	mat.set_shader_parameter("thread_light",Color(row[1]))
	mat.set_shader_parameter("thread_edge",Color(row[2]))
