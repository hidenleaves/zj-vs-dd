extends Node2D

const Duel = preload("res://scripts/combat/duel.gd")
const Controls = preload("res://scripts/combat/controls.gd")
const ICON = preload("res://assets/arena/hitbox_2d.svg")
const State = Duel.Fighter.State
var duel := Duel.new()
var players := duel.players
var debug_boxes := false
const SKY = preload("res://assets/arena/sky.webp")
const FAR = preload("res://assets/arena/distant_platforms_1.webp")
const NEAR = preload("res://assets/arena/distant_platforms_2.webp")
const CLOUD = preload("res://assets/arena/cloud_1.webp")
const BOT = preload("res://assets/arena/robot.webp")
const COLORS = [Color("75ffed"), Color("ffb183")]

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	Controls.setup()

func _physics_process(_dt: float) -> void:
	duel.advance([Controls.read(0),Controls.read(1)])
	queue_redraw()

func _unhandled_key_input(e):
	if e.pressed and not e.echo:
		match e.keycode:
			KEY_F1: debug_boxes = not debug_boxes
			KEY_R: get_tree().reload_current_scene()
			KEY_ESCAPE: get_tree().quit()
func _draw():
	draw_texture(SKY,Vector2(-640,-130))
	draw_texture(CLOUD,Vector2(74,47))
	draw_texture(CLOUD,Vector2(440,8))
	draw_texture(FAR,Vector2(-60,92))
	draw_texture(NEAR,Vector2(-40,125))
	draw_rect(Rect2(0,280,640,80),Color("172039"))
	draw_rect(Rect2(0,280,640,6),Color("91c6cf"))
	for j in 16:
		draw_rect(Rect2(j*40,287,39,12),Color("344867"))
	var font := ThemeDB.fallback_font
	var tick := duel.tick
	draw_rect(Rect2(0,0,640,52),Color("131d32"))
	draw_string(font,Vector2(303,33),"VS",0,-1,22,Color("ffe497"))
	for i in 2:
		var p: Duel.Fighter = players[i]
		var start := 18 if i == 0 else 364
		draw_string(font,Vector2(start,16),"01   /   ZJ" if i == 0 else "02   /   DD",0,-1,12,COLORS[i])
		draw_string(font,Vector2(start+212,16),"%3d HP" % p.health,0,-1,11)
		for bar in 2:
			var value := p.health if bar == 0 else p.energy
			var width := 258.0*value/100
			var top := 21 if bar == 0 else 38
			var h := 12 if bar == 0 else 5
			draw_rect(Rect2(start,top,258,h),Color("36435c"))
			draw_rect(Rect2(start if i == 0 else start+258-width,top,width,h),COLORS[i] if bar == 0 else Color("ffcf67"))
		draw_rect(Rect2(start+128,38,2,5),Color("131d32"))
		var frame := 30 + (tick / 10) % 4
		if p.y < 0:
			frame = 45 if p.vy < 0 else 48
		elif p.moving:
			frame = (tick / 4) % 10
		draw_set_transform(Vector2(p.x,280),0,Vector2(1,0.18))
		draw_circle(Vector2.ZERO,24,Color("17203999"))
		draw_set_transform(Vector2(p.x,280+p.y),0,Vector2(p.face,1))
		if p.state in [State.GUARD,State.BLOCK,State.KO]:
			frame = 42
		elif p.state == State.ATTACK:
			frame = 2 if p.strike().has_area() else 7
		var tint: Color = Color(2,1,1) if p.state == State.STUN else COLORS[i]
		draw_texture_rect_region(BOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),tint)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(p.x-16,196+p.y,32,17),Color("172039"))
		draw_string(font,Vector2(p.x-8,209+p.y),"P%d"%(i+1),0,-1,11,COLORS[i])
		draw_rect(Rect2(p.x-16,213+p.y,32*(1-p.cooldown/30.0),2),COLORS[i])
		var center := Vector2(p.x,p.y+250)
		var angle := 0.0 if p.face > 0 else PI
		if p.state in [State.GUARD,State.BLOCK]:
			draw_arc(center,34,angle-1.45,angle+1.45,18,COLORS[i],4)
		var hit := p.strike()
		if hit.has_area():
			var reach := hit.size.x
			for n in 4:
				draw_arc(center,reach-3*n,angle-0.28,angle+0.28,26,Color(COLORS[i],1.0-n*0.24),3)
			draw_line(center,center+Vector2(p.face*reach,0),Color.WHITE,3)
		if debug_boxes:
			var hurt := p.hurt()
			hurt.position.y += 280
			hit.position.y += 280
			draw_rect(hurt,Color.GREEN,false,1)
			draw_rect(hit,Color.RED,false,2)
	for impact in duel.impacts:
		var origin := Vector2(impact.pos)+Vector2(0,280)
		for k in 12:
			var ray := Vector2.RIGHT.rotated(k*PI/6+0.15)
			draw_line(origin+ray*4,origin+ray*(15 if k%2 else 29),Color.CYAN if impact.blocked else Color("fff198"),3)
		draw_circle(origin,7,Color.WHITE)
	draw_string(font,Vector2(15,316),"ZJ     A D   /   W   /   F",0,-1,12,COLORS[0])
	draw_string(font,Vector2(15,341),"J  HIT     K  GUARD     L  SKILL",0,-1,11)
	draw_string(font,Vector2(455,316),"DD    ← →   /   ↑   /   SLASH",0,-1,12,COLORS[1])
	draw_string(font,Vector2(455,341),",  HIT     .  GUARD     ;  SKILL",0,-1,11)
	draw_texture(ICON,Vector2(261,305))
	draw_string(font,Vector2(282,316),"F1   BOXES",0,-1,11)
	draw_string(font,Vector2(255,341),"R  RESET    ESC  EXIT",0,-1,11)
	if duel.result:
		draw_rect(Rect2(0,107,640,82),Color("10192bea"))
		draw_string(font,Vector2(0,147),duel.result,HORIZONTAL_ALIGNMENT_CENTER,640,30)
		draw_string(font,Vector2(0,173),"R    /    REMATCH",HORIZONTAL_ALIGNMENT_CENTER,640,13,Color("ffcf67"))
