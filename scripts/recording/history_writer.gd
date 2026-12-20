extends RefCounted
## One short desktop write transaction per local history. The directory is
## created atomically, even where FileAccess permits concurrent writers.
var folder := ""
var marker := ""


func acquire(history_path: String) -> bool:
	if OS.has_feature("web"):
		return true
	folder = ProjectSettings.globalize_path(history_path) + ".writing"
	marker = folder.path_join("owner_" + str(OS.get_process_id()))
	var deadline := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < deadline:
		if DirAccess.make_dir_absolute(folder) == OK:
			var owner := FileAccess.open(marker, FileAccess.WRITE)
			if owner != null:
				owner.close()
				return true
			DirAccess.remove_absolute(folder)
			return false
		if DirAccess.dir_exists_absolute(folder):
			_recover_interrupted_write()
		OS.delay_msec(2)
	return false


func release() -> void:
	if not folder.is_empty() and DirAccess.remove_absolute(marker) == OK:
		DirAccess.remove_absolute(folder)


func _recover_interrupted_write() -> void:
	# Never inspect or remove a live writer's just-created marker. Some backends
	# cannot query PIDs belonging to another instance of the same executable.
	var created := FileAccess.get_modified_time(folder)
	if created <= 0 or Time.get_unix_time_from_system() - created < 30:
		return
	var markers := DirAccess.get_files_at(folder)
	if markers.is_empty():
		DirAccess.remove_absolute(folder)
	elif markers.size() == 1 and markers[0].begins_with("owner_"):
		var pid := markers[0].trim_prefix("owner_")
		if pid.is_valid_int() and int(pid) > 0 and not OS.is_process_running(int(pid)):
			if DirAccess.remove_absolute(folder.path_join(markers[0])) == OK:
				DirAccess.remove_absolute(folder)
