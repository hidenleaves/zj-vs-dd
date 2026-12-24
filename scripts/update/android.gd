extends RefCounted
# Read only the currently installed APK, never a path supplied by a manifest.
static func installed_apk()->String:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return ""
	var activity=Engine.get_singleton("AndroidRuntime").getActivity()
	if not activity:return ""
	var path=activity.getPackageCodePath()
	if path is String and path.is_absolute_path() and path.ends_with(".apk"):
		return path
	return ""

# Android may keep base.apk outside Godot's file-access roots. Open only our
# own package through the platform, and stream it into private app storage.
# Yield between bounded native transfers to keep the update dialog responsive.
static func snapshot(tree:SceneTree,output:String,expected:int)->bool:
	var path:=installed_apk()
	if path.is_empty() or not output.begins_with("user://updates7/") or ".." in output:return false
	var files=JavaClassWrapper.wrap("java.io.File")
	var inputs=JavaClassWrapper.wrap("java.io.FileInputStream")
	var outputs=JavaClassWrapper.wrap("java.io.FileOutputStream")
	if not files or not inputs or not outputs:return false
	var source=files.File(path)
	if not source or not source.canRead() or source.length()!=expected:return false
	var dest=files.File(ProjectSettings.globalize_path(output))
	if not dest or dest.exists():return false
	var reader=inputs.FileInputStream(source)
	if not reader:return false
	var writer=outputs.FileOutputStream(dest)
	if not writer:
		reader.close()
		return false
	var channel=reader.getChannel()
	var sink=writer.getChannel()
	var offset:=0
	while channel and sink and offset<expected:
		var moved=channel.transferTo(offset,mini(4194304,expected-offset),sink)
		if not moved is int or moved<=0:break
		offset+=moved
		await tree.process_frame
	writer.close()
	reader.close()
	return offset==expected

# Sideloaded APK only. Android controls installer permission and signing checks.
static func install(path:String)->String:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return "当前环境无法启动安卓安装器"
	var activity=Engine.get_singleton("AndroidRuntime").getActivity()
	var intents=JavaClassWrapper.wrap("android.content.Intent")
	var uri=JavaClassWrapper.wrap("android.net.Uri")
	var provider=JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	var files=JavaClassWrapper.wrap("java.io.File")
	var sdk=JavaClassWrapper.wrap("android.os.Build$VERSION")
	if not activity or not intents or not provider or not files or not sdk:return "安装组件不可用"
	var manager=activity.getPackageManager()
	var package=activity.getPackageName()
	var intent=intents.Intent()
	if sdk.SDK_INT>=26 and not manager.canRequestPackageInstalls():
		intent.setAction("android.settings.MANAGE_UNKNOWN_APP_SOURCES")
		intent.setData(uri.parse("package:"+package))
		activity.startActivity(intent)
		return "允许此来源安装后，返回游戏再次点击安装"
	var apk=files.File(ProjectSettings.globalize_path(path))
	if not apk.isFile():return "安装文件不存在"
	var content=provider.getUriForFile(activity,package+".fileprovider",apk)
	if not content:return "安装包无法共享给系统"
	intent.setAction("android.intent.action.VIEW")
	intent.setDataAndType(content,"application/vnd.android.package-archive")
	intent.addFlags(1)
	activity.startActivity(intent)
	return "请在安卓系统中确认安装"
