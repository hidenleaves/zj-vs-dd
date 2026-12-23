extends RefCounted
# Only decoded media may shadow game resources. No scripts or arbitrary mount.
static func decode(path:String)->Dictionary:
	var zip:=ZIPReader.new()
	if zip.open(path)!=OK:return {}
	var files:=zip.get_files()
	if files.size()>256:return {}
	var result:={}
	var total:=0
	for name in files:
		if not name.begins_with("assets/") or name.contains("\\") or name.contains(":") or name.contains("//") or name.split("/").has("..") or name.split("/").has("."):return {}
		var target:="res://"+name
		if result.has(target):return {}
		var bytes:=zip.read_file(name)
		total+=bytes.size()
		if bytes.is_empty() or bytes.size()>16777216 or total>67108864:return {}
		var resource:Resource
		match name.get_extension().to_lower():
			"png","webp":
				var image:=Image.new()
				var err:=image.load_png_from_buffer(bytes) if name.ends_with(".png") else image.load_webp_from_buffer(bytes)
				if err!=OK or image.get_width()>4096 or image.get_height()>4096:return {}
				resource=ImageTexture.create_from_image(image)
			"ogg":resource=AudioStreamOggVorbis.load_from_buffer(bytes)
			"wav":resource=AudioStreamWAV.load_from_buffer(bytes)
			_:return {}
		if not resource:return {}
		result[target]=resource
	zip.close()
	return result
