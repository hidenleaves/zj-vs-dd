extends RefCounted
# One observation in a shared scene, one private reading of the same night.
const TRAITS=[
	["逆向校时","地宫的铜壁在向我授时。时间戳比现在早了七日，发送者……是我。","record","我切断接收器，铜壁却仍在随我的心跳振动。最后一行指令只有两个字：等她。"],
	["故人拳谱","绷带上有两种结。这个活扣，只有弟弟才会打。","boxer","别急着挥拳。你看我手腕上的结。你也记得那天没能赴的约，对不对？"],
	["异乡回声","镇上没有人听懂我的乡音。那张告示，为什么用家乡的话写着我的名字？","guest","别把纸晒干！我听见画里面有人喊你。说的什么我不懂，可那声调，跟你一模一样。"],
	["落墨留形","画中人少了右手。我蘸了墨，却怎么也添不上那一笔。","girl","你把笔给了我，还记得么？水干之前，你回到岸上。我留在画里，替你把最后一笔补完。"],
	["扇面背字","两柄扇子，一柄写「归」，一柄写「留」。我这一柄背面，是谁的血指印？","scar","扇骨的刻痕与我的分毫不差。唯独最后一道是反的。有人拿走了我映在水里的那一面。"],
	["回锋辨痕","我只教过一个人这样收剑。可那孩子，从没下过山。","sword","认出自己的剑路了？最后一寸是我故意偏的。我若不偏，这镇上就再没有能看见我的人了。"],
	["听灵","从进门起，怀里的铃就没响过。屋外却一直有谁替它应声。","fox","它不肯闻我的手，只把耳朵贴在我的心口。隔着衣裳，我听见它喊了两声我的名字。"]]
const SIGNS={
	"梦未醒":["焦黑扇纸","扇纸遇热显出三道爪痕。浅滩那只小狐狸……也在那夜的火里？","herb"],
	"又一次":["凹陷的枕头","枕芯里藏着一包药，纸上是个歪歪扭扭的「再」。有人在天亮之前来过。","med"],
	"故人不识":["绕梁红线","轻轻一牵，房梁深处传来回声。「下一回，别再把我一个人留在画里。」红线上系着一张拳谱。","page"]}
const MARGINS={
	"梦未醒":"信的右下角焦了一块。枕头旁的灰还温着。",
	"又一次":"背面多了一行小字：「你倒下去的时候，月亮差一点就看见你了。」",
	"故人不识":"字还是那些字。这次，落款处却有两个人的手印，红线正穿过其中一个。"}
const FORESHADOW={
	"room":["letter","看信"],"hall":["board","读告示"],"town":["bridge","找石桥"],
	"path":["shade","破竹影"],"grove":["bell","找玄铃"],"temple":["next","往主殿"],
	"shrine":["guard","破剑阵"],"roof":["fan","赴约"],"vault":["gear","查机芯"]}
static func lead(r:Dictionary):
	var goal=FORESHADOW[r.room]
	if r.room=="path" and r.flags.has("shade"):goal=["tracks","看爪痕"]
	if r.room=="shrine" and r.flags.has("guard"):goal=["key","取钟心"]
	if r.room=="vault" and not r.flags.has("jade"):return ["gear","借镜寻玉"]
	if r.room=="vault" and not r.flags.has("help"):return ["gear","借镜疗伤"]
	if r.flags.has(goal[0]):return ["prev","返回前庭"] if r.room=="vault" else ["next","前行"]
	return goal
static func last(m:Dictionary):
	return m.get("last",m.endings.back() if m.endings else "")
static func trace(scene):
	var m=scene.book.memory
	var ending=last(m)
	if not SIGNS.has(ending) or scene.r.room!="room":return
	scene.objects.append({id="echo",x=237,y=280,type="echo",label=SIGNS[ending][0]})

static func inspect(story,id:String)->bool:
	var r=story.r
	var m=story.m
	var f=story.f
	var h=TRAITS[r.hero]
	if id=="echo":
		var sign_data=SIGNS[last(m)]
		if not f.has("echo"):
			f.echo=true
			story.give(sign_data[2])
			story.a.spark()
		story.say(sign_data[0],sign_data[1])
		return true
	if id=="letter":
		var note="信封上是你的笔迹。落款竟在七日之后。"
		if m.loops:note=MARGINS.get(last(m),note)
		if not f.has("letter"):
			f.letter=true
			story.give("letter")
		story.say("迟来的信",note+"\n「西窗藏了半枚玉。若见持扇人，替我还他。」")
		return true
	if id=="painting":
		story.say(h[0],h[1]+(" 画里的人先我一步转过头来。" if m.loops else ""))
		return true
	if id==h[2] and not f.has("origin"):
		f.origin=true
		story.a.music.cue("secret")
		if id=="boxer":
			story.say("拳术师",h[3],[["还记得这一招吗","fight:spar"],["别拆开那个结",""]])
		else:
			story.say(h[0],h[3],[["再细看些","origin:"+id]])
		return true
	return false
