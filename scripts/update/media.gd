extends RefCounted
# Only decoded media may shadow game resources. No scripts or arbitrary mount.
static func empty_pack(path:String)->bool:
	# An empty cumulative patch removes all overrides. Never mistake a corrupt
	# archive or a rejected file for a request to revert the current artwork.
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()!=22:return false
	return file.get_buffer(22)=="504b0506000000000000000000000000000000000000".hex_decode()

static func replace(old:Dictionary,current:Dictionary)->bool:
	# Read every removed original before changing the resource cache. Keep the
	# old resources alive for any scene which has not freed its references yet.
	var restore:={}
	for key in old:
		if current.has(key):continue
		var original:=ResourceLoader.load(key,"",ResourceLoader.CACHE_MODE_IGNORE)
		if not original:return false
		restore[key]=original
	for key in restore:restore[key].take_over_path(key)
	for key in current:current[key].take_over_path(key)
	return true

static func decode(path:String)->Dictionary:
	var zip:=ZIPReader.new()
	if zip.open(path)!=OK:return {}
	var files:=zip.get_files()
	if files.size()>256:return {}
	var result:={}
	var total:=0
	var pixels:=0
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
				pixels+=image.get_width()*image.get_height()
				if pixels>16777216:return {}
				resource=ImageTexture.create_from_image(image)
			"ogg":
				# The packager emits a single Vorbis identification packet on page 0.
				if bytes.size()<58 or bytes[26]!=1 or bytes.slice(28,35)!="01766f72626973".hex_decode():return {}
				if bytes[39] not in [1,2] or bytes.decode_u32(40)<8000 or bytes.decode_u32(40)>96000:return {}
				resource=AudioStreamOggVorbis.load_from_buffer(bytes)
			"wav":
				var stream:=AudioStreamWAV.load_from_buffer(bytes)
				if not stream or stream.format not in [AudioStreamWAV.FORMAT_8_BITS,AudioStreamWAV.FORMAT_16_BITS]:return {}
				if stream.mix_rate<8000 or stream.mix_rate>96000:return {}
				resource=stream
			_:return {}
		if not resource:return {}
		result[target]=resource
	zip.close()
	return result
