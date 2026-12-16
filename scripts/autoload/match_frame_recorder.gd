extends RefCounted
## Gzip-compressed JSONL writer for one match. One object is written per logical frame.

const FORMAT_VERSION := 1

var path := ""
var frame_count := 0
var last_error := ""
var _file: FileAccess = null


func _init(target_path: String = "", header: Dictionary = {}) -> void:
	path = target_path
	if path.is_empty():
		return
	var directory := ProjectSettings.globalize_path(path.get_base_dir())
	if not DirAccess.dir_exists_absolute(directory):
		var error := DirAccess.make_dir_recursive_absolute(directory)
		if error != OK:
			last_error = "无法创建逐帧目录"
			return
	_file = FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if _file == null:
		last_error = "无法创建逐帧文件"
		return
	var first := header.duplicate(true)
	first["type"] = "header"
	first["format_version"] = FORMAT_VERSION
	if not _file.store_line(JSON.stringify(first)):
		last_error = "无法写入逐帧文件头"
		_file.close()
		_file = null


func is_open() -> bool:
	return _file != null


func write_frame(frame: Dictionary) -> bool:
	if _file == null:
		return false
	if not _file.store_line(JSON.stringify(frame)):
		last_error = "写入逐帧数据失败"
		return false
	frame_count += 1
	return true


func finish() -> bool:
	if _file == null:
		return last_error.is_empty()
	_file.flush()
	_file.close()
	_file = null
	return last_error.is_empty()


func abort() -> void:
	if _file != null:
		_file.close()
		_file = null
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
