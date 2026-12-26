extends RefCounted
const Protocol = preload("res://scripts/net/protocol.gd")
const Channel = preload("res://scripts/update/channel.gd")
const MEDIA_FORMAT := 1
const KINDS = {"windows":"pck","android":"apk","web":"reload"}
const MAX_SIZE = 1073741824
const MAX_DELTA = 64 * 1024 * 1024

static func positive(n:Variant)->bool:
	return (n is int or n is float) and n>0 and n<=2147483647 and n==int(n)

static func valid_hash(s:Variant)->bool:
	if not s is String or s.length()!=64:return false
	for c in s:
		if c not in "0123456789abcdef":return false
	return true

static func artifact(a:Variant,kind:String)->bool:
	if not a is Dictionary or a.get("kind")!=kind or not positive(a.get("build")):return false
	if kind=="reload":return true
	if not valid_hash(a.get("sha256")) or not positive(a.get("size")) or a.size>MAX_SIZE:return false
	if not a.get("chunks") is Array or a.chunks.size()>4096:return false
	var total:=0
	for chunk in a.chunks:
		if not chunk is Dictionary or not valid_hash(chunk.get("sha256")):return false
		if not positive(chunk.get("size")) or chunk.size>2097152:return false
		total+=int(chunk.size)
	return total==a.size

# Optional extension of the signed v1 manifest. Old clients consume the full APK.
static func valid_deltas(apk:Dictionary)->bool:
	var entries=apk.get("deltas",[])
	if not entries is Array or entries.size()>5:return false
	var builds:={}
	var digests:={}
	for delta in entries:
		if not artifact(delta,"apk_delta") or delta.get("format")!=1:return false
		if delta.build!=apk.build or delta.size>=apk.size or delta.size>MAX_DELTA:return false
		if not positive(delta.get("base_build")) or delta.base_build>=apk.build:return false
		if not positive(delta.get("base_size")) or delta.base_size>MAX_SIZE:return false
		if not valid_hash(delta.get("base_sha256")) or delta.base_sha256==apk.sha256:return false
		if builds.has(int(delta.base_build)) or digests.has(delta.base_sha256):return false
		builds[int(delta.base_build)]=true
		digests[delta.base_sha256]=true
	return true

static func delta_for(apk:Dictionary,build:int)->Dictionary:
	if apk.get("kind")!="apk":return {}
	for delta in apk.get("deltas",[]):
		if int(delta.base_build)==build:return delta
	return {}

static func verify(raw:PackedByteArray,sig:PackedByteArray,pem:String)->Dictionary:
	if raw.is_empty() or raw.size()>2097152 or sig.size()<256 or sig.size()>1024:return {}
	var key:=CryptoKey.new()
	if key.load_from_string(pem,true)!=OK:return {}
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(raw)
	if not Crypto.new().verify(HashingContext.HASH_SHA256,h.finish(),sig,key):return {}
	var data=JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary or data.get("schema")!=1:return {}
	for field in ["sequence","lobby","direct"]:
		if not positive(data.get(field)):return {}
	for field in ["rules","version"]:
		if not data.get(field) is String or data[field].is_empty() or data[field].length()>96:return {}
	if not data.get("announcement","") is String or data.get("announcement","").length()>1024:return {}
	if not data.get("mandatory") is bool or not data.get("platforms") is Dictionary:return {}
	for platform in data.platforms:
		if not KINDS.has(platform) or not artifact(data.platforms[platform],KINDS[platform]):return {}
		if platform=="android" and not valid_deltas(data.platforms.android):return {}
	if data.has("assets"):
		if not artifact(data.assets,"pack"):return {}
		if data.assets.has("base_build"):
			if not data.platforms.has("android") or not positive(data.assets.base_build):return {}
			if data.assets.base_build!=data.platforms.android.build or data.assets.build!=data.sequence:return {}
			if data.assets.build<=data.assets.base_build or data.assets.size>65*1024*1024:return {}
	return data

# Patches are complete overlays, pinned to one APK and one ruleset. A signed
# pack for another APK must never override the files in an upgraded binary.
static func applicable(data:Dictionary,platform:String)->bool:
	if not data.has("assets") or data.rules!=Channel.RULES or platform=="web":return false
	if data.lobby!=Protocol.VERSION or data.direct!=Protocol.DIRECT_VERSION:return false
	if data.assets.has("base_build"):
		return platform=="android" and int(data.assets.base_build)==Channel.BUILD.android
	return platform=="windows"

static func plan(data:Dictionary,platform:String,asset_build:int)->Dictionary:
	var binary:Dictionary=data.platforms.get(platform,{})
	var mismatch:bool=data.lobby!=Protocol.VERSION or data.direct!=Protocol.DIRECT_VERSION or data.rules!=Channel.RULES
	var newer:bool=int(binary.get("build",0))>Channel.BUILD[platform]
	var assets:Dictionary=data.get("assets",{})
	var art:bool=applicable(data,platform) and int(assets.get("build",0))>asset_build
	if mismatch and not newer:
		return {"required":true,"item":{},"error":"对战规则不兼容，等待此平台发布新版"}
	var item:Dictionary=binary if newer else (assets if art and platform!="web" else {})
	return {"required":mismatch or (data.mandatory and not item.is_empty()),"item":item,"error":""}
