extends RefCounted
## Rebuild a signed APK in a private staging file. Runs on the update worker.
## The signed manifest authenticates both inputs and the exact output bytes.
const Policy := preload("res://scripts/update/policy.gd")
const MAGIC := "ZJDELTA1"
const MAX_FRAME := 1048576
const MAX_PACKED := MAX_FRAME + 1024
const COPY_BUFFER := 256 * 1024
const COPY := 0x43
const LITERAL := 0x4c

static func apply(base_path: String, patch_path: String, output_path: String, delta: Dictionary, target: Dictionary) -> String:
	if delta.get("kind") != "apk_delta" or delta.get("format") != 1 or target.get("kind") != "apk":
		return "不支持的差分格式"
	if not Policy.positive(delta.get("base_build")) or not Policy.positive(target.get("build")) \
			or delta.get("build") != target.build or delta.base_build >= target.build:
		return "差分版本不匹配"
	if not Policy.positive(target.get("size")) or target.size > Policy.MAX_SIZE or not Policy.valid_hash(target.get("sha256")):
		return "目标安装包信息不完整"
	if output_path.is_empty() or FileAccess.file_exists(output_path):
		return "差分临时文件已存在或路径无效"
	var patch := _verified(patch_path, delta.get("size"), delta.get("sha256"), Policy.MAX_DELTA)
	if not patch:
		return "差分包校验失败"
	if patch.get_buffer(MAGIC.length()) != MAGIC.to_ascii_buffer():
		return "差分包标识错误"
	var base := _verified(base_path, delta.get("base_size"), delta.get("base_sha256"), Policy.MAX_SIZE)
	if not base:
		return "已安装版本与差分基包不一致"
	var output := FileAccess.open(output_path, FileAccess.WRITE)
	if not output:
		return "无法创建差分临时文件"
	var error := _rebuild(base, patch, output, int(target.size))
	output.close()
	if error.is_empty() and not _verified(output_path, target.size, target.sha256, Policy.MAX_SIZE):
		error = "差分合成后的安装包校验失败"
	if not error.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(output_path))
	return error

static func _verified(path: String, size: Variant, digest: Variant, limit: int) -> FileAccess:
	if not Policy.positive(size) or size > limit or not Policy.valid_hash(digest):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != size or FileAccess.get_sha256(path) != digest:
		return null
	return file

static func _rebuild(base: FileAccess, patch: FileAccess, output: FileAccess, target_size: int) -> String:
	var end := patch.get_length()
	while patch.get_position() < end:
		if end - patch.get_position() < 8:
			return "差分数据帧头不完整"
		var raw_length := patch.get_32()
		var packed_length := patch.get_32()
		if raw_length < 1 or raw_length > MAX_FRAME or packed_length < 1 or packed_length > MAX_PACKED \
				or packed_length > end - patch.get_position():
			return "差分数据帧长度无效"
		var packed := patch.get_buffer(packed_length)
		if packed.size() != packed_length:
			return "差分数据帧读取失败"
		var raw := packed.decompress(raw_length, FileAccess.COMPRESSION_DEFLATE)
		if raw.size() != raw_length:
			return "差分数据解压失败"
		var error := _apply_frame(raw, base, output, target_size)
		if not error.is_empty():
			return error
	if output.get_position() != target_size:
		return "差分合成长度与目标不符"
	return ""

static func _apply_frame(raw: PackedByteArray, base: FileAccess, output: FileAccess, target_size: int) -> String:
	var cursor := 0
	while cursor < raw.size():
		var op := raw[cursor]
		cursor += 1
		if op != COPY and op != LITERAL:
			return "差分指令类型无效"
		if raw.size() - cursor < (8 if op == COPY else 4):
			return "差分指令头不完整"
		var offset := 0
		if op == COPY:
			offset = raw.decode_u32(cursor)
			cursor += 4
		var length := raw.decode_u32(cursor)
		cursor += 4
		if length == 0 or length > target_size - output.get_position():
			return "差分指令超出目标范围"
		if op == LITERAL:
			if length > raw.size() - cursor:
				return "差分新增数据不完整"
			if not output.store_buffer(raw.slice(cursor, cursor + length)):
				return "写入差分数据失败"
			cursor += length
		else:
			if length > base.get_length() - offset:
				return "差分指令超出基包范围"
			base.seek(offset)
			while length > 0:
				var count := mini(length, COPY_BUFFER)
				var data := base.get_buffer(count)
				if data.size() != count or not output.store_buffer(data):
					return "复制基包数据失败"
				length -= count
	return ""
