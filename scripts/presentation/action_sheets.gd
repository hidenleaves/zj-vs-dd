extends RefCounted
## The sprite grid is in source pixels. Only visual pages are cached.
const ROOT := "res://assets/hd"
static var recent := {}
static var usage := 0
static var joint: Array = []

static func image(path: String) -> Image:
	var file := path.get_basename()+".hdb"
	var im := Image.new()
	var data := FileAccess.get_file_as_bytes(file)
	if data.is_empty() or im.load_webp_from_buffer(data)!=OK:
		push_error("Missing or unreadable action sheet "+file)
		return null
	return im

# Animated pairs share a page. Keep the two seats' current frame pinned even
# when several companion and weapon layers are submitted in the same draw.
static func use(tex: Texture2D) -> void:
	var key := tex.get_instance_id()
	if recent.has(key):
		recent[key].tick=Engine.get_process_frames()

static func track(tex: Texture2D, store: Dictionary, keys: Array, refs: Array, extra: Dictionary={}) -> void:
	var bytes:=int(tex.get_width()*tex.get_height()*16/3)
	recent[tex.get_instance_id()]={"bytes":bytes,"tick":Engine.get_process_frames(),"tex":tex,"store":store,"keys":keys,"refs":refs,"extra":extra}
	usage+=bytes
	var budget:=(144 if OS.has_feature("web") or OS.has_feature("mobile") else 288)*1024*1024
	while usage>budget:
		var id:=0
		var oldest:=Engine.get_process_frames()-1
		for candidate in recent:
			if recent[candidate].tick<oldest:
				oldest=recent[candidate].tick
				id=candidate
		if id==0:break
		forget(id)

static func forget(key: int) -> void:
	var page: Dictionary=recent[key]
	for id in page["keys"]:
		page.store.erase(id)
		page.extra.erase(id)
	page.refs.erase(page.tex)
	joint.erase(page.tex)
	usage-=int(page.bytes)
	recent.erase(key)

static func release() -> void:
	for key in recent.keys():
		forget(key)
	joint.clear()
	usage=0
