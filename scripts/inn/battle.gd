extends Node

signal moonrise
signal finished(won:bool,hp:int)
const Arts=preload("arts.gd")
const AI=preload("res://scripts/combat/ai_controller.gd")
const Controls=preload("res://scripts/combat/controls.gd")
# enemy, map, hp, difficulty, opening
const FOES={
	spar=[1,0,42,0,"点到为止   ·   格挡后，试着抢回先手"],
	shade=[3,0,54,0,"无面客   ·   脚下有墨，冲刺避开"],
	fox=[6,0,65,1,"灵狐试心   ·   小心脚下雷光"],
	guard=[5,4,76,1,"残剑试炼   ·   防住剑气后再近身"],
	trial=[0,4,82,1,"铜甲兵俑   ·   当心机械重拳"],
	monk=[0,4,76,1,"镇殿机关   ·   避开正面重击"],
	boss=[4,3,100,2,"玄一   ·   你也听见那口钟了？"],
}
var sight
var arena
var spacing
var run:Dictionary
var id:String
var ai
var banner:Label
var done:=false
var paused:=false
var split_since:=-1
var spill:=-1
var phase:=-1
var outro:=0
var used:={}
var line:=""

func start(data:Dictionary,key:String):
	run=data
	id=key
	var foe:Array=FOES[key]
	var prefs=get_node("/root/GameInput")
	var old:Array=[prefs.map_id,prefs.roster,prefs.xuanling,prefs.training]
	prefs.map_id=0
	prefs.roster=[1,0 if foe[0]==6 else foe[0]]
	prefs.xuanling=[false,foe[0]==6]
	prefs.training=false
	arena=load("res://scenes/arena.tscn").instantiate()
	arena.chapter_duel=true
	arena.chapter_lead=preload("shengui.gd").new()
	arena.chapter_lead.encounter=id
	arena.chapter_boss=id=="boss"
	arena.hud.free()
	arena.hud=load("res://scripts/inn/battle_scroll.gd").new()
	arena.hud.bridge=self
	add_child(arena)
	prefs.map_id=old[0]
	prefs.roster=old[1]
	prefs.xuanling=old[2]
	prefs.training=old[3]
	arena.set_physics_process(false)
	arena.set_process_input(false)
	arena.hud.inn_encounter=true
	var voice_bus=preload("music.gd").VOICE
	if AudioServer.get_bus_index(voice_bus)>=0:arena.ultimate_voice.bus=voice_bus
	var p=arena.players[0]
	var b=arena.players[1]
	b.health=foe[2]
	b.energy=20
	arena.hud.trail[1]=float(b.health)
	Arts.equip(run,p,b)
	arena.hud.trail[0]=float(p.health)
	ai=AI.new(1,foe[3],456)
	var layer:=CanvasLayer.new()
	layer.layer=5
	add_child(layer)
	banner=Label.new()
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	banner.size=Vector2(640,24)
	banner.position.y=305
	var face=FontVariation.new()
	face.base_font=preload("res://assets/fonts/NotoSansSC-VF.ttf")
	face.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):700}
	banner.add_theme_font_override("font",face)
	banner.add_theme_font_size_override("font_size",13)
	banner.add_theme_color_override("font_color",Color("ffe5ab"))
	banner.add_theme_color_override("font_outline_color",Color("260f20"))
	banner.add_theme_constant_override("outline_size",6)

	sight=preload("fan_read.gd").new()
	sight.bridge=self
	layer.add_child(sight)
	layer.add_child(banner)
	if "breath" in run.arts: Arts._note(used,0,"breath")
	line=foe[4]
	if id=="boss" and run.flags.get("truth",false): line="玄一   ·   你还收着它啊……"
	banner.text=line

func step_apart(c):
	var phase_in=preload("spacing.gd").new()
	if phase_in.open(c,self):spacing=phase_in

func _input(e:InputEvent):
	if done or not arena or not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode==KEY_ESCAPE:
		paused=not paused
		arena._pause_ultimate(paused)
		banner.position.y=147 if paused else 305
		if spacing:
			sight.visible=paused
			banner.visible=paused
		if paused:banner.text="暂歇   ·   Esc 继续     Q 认输"
		else:banner.text=line if spacing or arena.duel.tick<20 else ""
		sight.queue_redraw()
		get_viewport().set_input_as_handled()
	elif paused and e.keycode==KEY_Q:
		_finish(false)

func _physics_process(_delta:float):
	if arena and not paused and not done:
		step(Controls.read(0))

func _finish(won:bool):
	done=true
	arena.stop_audio()
	finished.emit(won,Arts.finish(run,arena.players[0].health if won else 0,won))

