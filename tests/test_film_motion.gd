extends SceneTree

const Roster=preload("res://scripts/characters/roster.gd")
const Film=preload("res://scripts/presentation/qingya_finisher.gd")

func _initialize():
	run.call_deferred()

func run():
	var ok:=true
	for slot in [4,6]:
		var clip:=Film.new()
		var assets:={}
		for path in Roster.resources(slot): assets[path]=load(path)
		root.add_child(clip)
		if not clip.prepare(assets,false,slot==4):
			quit(1)
			return
		clip.begin()
		var images:={}
		var middle:=false
		var full:=false
		var fade_out:=false
		var last:=-1.
		for tick in clip.duration_ticks:
			await physics_frame
			clip.sync(clip.duration_ticks-tick)
			if clip.movie.paused or clip.poster.visible: ok=false
			if not clip.movie.visible: continue
			var alpha:=clip.movie.self_modulate.a
			if alpha>0. and alpha<1.:
				if not full: middle=true
				else: fade_out=true
			if alpha>=.99: full=true
			if tick%8==0 and clip.movie.stream_position>last:
				last=clip.movie.stream_position
				var img:=clip.movie.get_video_texture().get_image()
				if img:
					img.resize(32,18)
					images[hash(img.get_data())]=true
		print("MOTION ",slot," decoded samples=",images.size()," entry=",middle," full=",full," exit=",fade_out)
		ok=ok and middle and full and fade_out and images.size()>=6
		clip.finish()
		clip.queue_free()
	quit(0 if ok else 1)
