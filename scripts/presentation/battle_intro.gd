extends Control
## An entrance ends at the input barrier. FIGHT only fires on the next
## committed playable frame, even if the network stalls at the boundary.
signal finished
signal unlocked
signal accented(side:int)

const Clock=preload("res://scripts/combat/bout_clock.gd")
const Cast=preload("res://scripts/presentation/entrance_cast.gd")
const Type=preload("res://scripts/presentation/manga.gd")
const Speech=preload("res://scripts/presentation/intro_speech.gd")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
const FIGHT=preload("res://assets/vfx/painted/fight.webp")
const STAGE_ART=preload("res://assets/vfx/painted/stages.png")
const TOTAL_FRAMES:=Clock.ENTRANCE
const SIGNAL_TICKS:=23

var stage:=0
var frame:=0
var duration:=TOTAL_FRAMES
var active:=false
var armed:=false
var fight_age:=-1
var shake_enabled:=true
var flash_enabled:=true
var hud:Control
var cast:=Cast.new()
var speech:Speech
var touch_play:=false
var substitute:=false

func roster(board):
	hud=board
	touch_play=hud.touch_play


func _reveal_hud()->void:
	# Leave the battlefield unobstructed until the lens returns to both feet.
	var fade_at:=duration-(12 if touch_play else 22)
	var hidden:=frame<fade_at
	if hud.intro_shutters!=hidden:
		hud.intro_shutters=hidden
		hud.queue_redraw()
	hud.modulate.a=smoothstep(fade_at,duration-3.,frame)


func _ready()->void:
	speech=Speech.new()
	add_child(speech)
	texture_filter=TEXTURE_FILTER_LINEAR
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func start(mask:=3,relay:=false)->void:
	frame=0
	duration=Clock.entrance_for(mask)
	fight_age=-1
	active=true
	armed=false
	substitute=relay
	if hud:
		stage=hud.duel.map_id
		cast.start(hud.duel,mask)
		duration=cast.duration
		if speech:speech.prepare(cast)
		_reveal_hud()
	show()
	queue_redraw()


func tick(amount:=1)->void:
	if not active or amount<=0:return
	var previous:=frame
	frame=mini(duration,frame+amount)
	if hud:
		cast.sync(frame)
		if speech:speech.advance(cast,previous)
		_reveal_hud()
		for i in [cast.left,1-cast.left]:
			var first:=cast.first_tick(i)
			var beat:=first+Cast.ACCENT
			if first>=0 and previous<beat and frame>=beat:accented.emit(i)
	queue_redraw()
	if frame==duration:
		active=false
		armed=true
		if speech:speech.clear()
		cast.pages.clear()
		cast.motions.clear()
		cast.actors.clear()
		hide()
		finished.emit()


func playable()->void:
	if active:return
	if armed:
		armed=false
		fight_age=0
		show()
		unlocked.emit()
	elif fight_age>=0:
		fight_age+=1
		if fight_age>=SIGNAL_TICKS:
			fight_age=-1
			hide()
	else:return
	queue_redraw()


func _dialogue()->void:
	var track:=cast.line_index()
	if track<0:return
	var line:=cast.lines[track]
	var i:int=line.seat
	var t:=cast.elapsed
	var ink:=1.
	if not hud.reduced:
		ink=smoothstep(line.cue-Cast.Dialogue.LEAD-1.,line.cue+1.,t)
		ink*=1.-smoothstep(line.end-Cast.Dialogue.TAIL,line.end,t)
	var name_font:=Type.face(780)
	var line_font:=Type.face(680)
	var who:String=Cast.D.Roster.CHARACTER_NAMES[line.id]
	var words:String=line.words
	var px:=18 if touch_play else 17
	var label:=13 if touch_play else 12
	var w:=name_font.get_string_size(who,HORIZONTAL_ALIGNMENT_LEFT,-1,label).x
	var total:=w+10.+line_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	# Keep both lines on one baseline clear of the stage badge and touch HUD.
	var baseline:=87. if cast.sword_relay() else (36. if touch_play else 330.)
	var start:=Vector2(roundf(320.-total*.5),baseline)
	var tint:=Color("87f5e6") if i==cast.left else Color("ffac92")
	var end:=start+Vector2(roundf(w+10.),0.)
	var edge:=Color(.025,.035,.07,ink*.96)
	draw_string_outline(name_font,start,who,0,-1,label,3,edge)
	draw_string(name_font,start,who,0,-1,label,Color(tint,ink))
	draw_string_outline(line_font,end,words,0,-1,px,3,edge)
	draw_string(line_font,end,words,0,-1,px,Color(Type.PAPER,ink))


func _draw()->void:
	if active and hud:_dialogue()
	if fight_age<0:return
	var age:=float(fight_age)
	var end:=1.-smoothstep(12.,float(SIGNAL_TICKS),age)
	var hit:=1.-smoothstep(0.,5.,age) if shake_enabled else 0.
	var center:=Vector2(320,128.-(1.-end)*11.)
	var extent:=(174. if touch_play else 196.)*(1.+hit*.21)
	if flash_enabled:
		Paint.pose(self,STAGE_ART,Vector2i(2,3),clampi(stage,0,5),center,Vector2(300,96),end*.86)
	draw_texture_rect(FIGHT,Rect2(center-Vector2(extent*.5,extent/6.),Vector2(extent,extent/3.)),false,Color(1,1,1,end))
