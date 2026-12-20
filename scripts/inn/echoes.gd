extends RefCounted
const C=preload("chapter.gd")
const MEMORY=["沈归","我站在这儿，镜里却是楼下的桌子。桌边有两个人。","scar","老梅底下摆了两只杯子。靠我这边那只……缺口朝里，正合我的习惯。"]
# Historical save keys are stable. These are ways to leave volume one.
const SIGNS={
	"梦未醒":["焦边扇纸","纸角卷了起来。那一日，他最后还在叮嘱我别扔。","herb"],
	"又一次":["凹陷的枕头","枕芯藏着一小包药。封皮上是个歪歪扭扭的「再」。","med"],
	"故人不识":["绕梁红线","线上系着一张残页。翻到背面，炭条画了一个结。","page"]
}
const MARGINS={
	"梦未醒":"背面又现出五个字。别再杀他了。",
	"又一次":"信封角洇着雨痕。像有人替我挡了一场大雨。",
	"故人不识":"一小粒赤金粉粘在纸背。别再杀他了。"
}
static func lead(r:Dictionary):
	var step=C.pending(r.room,r.flags)
	if step:
		if step[0]=="seal" and r.flags.get("mistakes",0)<2:
			if r.sequence.is_empty():return ["wind","找掌印"]
			if r.sequence.size()==1:return ["","辨明暗  1/3"]
			return ["water","余一印"]
		if step[0]=="seal":
			var next=C.SEALS[mini(2,r.sequence.size())]
			return [next,{"wind":"掩耳","chime":"覆目","water":"缄口"}[next]]
		return [step[1],step[2]]
	if r.room=="temple":return ["vault","下地宫"]
	if r.room=="roof":return ["fan","再问"]
	return ["next","下楼" if r.room=="room" else "前行"]

static func last(m:Dictionary):
	return m.get("last",m.endings.back() if m.endings else "")

static func trace(scene):
	var ending=last(scene.book.memory)
	if C.afterword(scene.r) or not SIGNS.has(ending) or scene.r.room!="room":return
	scene.objects.append({id="echo",x=206,y=280,type="echo",label=SIGNS[ending][0]})

static func inspect(story,id:String)->bool:
	var f=story.f
	var m=story.m
	if id=="echo":
		var sign_data=SIGNS.get(last(m),SIGNS["梦未醒"])
		if not f.has("echo"):
			f.echo=true
			story.give(sign_data[2])
			story.a.spark()
		story.say(sign_data[0],sign_data[1])
		return true
	if id=="letter":
		if not f.has("letter"):
			f.letter=true
			story.give("letter")
			if not m.loops:story.read("ink")
			else:story.say("七日后的信","若见持扇人，请替我还玉。\n"+MARGINS.get(last(m),""))
		else:story.say("沈归","寄信人是我，收信人也是我。\n若见持扇人，请替我还玉。")
		return true
	if id=="painting":
		story.say(MEMORY[0],MEMORY[1]+(" 他袖口那一截红，原来一直都在。" if m.thread else ""))
		story.a.shot="silver"
		return true
	if id==MEMORY[2] and not f.has("origin"):
		f.origin=true
		story.a.music.cue("secret")
		story.say(MEMORY[0],MEMORY[3],[["再细看些","origin:"+id]])
		story.a.shot="dream_tea"
		return true
	return false
