extends RefCounted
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
