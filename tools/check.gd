extends SceneTree
## Compiles every script with autoloads available:  godot --headless --path . --script tools/check.gd
func _process(_d: float) -> bool:
	var bad := 0
	for dir in ["res://scripts/", "res://tools/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd") and f != "check.gd":
				var s = load(dir + f)
				if s == null or not s.can_instantiate():
					bad += 1
					print("BROKEN: ", dir + f)
	print("check done, broken=", bad)
	quit(bad)
	return true
