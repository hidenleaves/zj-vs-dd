extends RefCounted

const Spear = preload("res://scripts/characters/yanchi/sound.gd")
const Arrival = preload("res://scripts/presentation/intro_spear.gd")
const Ink = preload("res://scripts/characters/yanqiu/sound.gd")
const FAN = preload("res://assets/audio/combat/fan_cast.wav")
const SWORD = preload("res://assets/audio/combat/sky_blade.wav")
const THUNDER = preload("res://assets/audio/combat/fox_thunder.wav")
const DASH = preload("res://assets/audio/combat/dash_air.wav")
const SWING = preload("res://assets/audio/combat/swing.wav")
const LAND = preload("res://assets/audio/combat/land.wav")

const FOOT = preload("res://assets/audio/combat/foot.wav")
const LEAP = preload("res://assets/audio/combat/leap.wav")
const BLADE = preload("res://assets/audio/combat/blade.wav")
const FAN_EDGE = preload("res://assets/audio/combat/fan.wav")
const KNIFE = preload("res://assets/audio/combat/knife.wav")
const FURY = preload("res://assets/audio/combat/fury.wav")
const STORM = preload("res://assets/audio/combat/storm.wav")
const FOX = preload("res://assets/audio/combat/fox.wav")
const WIND = preload("res://assets/audio/combat/wind.wav")
const FLURRY = preload("res://assets/audio/combat/flurry.wav")
const BURST = preload("res://assets/audio/combat/burst.wav")
const STEEL = preload("res://assets/audio/combat/steel.wav")
const CATCH_FAN = preload("res://assets/audio/combat/catch_fan.wav")

const FINISH = preload("res://assets/audio/combat/finisher.wav")
const CHARGED = preload("res://assets/audio/combat/charged.wav")
const VORTEX = preload("res://assets/audio/combat/vortex.wav")
const MOON = preload("res://assets/audio/combat/moon.wav")
const TEMPEST = preload("res://assets/audio/combat/tempest.wav")


# First transients align with the decisive drawing, in 60 Hz ticks.
# This lane is reserved for objects, clothing and feet, never speech.
const SLEEVE=preload("res://assets/audio/duel/sleeve.ogg")
const LEAD:={"zj":10,"boxer":8,"xuanling":7,"yanqiu":8,"xuanyi":-8,"qingya":4,"shenbaiye":9}
const DETAIL:={
	"zj":[[16,LAND,-17.,.77],[34,CATCH_FAN,-19.,.68],[73,CATCH_FAN,-15.,.72],[101,CHARGED,-22.,1.23]],
	"boxer":[[6,SLEEVE,-20.,1.08],[20,SLEEVE,-18.,1.3],[34,SLEEVE,-16.,.85],
			[74,FOOT,-19.,1.09],[86,SLEEVE,-19.,1.1],[104,FOOT,-15.,.95]],
	"xuanling":[[12,SLEEVE,-22.,1.04],[41,SLEEVE,-17.,.82],
			[81,SLEEVE,-21.,1.11],[104,SLEEVE,-20.,1.28]],
	"yanqiu":[[13,"point",-19.],[36,"stroke",-17.],[55,"crane",-20.],[83,"silk",-19.],[106,"silk",-21.]],
	"xuanyi":[[13,CATCH_FAN,-15.,1.12],[26,SLEEVE,-18.,.8],[40,SLEEVE,-17.,1.03],
			[70,FAN_EDGE,-20.,1.09],[116,SLEEVE,-21.,1.04]],
	"qingya":[[12,SLEEVE,-18.,1.04],[30,SLEEVE,-20.,.83],[70,SLEEVE,-16.,1.2],
			[91,SLEEVE,-19.,.79],[108,FOOT,-19.,1.03]],
	"yanchi":[[1,"thrust",-13.,1.08],[Arrival.IMPACT,"strike",-12.,.92],
			[Arrival.CHASE+6,DASH,-14.,.87],[Arrival.CATCH,FOOT,-16.,.81],
			[Arrival.TURN+2,"wheel",-14.,1.01],[Arrival.WAIST+2,"whorl",-15.,.84],
			[Arrival.LAND,LAND,-17.,.96]],
	"shenbaiye":[[14,SLEEVE,-18.,.72],[36,SLEEVE,-19.,1.02],
			[86,SLEEVE,-22.,1.12],[104,SLEEVE,-21.,.9]],
	"moqianji":[[13,CATCH_FAN,-19.,.89],[26,CATCH_FAN,-17.,1.24],[48,SLEEVE,-18.,.82],[69,SLEEVE,-19.,1.28],
			[93,LAND,-13.,.72],[106,STEEL,-15.,.78]],
}


