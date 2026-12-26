extends Control
const Roster=preload("res://scripts/characters/roster.gd")
const Print=preload("res://scripts/presentation/manga.gd")
const SILK=preload("res://assets/ui/select_fx/cards/silk.webp")
const INK=[Color("083c49"),Color("76232a")]
var side:int
var slot:=-1
var art:Texture2D
var portraits:Dictionary={}

func configure(i:int):
	side=i
	position=Vector2(26 if i==0 else 398,95)
	size=Vector2(216,138)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR

func preview(id:int,original:Texture2D):
	if slot==id:return
	slot=id
	if not portraits.has(id):
		portraits[id]=original if id==3 else load("res://assets/ui/select_fx/cards/"+Roster.IDS[id]+".webp")
	art=portraits[id]
	queue_redraw()

func _draw():
	if not art:return
	var right:=side==1
	draw_rect(Rect2(1,4,216,138),Color("100a20a0"))
	draw_set_transform(Vector2(216 if right else 0,0),0,Vector2(-1 if right else 1,1))
	draw_texture_rect(SILK,Rect2(Vector2.ZERO,size),false)
	var left_facing:=slot in [1,4,6,9]
	var rect:=Rect2(40,4,169,130)
	var source:=Vector2(art.get_width(),art.get_width()*rect.size.y/rect.size.x)
	if slot==3:
		source=art.get_size()
		rect.size.x=source.aspect()*rect.size.y
		rect.position.x=209-rect.size.x
	if left_facing:
		rect.size.x*=-1
	draw_texture_rect_region(art,rect,Rect2(Vector2.ZERO,source))
	draw_set_transform(Vector2.ZERO)
	var title:String="机甲" if slot==0 else Roster.CHARACTER_NAMES[Roster.IDS[slot]]
	var x:=173 if right else 16
	var y:=65-title.length()*10
	draw_rect(Rect2(x-1,y-5,29,title.length()*20+12),Color("d2a657"))
	draw_rect(Rect2(x,y-4,27,title.length()*20+10),INK[side])
	for k in title.length():
		Print.text(self,title[k],x,y+17+k*20,18,Print.PAPER,27,1,890)
