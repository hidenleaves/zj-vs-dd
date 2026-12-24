extends SceneTree
## Driven by tools/updates/delta_trial.py with a temporary, loopback-only feed.

const Channel := preload("res://scripts/update/channel.gd")
var origin: String
var sandbox: String
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func check_clean(folder: String, route: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".part") or file.ends_with(".patch"):
			check(false, route + " staging cleanup " + file)
			return
	check(true, route + " staging cleanup")

func connect_trial(route: String) -> Node:
	var client: Node = load("res://scripts/autoload/version_client.gd").new()
	root.add_child(client)
	client._testing = true
	client._disabled = false
	client.platform = "android"
	client._trial_apk = sandbox.path_join("wrong.apk" if route == "mismatch" else "old.apk")
	client.folder = sandbox.path_join(route) + "/"
	client.pem = FileAccess.get_file_as_string(sandbox.path_join("public.pem"))
	client.origins.assign([origin + "/" + route])
	client._boot()
	await client.check_latest(true)
	check(client.update_available and client.required and not client.can_connect(), route + " mandatory")
	return client

func run_trial(route: String) -> void:
	var client := await connect_trial(route)
	if not client.update_available:
		client.queue_free()
		return
	var target: Dictionary = client._item
	check((route == "legacy") == (not target.has("deltas")), route + " manifest")
	await client.download_update()
	if route == "resume":
		check(not client.ready_to_apply and client.progress == -1 and not FileAccess.file_exists(client._file), "503 leaves no APK")
		check_clean(client.folder, route)
		# Simulate a restart; check_latest() runs cache cleanup before the retry.
		client.queue_free()
		await process_frame
		client = await connect_trial(route)
		await client.download_update()
	check_clean(client.folder, route)
	if route == "bad_target":
		check(not client.ready_to_apply and client.progress == -1 and not FileAccess.file_exists(client._file), "invalid final SHA")
		client.queue_free()
		return
	check(client.ready_to_apply and client.progress == 100 and not client.busy, route + " complete")
	check(FileAccess.get_sha256(client._file) == target.sha256, route + " result identical")
	check(not client.can_connect(), route + " still gated before install")
	if route == "normal":
		# Tampering after assembly must prevent handoff to the OS installer.
		var bad := FileAccess.open(client._file, FileAccess.WRITE)
		bad.store_string("changed")
		bad.close()
		await client.apply_update()
		check(not client.ready_to_apply and client.progress == -1, "pre-install recheck")
		await client.download_update()
		check(client.ready_to_apply and FileAccess.get_sha256(client._file) == target.sha256, "rebuild from patch cache")
		for invalid in ["bad_signature", "malformed", "rollback", "conflict"]:
			client.origins.assign([origin + "/" + invalid])
			await client.check_latest(true)
			check(not client.can_connect() and not client.update_available and not client.ready_to_apply, invalid)
			check(client._saved("last").get("sequence") == Channel.BUILD.android + 1, invalid + " retained trusted release")
	client.queue_free()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].begins_with("http://127.0.0.1:") \
			or not args[0].trim_prefix("http://127.0.0.1:").is_valid_int() or not args[1].is_absolute_path():
		printerr("Use tools/updates/delta_trial.py to start the loopback fixture")
		quit(1)
		return
	origin = args[0]
	sandbox = args[1]
	for route in ["normal", "resume", "mismatch", "missing", "corrupt", "bad_patch", "bad_target", "cached", "legacy"]:
		await run_trial(route)
	print("DELTA_CLIENT checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
