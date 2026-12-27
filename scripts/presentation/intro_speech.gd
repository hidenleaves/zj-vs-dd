extends AudioStreamPlayer
## Optional single-speaker lane. The recording never advances the entrance
## clock or displaces weapon audio. Missing takes leave captions and foley.
const Dialogue=preload("res://scripts/presentation/intro_dialogue.gd")
var clips:Array[AudioStream]=[]
var speaker:=-1
var _take:=-1


func _ready()->void:
	bus=&"CastVoice" if AudioServer.get_bus_index(&"CastVoice")>=0 else &"SFX"
	if AudioServer.get_bus_index(bus)<0:bus=&"Master"
	volume_db=-2.


func clear()->void:
	stop()
	stream_paused=false
	stream=null
	clips.clear()
	speaker=-1
	_take=-1


func prepare(cast)->void:
	clear()
	for line in cast.lines:clips.append(Dialogue.recording(line))


func advance(cast,previous:int)->void:
	var index:int=cast.line_index()
	if speaker>=0 and index!=_take:
		stop()
		stream=null
		speaker=-1
		_take=-1
	if index<0 or index==_take or index>=clips.size() or clips[index]==null:return
	var cue:int=cast.lines[index].cue
	# A duplicate commit, skipped shot or stale packet cannot replay a line.
	if previous>=cue or cast.elapsed<cue or cast.elapsed-previous>Dialogue.MAX_LATE:return
	_take=index
	speaker=cast.lines[index].seat
	stream=clips[index]
	play()
