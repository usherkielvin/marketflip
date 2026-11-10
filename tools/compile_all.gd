extends SceneTree
## Loads every project script so parse errors (including untyped declarations,
## which the project raises to errors) fail the check. Headless import alone
## does not compile scripts. Skips addons/ and .godot/.

const SKIPPED_DIRS: Array[String] = ["res://addons", "res://.godot"]


## Runs in _initialize, not _init: the autoloads are registered only once the
## main loop starts, and managers refer to each other by autoload name.
func _initialize() -> void:
	var scripts: Array[String] = []
	_collect("res://", scripts)
	var failed: int = 0
	for path: String in scripts:
		var script: Script = ResourceLoader.load(path, "Script") as Script
		if script == null or not script.can_instantiate():
			printerr("COMPILE FAILED: %s" % path)
			failed += 1
	print("compile_all: %d scripts, %d failed" % [scripts.size(), failed])
	quit(1 if failed > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	if SKIPPED_DIRS.has(dir_path.trim_suffix("/")):
		return
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == "gd":
			out.append(dir_path.path_join(file_name))
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub_dir), out)
