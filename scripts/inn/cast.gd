extends RefCounted
## Branch-aware speaker cut-ins. Keep only one dialogue bust alive at once.
const ROOT="res://assets/inn/scroll/"
const NAMES={
	"常掌柜":"host","徐先生":"teller","钱伯":"qian","秦烈":"boxer","阿蘅":"trader",
	"青衫剑客":"sword","顾长青":"sword","铜甲兵俑":"trial","壁中剑影":"guard",
	"守夜":"shouye","镇界一号":"shouye","桥上人":"dry",
	"掌柜":"host","湿衣客":"guest","茶娘":"trader","阿满":"child","守寺人":"monk",
	"玄一":"fan","拳术师":"boxer","玄铃":"bell","砚秋":"girl","青崖剑使":"sword",
	"守夜残影":"trial","无相守卫":"guard","无面客":"shade","沈归":"lead"
}
const ICONS={boss="fan",spar="boxer",fox="bell",trial="trial",monk="trial",shade="shade",guard="guard"}
const GHOSTS=["trial","monk","guard","shade"]
var last:=""
var current:Texture2D

static func selection(who:String,flags:Dictionary,memory:Dictionary,elapsed:float)->String:
	var tag:String=NAMES.get(who,"")
	match tag:
		"host":
			if flags.get("afterword","")!="walk" and memory.get("loops",0)>0:return "host_echo"
		"child":
			if flags.has("child"):return "kite"
		"boxer":
			if flags.has("gift") and flags.get("afterword","")!="walk":return "offered"
		"bell":
			if flags.has("help"):return "help"
			return "worry"
		"fan":
			if flags.has("truth"):return "return"
			if flags.has("meeting"):return "cup"
		"trial":
			if elapsed<.62:return "sleep"
	return tag

func speaker(id:String)->Texture2D:
	if last!=id:
		current=load(ROOT+"speaker_"+id+".webp")
		last=id
	return current

func dialogue(c):
	var name=c.portrait if c.portrait else selection(c.who,c.r.flags,c.book.memory,c.elapsed)
	if not name:return
	var left_wrist=name=="knotted"
	if left_wrist:c.draw_set_transform(Vector2(640,0),0.,Vector2(-1.,1.))
	var edge=202.
	var slide=1.-exp(-c.elapsed*12.)
	var x=-59.*(1.-slide)
	var top=edge-156.
	var color=Color("ff7968") if name in ["fan","cup","return","guard","shade"] else Color("87efe1") if name in ["trial","shouye","sleep","girl","bell","help","worry","sword","trace"] else Color("ffcf83")
	var card=PackedVector2Array([Vector2(x-2,top),Vector2(x+228,top),Vector2(x+195,edge),Vector2(x-2,edge)])
	c.draw_colored_polygon(card,Color("101423e9"))
	c.draw_polyline(PackedVector2Array([card[0],card[1],card[2]]),color,2.)
	c.draw_line(card[1]+Vector2(5.,0.),card[2]+Vector2(5.,0.),Color(color,.6),1.)
	var bust=speaker(name)
	var h=171.+2.*slide+1.3*sin(c.t*2.)
	if name=="fan":h=156.
	var w=h*bust.get_width()/bust.get_height()
	c.draw_texture_rect(bust,Rect2(roundf(x+100.-w*.5),roundf(edge-h),roundf(w),roundf(h)),false)
	c.draw_line(Vector2(0,edge),Vector2(x+200.,edge),color,1.5)
	if left_wrist:c.draw_set_transform(Vector2.ZERO)

func reveal(c,x:float,slide:float):
	var image=speaker("cup")
	var width=268.+6.*slide
	var height=width*image.get_height()/float(image.get_width())
	c.draw_texture_rect(image,Rect2(x+100.-width*.5,305.-height,width,height),false)

func opening(c,u:float):
	var image=speaker("reader")
	var height=328.+u*3.
	var width=height*image.get_width()/image.get_height()
	c.draw_texture_rect(image,Rect2(314.+u*5.-width*.5,360-height,width,height),false)
