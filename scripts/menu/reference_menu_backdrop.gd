extends Control
const ComicPalette = preload("res://scripts/presentation/manga.gd")
const Hero=preload("res://scripts/menu/lobby_fighter.gd")
const LETTER=preload("res://assets/inn/scroll/courier.webp")
const INK:=ComicPalette.INK
const PAPER:=ComicPalette.PAPER
const RED:=ComicPalette.CORAL
var font:Font
var accent:=ComicPalette.CYAN
var target:=accent
var clock:=0.0
var mode:=-1
var slot:=0
var timer:=0.0
var fade:=0.0
var first:=Hero.new()
var second:=Hero.new()
var look:=Vector2.ZERO
var paused:=false

func _ready() -> void:
	add_child(first)
	add_child(second)
	second.hide()

func choose(index:int,hue:Color) -> void:
	if index==mode: return
	mode=index
	target=hue
	first.visible=index!=4
	second.visible=index==1
	if index==4:
		# Shen Gui is the courier of this chapter, outside the duel roster.
		slot=-1
		timer=0.
		fade=0.
	else:swap([0,1,2,4,-1,5][index])

func swap(index:int) -> void:
	if mode==4:
		timer=0.
		return
	slot=posmod(index,Hero.ORDER.size())
	timer=0
	fade=0
	first.show_slot(slot,1)
	if second.visible: second.show_slot((slot+1)%Hero.ORDER.size(),-1)

func _process(delta:float) -> void:
	if mode<0: return
	clock+=delta
	if not paused:
		timer+=delta
		if timer>=10 and mode!=4: swap(slot+1)
	fade=minf(1,fade+delta*3.8)
	accent=accent.lerp(target,1-exp(-delta*7))
	look=look.lerp((get_local_mouse_position()/size-Vector2(0.5,0.5)).clamp(Vector2(-0.5,-0.5),Vector2(0.5,0.5)),1-exp(-delta*4))
	var base:=size*Vector2(0.5,0.62)
	for hero in [first,second]:
		if not hero.visible: continue
		var side:=1 if hero==first else -1
		hero.position=base+Vector2(-side*((84 if second.visible else 0)+32*pow(1-fade,2)),0)+look*4
		hero.scale=Vector2.ONE*(2.66 if second.visible else 3.08)*minf(size.y/360,1.14)
		hero.modulate.a=fade
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.16))
	var bottom:=Color(INK,0.95)
	var clear:=Color(INK,0)
	draw_polygon([Vector2(0,size.y*0.52),size*Vector2(1,0.52),size,Vector2(0,size.y)],[clear,clear,bottom,bottom])
	draw_polygon([Vector2.ZERO,Vector2(size.x,0),size*Vector2(1,0.32),size*Vector2(0,0.32)],[Color(INK,0.45),Color(INK,0.45),clear,clear])
	var base:=size*Vector2(0.5,0.62)+look*4
	var width:=159 if second.visible else 108
	draw_set_transform(base,0,Vector2(1,0.145))
	for i in 12:
		draw_circle(Vector2.ZERO,width+20-i*6,Color(INK,0.11))
	for j in 3:
		var u:=fposmod(clock*0.31+j/3.0,1)
		draw_arc(Vector2.ZERO,width*(0.6+u*0.7),0,TAU,104,Color(accent,(1-u)*0.82),2.3,true)
	for j in 9:
		var angle:=j*TAU/9+clock*0.25
		draw_arc(Vector2.ZERO,width,angle,angle+0.54,16,Color(accent,0.83),3,true)
	draw_set_transform(Vector2.ZERO)
	for i in 42:
		var u:=fposmod(i*0.618+clock*(0.065+i%4*0.02),1)
		var q:=base+Vector2(sin(i*42.1)*width*1.38+12*sin(clock+i),4-u*(70+i%8*14))
		var tint:=RED if slot==1 and i%2 else accent
		draw_circle(q,0.65+i%3*0.23,Color(tint,sin(u*PI)))
		if i%6==0:
			draw_line(q-Vector2.UP*3,q+Vector2.UP*3,Color(PAPER,sin(u*PI)),0.7)
	for i in 15:
		var u:=fposmod(i*0.731+clock*(0.038+i%3*0.012),1)
		var q:=Vector2(fposmod(i*139.1+u*146,size.x),u*size.y)+look*12
		var v:=Vector2.from_angle(clock*1.3+i)*float(2+i%4)
		draw_colored_polygon([q-v,q+v.orthogonal()*0.38,q+v,q-v.orthogonal()*0.19],Color(accent if mode!=4 else Color("ff9c49"),0.63))
	if mode==2:
		for i in 4:
			var start:=base+Vector2(-92+i*51,0)
			var line:=PackedVector2Array([start])
			for j in 9: line.append(start+Vector2(12*sin(i*38+j*7+floor(clock*6)), -j*8))
			draw_polyline(line,Color(accent,0.32+0.28*sin(clock*6+i)),1,true)
	# Lobby wordmark and seal.
	draw_set_transform(Vector2(24,44),-0.085)
	draw_colored_polygon([Vector2(-9,-7),Vector2(118,-13),Vector2(98,3),Vector2(-6,8)],INK)
	draw_colored_polygon([Vector2(-6,7),Vector2(98,1),Vector2(78,6),Vector2(6,9)],accent)
	for i in 4:
		var q:=Vector2(i*25,1 if i%2 else 0)
		var glyph:="灵契对决"[i]
		draw_string_outline(font,q,glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,26,4,INK)
		draw_string(font,q,glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,26,PAPER if i<2 else accent)
	draw_set_transform(Vector2.ZERO)
	if mode==4:
		var time=fposmod(timer,5.2)
		var frame=0 if time<.34 or time>4.91 else 1 if time<1.80 or time>4.54 else 2 if time<2.80 else 3
		var k=3.06*minf(size.y/360.,1.14)
		var origin=base-Vector2(32*pow(1.-fade,2),0)
		draw_set_transform(origin.round(),0.,Vector2.ONE*k)
		draw_texture_rect_region(LETTER,Rect2(-48,-69,96,72),Rect2(frame*192,0,192,144),Color(1,1,1,fade))
		draw_set_transform(Vector2.ZERO)
	if not second.visible:
		var label:String="沈归" if mode==4 else first.display_title()
		var at:=base+Vector2(119,-114)
		var h:=label.length()*17+18
		draw_colored_polygon([at+Vector2(-13,-12),at+Vector2(13,-15),at+Vector2(10,h),at+Vector2(-11,h+6)],Color(INK,0.84*fade))
		draw_line(at+Vector2(-12,-12),at+Vector2(-12,h),Color(accent,fade),1.2)
		for i in label.length():
			draw_string(font,at+Vector2(-7,6+i*17),label[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(PAPER,fade))
		draw_rect(Rect2(at+Vector2(-7,h-13),Vector2(13,13)),Color(RED,fade))
		draw_string(font,at+Vector2(-5,h-2),"信" if mode==4 else "武",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color(PAPER,fade))
