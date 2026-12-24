extends SceneTree

const Delta := preload("res://scripts/update/apk_delta.gd")
var failures := 0
var checks := 0
var base_path: String
var patch_path: String
var output_path: String
var delta: Dictionary
var target: Dictionary

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func put(path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null and file.store_buffer(data), "write fixture")
	if file: file.close()

func word(n: int) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(4)
	buf.encode_u32(0, n)
	return buf

func copy(start: int, length: int) -> PackedByteArray:
	return "C".to_ascii_buffer() + word(start) + word(length)

func frame(data: PackedByteArray) -> PackedByteArray:
	var packed := data.compress(FileAccess.COMPRESSION_DEFLATE)
	return word(data.size()) + word(packed.size()) + packed

func prepare(data: PackedByteArray) -> void:
	put(patch_path, data)
	delta.size = data.size()
	delta.sha256 = FileAccess.get_sha256(patch_path)

func reject(label: String, data: PackedByteArray) -> void:
	prepare(data)
	var error := Delta.apply(base_path, patch_path, output_path, delta, target)
	check(not error.is_empty() and not FileAccess.file_exists(output_path), label)

# Optional cross-language integration test: -- scratch-dir base.apk patch.bin target.apk
func replay(old: String, patch: String, full: String) -> void:
	for path in [old, patch, full]:
		if not FileAccess.file_exists(path):
			check(false, "missing fixture " + path)
			return
	delta.base_size = FileAccess.open(old, FileAccess.READ).get_length()
	delta.base_sha256 = FileAccess.get_sha256(old)
	delta.size = FileAccess.open(patch, FileAccess.READ).get_length()
	delta.sha256 = FileAccess.get_sha256(patch)
	target.size = FileAccess.open(full, FileAccess.READ).get_length()
	target.sha256 = FileAccess.get_sha256(full)
	var started := Time.get_ticks_msec()
	var error := Delta.apply(old, patch, output_path, delta, target)
	var elapsed := Time.get_ticks_msec() - started
	check(error.is_empty() and FileAccess.get_sha256(output_path) == target.sha256, "replay " + error)
	print("APK_DELTA_REPLAY base=", old.get_file(), " patch_bytes=", delta.size, " target_bytes=", target.size,
			" elapsed_ms=", elapsed, " SHA256=", FileAccess.get_sha256(output_path))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var root_path := args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var folder := root_path.path_join("delta-" + str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec()))
	if DirAccess.make_dir_absolute(folder) != OK:
		printerr("Cannot create test directory ", folder)
		quit(1)
		return
	base_path = folder.path_join("base.apk")
	patch_path = folder.path_join("patch.bin")
	output_path = folder.path_join("new.apk")
	var base := "0123456789".repeat(70000).to_ascii_buffer()
	put(base_path, base)
	delta = {"kind":"apk_delta", "format":1, "base_build":14, "build":15, "base_size":base.size(),
		"base_sha256":FileAccess.get_sha256(base_path)}
	# Python struct.pack('<II', ...) + zlib.compress, separate from Godot's compressor.
	var fixture := "5a4a44454c5441311100000015000000789c73666660606002621f10a3a2b20a000a150203".hex_decode()
	prepare(fixture)
	target = {"kind":"apk", "build":15, "size":5, "sha256":"34xyz".sha256_text()}
	var error := Delta.apply(base_path, patch_path, output_path, delta, target)
	check(error.is_empty() and FileAccess.get_file_as_string(output_path) == "34xyz", "Python fixture " + error)
	check(not Delta.apply(base_path, patch_path, output_path, delta, target).is_empty(), "refuse overwrite")
	check(not Delta.apply(base_path, patch_path, base_path, delta, target).is_empty(), "protect base")
	check(not Delta.apply(base_path, patch_path, patch_path, delta, target).is_empty(), "protect patch")
	DirAccess.remove_absolute(output_path)
	var magic := Delta.MAGIC.to_ascii_buffer()
	var first := magic + frame(copy(1, 600000))
	var stream := first + frame("L".to_ascii_buffer() + word(3) + "XYZ".to_ascii_buffer() + copy(0, 2))
	var expected := base.slice(1, 600001).get_string_from_ascii() + "XYZ01"
	target.size = expected.length()
	target.sha256 = expected.sha256_text()
	prepare(stream)
	var thread := Thread.new()
	if thread.start(Delta.apply.bind(base_path, patch_path, output_path, delta, target)) == OK:
		var result: Variant = thread.wait_to_finish()
		check(result is String and result.is_empty() and FileAccess.get_sha256(output_path) == target.sha256, "multi-frame worker")
	else:
		check(false, "start worker")
	DirAccess.remove_absolute(output_path)
	reject("empty stream", magic)
	reject("wrong magic", "X".to_ascii_buffer() + stream.slice(1))
	reject("truncated frame", stream.slice(0, stream.size() - 1))
	reject("truncated header", first + word(2))
	reject("oversize raw", magic + word(1048577) + word(1) + PackedByteArray([0]))
	reject("oversize packed", magic + word(1) + word(1049601))
	reject("unknown opcode", magic + frame(PackedByteArray([42])))
	reject("short COPY", magic + frame(copy(0, 5).slice(0, 8)))
	reject("short LITERAL", magic + frame("L".to_ascii_buffer() + word(2) + PackedByteArray([0])))
	reject("zero length", magic + frame(copy(0, 0)))
	reject("base overflow", magic + frame(copy(base.size() - 2, 3)))
	reject("offset overflow", magic + frame(copy(0xffffffff, 1)))
	reject("target overflow", first + frame(copy(0, 6)))
	reject("missing output", first)
	reject("output hash mismatch", magic + frame(copy(0, target.size)))
	prepare(stream)
	for field in ["sha256", "base_sha256", "size", "base_size", "format", "base_build"]:
		var wrong := delta.duplicate()
		wrong[field] = "f".repeat(64) if field.ends_with("sha256") else 15
		check(not Delta.apply(base_path, patch_path, output_path, wrong, target).is_empty() \
				and not FileAccess.file_exists(output_path), "bad " + field)
	check(FileAccess.get_sha256(base_path) == delta.base_sha256 and FileAccess.get_sha256(patch_path) == delta.sha256, "inputs untouched")
	if args.size() == 4: replay(args[1], args[2], args[3])
	for path in [base_path, patch_path, output_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	check(DirAccess.remove_absolute(folder) == OK, "cleanup")
	print("APK_DELTA_TEST checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