func step(keys:Dictionary):
	if done or paused: return
	sight.queue_redraw()
	if spacing:
		if spacing.advance(self,keys):return
		keys=keys.merged(spacing.queued,true)
		spacing=null
	var d=arena.duel
	if d.result!="":
		banner.text="回春诀   ·   胜后调息" if d.result=="P1 WINS" and "spring" in run.arts else ""
		outro+=1
		arena.chapter_exit=smoothstep(31,54,outro)
		arena._update_camera()
		if outro>=58: _finish(d.result=="P1 WINS")
		return
	var before:int=d.tick
	var opponent:Dictionary=_regroup(d,ai.think(d))
	banner.text=line if before<(20 if id=="boss" else 138) else ""
	if id=="boss":
		opponent=_boss(d,opponent)
	arena._advance_match([keys,opponent])
	if d.tick!=before:
		if get_parent().get("music")!=null:
			arena.chapter_lead.sound(get_parent().music,arena.players[0])
			if id=="shade":arena.chapter_lead.stray.foley(get_parent().music,arena.players[1],d.tick)
		if id=="boss":
			# Cosmetic, derived from real contacts only. A missed attack
			# cannot disturb the cups, and pause freezes the fall.
			if spill<0:
				for e in d.impacts:
					if e.source==0 and e.move in [1,2,3,7,10,11] and not e.blocked:
						spill=d.tick
						break
			elif d.tick==spill+14 and get_parent().get("music")!=null:get_parent().music.cue("spilt")
		Arts.advance(run,d,used)

# A single timed input, never force a fighter out of stun or loan an absent fan.
var warning:=""
var fill:=0.
var committed:=false

func _tell(kind:String,progress:float,caption:String):
	warning=kind
	fill=clampf(progress,0.,1.)
	banner.text=caption
	banner.modulate=Color("aeffea") if kind=="open" else Color.WHITE

func _boss(d,keys:Dictionary)->Dictionary:
	var b=d.players[1]
	var p=d.players[0]
	warning=""
	banner.modulate=Color.WHITE
	if b.health<=0 or p.health<=0:return {}
	if phase<0 and b.health<=52:
		phase=d.tick
		moonrise.emit()
		if run.flags.get("help",false):
			p.health=mini(100,p.health+18)
	if phase<0:
		# Step into throwing distance. The player can interrupt the wind-up.
		if d.tick<20:return {axis=signi(p.x-b.x)}
		if d.tick<60:
			_tell("fan",(d.tick-20)/40.,"飞扇试探   ·   格挡，或冲刺穿过")
			return {}
		if d.tick==60 and b.can_ranged() and b.state==b.State.FREE and b.grounded:
			return {ranged=true}
		if d.tick<131:
			banner.text=""
			if d.tick>95 and b.state!=b.State.ATTACK:
				_tell("open",(131-d.tick)/36.,"扇势已尽   ·   近身反击")
			return {}
		keys.skill=false
		keys.ultimate=false
		return keys
	var elapsed:int=d.tick-phase
	arena.chapter_night=.84*smoothstep(0,55,elapsed)
	arena.chapter_pulse=sin(PI*clampf(elapsed/48.,0.,1.))
	var beat:int=elapsed%310
	banner.text=""
	if elapsed<54:
		banner.text="血月当空   ·   阿霜护佑，回复十八生命" if run.flags.get("help",false) else "血月当空   ·   你出腿前，肩膀总先沉一沉。"
		return {}
	if beat>=54 and beat<109:
		committed=false
		if b.state!=b.State.FREE or not b.grounded:
			_tell("open",(109-beat)/55.,"扇势受阻   ·   追击")
		elif b.fan.is_empty():
			_tell("silk",(beat-54)/55.,"赤缕将至   ·   全境索敌，按住防御")
		else:_tell("open",(109-beat)/55.,"空手破绽   ·   抢攻")
		return {}
	if beat==109 and b.state==b.State.FREE and b.grounded and b.fan.is_empty():
		b.energy=maxi(b.energy,50)
		committed=true
		return {skill=true}
	if beat>=109 and beat<191:
		if b.state!=b.State.ATTACK:
			_tell("open",(191-beat)/82.,"断势   ·   反击" if not committed else "赤缕散尽   ·   反击")
		return {}
	keys.skill=false
	keys.ultimate=false
	return keys

# One-way platforms can put the fighters too far apart vertically for
# ground attacks. After two seconds, seek the nearest drop or jump up.
func _regroup(d,keys:Dictionary)->Dictionary:
	var hero=d.players[0]
	var foe=d.players[1]
	if not d.platforms or absf(foe.y-hero.y)<39:
		split_since=-1
	elif split_since<0:
		split_since=d.tick
	elif d.tick-split_since>=120 and foe.grounded and foe.state==foe.State.FREE:
		if foe.y>hero.y:
			return {jump=true,axis=signi(hero.x-foe.x)}
		for ledge in d.platforms:
			if ledge.y==foe.y and foe.x>=ledge.x_from and foe.x<=ledge.x_to:
				var left:bool=foe.x-ledge.x_from<ledge.x_to-foe.x
				return {axis=-1 if left else 1}
	return keys