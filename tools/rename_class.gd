extends SceneTree
## Renames a class everywhere the data uses it (see tools/class_database.gd), the way
## the database editor's Rename does. Run from the project folder:
##   godot --headless --path . --script res://tools/rename_class.gd -- Raider Outrider
## Add --dry-run to only list the files it would change. Afterwards it lists where
## code, tests, docs and events still mention the old name (those aren't changed).


func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var dry_run := args.has("--dry-run")
	args.erase("--dry-run")
	if args.size() != 2:
		printerr("usage: -- <old class> <new class> [--dry-run]")
		quit(1)
		return
	var result := ClassDatabase.new().rename(args[0], args[1], dry_run)
	for e in result.errors:
		printerr(e)
	if not result.errors.is_empty():
		quit(1)
		return
	var files: Array = result.texts.keys().map(func(p: String) -> String: return p.trim_prefix("res://")) if dry_run else result.changed
	print(("Would change:" if dry_run else "Renamed %s to %s in:" % args) + "\n  " + "\n  ".join(files))
	for w in result.warnings:
		print("warning: " + w)
	if not result.mentions.is_empty():
		print("Still mentioning %s (not changed):\n  %s" % [args[0], "\n  ".join(result.mentions)])
	quit(0)
