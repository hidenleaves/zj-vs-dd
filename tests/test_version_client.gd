extends SceneTree

const Version = preload("res://scripts/autoload/version_client.gd")

var checks := 0
var failures := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	check(Version.compare_versions("0.3.0","0.2.9")==1,"newer semantic version")
	check(Version.compare_versions("v1.2","1.2.0")==0,"v prefix and missing patch")
	check(Version.compare_versions("0.2.9","0.3.0")==-1,"older semantic version")

	var manifest := {
		"version":"0.3.0",
		"download_url":"https://github.com/hidenleaves/zj-vs-dd/releases/latest/download/versus.pck",
		"sha256":"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
	}
	check(Version.valid_manifest(manifest),"valid release manifest")
	var wrong_host := manifest.duplicate()
	wrong_host.download_url="https://example.com/versus.pck"
	check(not Version.valid_manifest(wrong_host),"reject foreign download host")
	var wrong_hash := manifest.duplicate()
	wrong_hash.sha256="not-a-hash"
	check(not Version.valid_manifest(wrong_hash),"reject invalid checksum")

	var node=Version.new()
	check(node.current_version()=="0.6.0","project advertises current client version")
	check(Version.MANIFEST_URL.contains("releases/latest/download/version.json"),"manifest URL uses latest release")
	check(Version.RELEASE_PREFIX.contains("releases/latest/download/"),"update URL is pinned to project releases")
	check(Version.WINDOWS_LAUNCHER=="启动游戏.cmd","Windows updater resumes through environment launcher")
	node.free()

	print("VERSION_CLIENT checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
