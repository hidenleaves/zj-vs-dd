extends SceneTree

var files:PackedStringArray=[]
var errors:=0

func _initialize():
	_collect("res://")
	files.sort()
	for name in files:
		var shader:=load(name) as Shader
		if shader==null:
			printerr("FAIL shader load ",name)
			errors+=1
			continue
		var params:=shader.get_shader_uniform_list()
		print("SHADER_OK ",name," params=",params.size())
	print("SHADER_TESTS checks=",files.size()," failures=",errors)
	quit(1 if errors or files.is_empty() else 0)

func _collect(folder:String):
	for filename in DirAccess.get_files_at(folder):
		if filename.get_extension()=="gdshader":files.append(folder.path_join(filename))
	for sub in DirAccess.get_directories_at(folder):
		if sub.begins_with(".") or sub in ["build","artifacts","node_modules","exports"]:continue
		_collect(folder.path_join(sub))
