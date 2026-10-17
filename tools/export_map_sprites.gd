extends SceneTree
## Exports the map sprites (see tools/map_sprite_exporter.gd). Run from the project folder:
##   godot --headless --path . --script res://tools/export_map_sprites.gd
## The map sprite viewer (tools/map_sprite_viewer.tscn) exports on its own whenever
## the art changes, and so does the game when run from the editor.


func _initialize() -> void:
	var errors := MapSpriteExporter.run()
	for e in errors:
		printerr(e)
	if errors.is_empty():
		print("Exported %d map sprites." % MapSprites.SPRITES.size())
	quit(0 if errors.is_empty() else 1)