static func gesture_detail(voice:AudioStreamPlayer,id:String,previous:int,now:int)->void:
	if not DETAIL.has(id):return
	for cue in DETAIL[id]:
		if cue[0]>now:return
		if previous>=cue[0]:continue
		if id=="yanqiu":Ink.cue(null,cue[1],cue[2],voice)
		elif cue[1] is String:Spear.play(voice,cue[1],cue[2],cue[3])
		else:
			voice.stream=cue[1]
			voice.volume_db=cue[2]
			voice.pitch_scale=cue[3]
			voice.play()
		return


static func cast_accent(p) -> AudioStream:
	if p.spirit: return THUNDER
	match p.kind:
		1: return CHARGED
		2: return WIND
		3: return load("res://assets/characters/yanqiu/audio/river.wav")
		4: return FAN_EDGE
		5: return BLADE
		6: return load(Spear.ROOT + "thrust.wav")
		7: return STEEL
	return BURST

static func technique(p) -> AudioStream:
	if p.move == 5:
		if p.spirit: return FOX
		match p.kind:
			1: return CHARGED
			2: return VORTEX
			4: return MOON
			5: return TEMPEST
		return FINISH
	if p.spirit:
		return STORM
	match p.kind:
		1: return FLURRY
		2: return WIND
		4: return FURY
		5: return STEEL
	return BURST


static func footstep(voice: AudioStreamPlayer, p, previous_x: int) -> void:
	if p.kind == 3:
		return
	if p.kind == 4 and not p.fan.is_empty() and p.fan.back == p.FAN_RETURN_TICKS - 1:
		voice.stream = CATCH_FAN
		voice.volume_db = -10
		voice.pitch_scale = 1.0
		voice.play()
		return
	if p.state != p.State.FREE or not p.grounded or not p.moving or previous_x == p.x:
		voice.set_meta("stride", 0)
		return
	var stride := int(voice.get_meta("stride", 0))
	voice.set_meta("stride", (stride + 1) % 22)
	if stride == 3 or stride == 14:
		voice.stream = FOOT
		voice.volume_db = -18
		voice.pitch_scale = 1.04 if stride == 3 else 0.96
		voice.play()


static func advance(voice: AudioStreamPlayer, p, was_grounded: bool) -> void:
	if p.kind == 3: # RiverSound owns her movement and brush cues.
		return
	var clip: AudioStream
	var level := -13.0
	if p.kind==7 and p.umbrella.phase in [1,3]:
		var closing:bool=p.umbrella.phase==1
		if p.umbrella.shift==3:clip=FAN_EDGE if closing else STEEL
		elif p.umbrella.shift==19:clip=BLADE if closing else FAN
	elif p.state == p.State.ATTACK:
		if p.kind==8 and p.move in [4,5,8,11]:return # committed mechanism cues
		if p.kind == 6:
			Spear.advance(voice, p)
			return
		var start := int(p.moves[p.move].start)
		if p.kind==7:
			var night:bool=p.umbrella.phase==2
			if p.age==maxi(1,start-2):
				clip=BLADE if night else FAN_EDGE
				if p.move==8:clip=SWORD
				elif p.move==4:clip=FLURRY if night else FAN
				elif p.move==5:clip=TEMPEST
				level=-10. if p.move in [4,5,8] else -15.
			elif p.move==4 and p.confirmed:
				if night and p.age in [18,30,42]:clip=KNIFE
				elif not night and p.age in [20,44,68]:clip=WIND if p.age<68 else CATCH_FAN
			elif p.move==5 and p.age==32:clip=STEEL
		elif p.move == 8:
			level = -9.0
			if p.kind == 5 and p.age == start - 5:
				clip = SWORD
			elif p.kind == 4 and p.age == start:
				clip = FAN
			elif p.spirit and p.age == start:
				clip = THUNDER
			elif p.kind == 2 and p.age == start:
				clip = KNIFE
		elif p.move == 5 and p.age == start:
			clip = technique(p)
			level = -7.0
		elif p.move == 4 and p.age == maxi(1,start-3):
			clip = technique(p)
			level = -11.0
		elif p.move in [1,2,3,6,7,9] and p.age == maxi(1,start-2):
			clip = SWING
			if p.kind == 5:
				clip = BLADE
			elif p.kind == 4 and p.move != 2:
				clip = FAN_EDGE
			elif p.spirit and p.move in [3,7]:
				clip = STORM
			elif p.kind == 1 and p.move == 7:
				clip = FLURRY
	elif p.state == p.State.DASH and p.cooldown == p.DASH_COOLDOWN:
		clip = DASH
	elif was_grounded and not p.grounded and p.vy < 0:
		clip = LEAP
	elif p.grounded and not was_grounded:
		clip = LAND
	if clip != null:
		voice.stream = clip
		# This lane also carried a pitched entrance accent before FIGHT.
		voice.pitch_scale = 1.0
		voice.volume_db = level
		voice.play()
