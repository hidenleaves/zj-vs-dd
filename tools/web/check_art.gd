extends SceneTree
## Check authored WebP files against what Godot actually imported. Keep imported
## texture data whenever even a single non-transparent pixel is different.
func _initialize() -> void:
	var eligible := PackedStringArray()
	scan("res://assets/inn", eligible)
	# Existing art already in WebP may be reused only after comparing the
	# original with the real import. Even hidden RGB must match for combat.
	for folder in ["characters","ui","arena","vfx"]:
		scan("res://assets/"+folder,eligible,true)
	var dest := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if dest == null:
		quit(1)
		return
	dest.store_string("\n".join(eligible))
	dest.close()
	print("Web artwork verified for direct packaging: ", eligible.size())
	quit()

func scan(dir: String, out: PackedStringArray, exact:=false) -> void:
	for folder in DirAccess.get_directories_at(dir):
		scan(dir.path_join(folder), out, exact)
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".webp"):
			continue
		var path := dir.path_join(file)
		var data := FileAccess.get_file_as_bytes(path)
		if data.slice(12,16).get_string_from_ascii() not in ["VP8 ", "VP8X"]:
			continue
		var image := Image.new()
		var texture := load(path) as Texture2D
		if not texture or image.load_webp_from_buffer(data) != OK:
			continue
		if same_pixels(image, texture.get_image(), exact):
			out.append(path.trim_prefix("res://"))

func same_pixels(source: Image, imported: Image, exact:bool) -> bool:
	if not imported or source.get_size() != imported.get_size() or imported.has_mipmaps():
		return false
	source.convert(Image.FORMAT_RGBA8)
	imported.convert(Image.FORMAT_RGBA8)
	var a := source.get_data().to_int32_array()
	var b := imported.get_data().to_int32_array()
	if a == b:
		return true
	if exact:return false
	# Nearest-filtered scenery may have RGB edge bleed under fully clear alpha.
	for i in a.size():
		if a[i] != b[i] and ((a[i] | b[i]) & 0xff000000) != 0:
			return false
	return true
