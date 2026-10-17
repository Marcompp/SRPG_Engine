extends "res://tests/test_base.gd"
## Map sprites (MapSprites, tools/map_sprite_exporter.gd, data/map_sprites.cfg): the
## data, the exported sprites against the art, recoloring, animation, and units
## drawing them.


func test_map_sprite_data() -> void:
	var seen := {}
	for role: String in MapSprites.ROLES:
		var r: Dictionary = MapSprites.ROLES[role]
		for k: String in r["keys"]:
			check(not seen.has(k), "%s: key %s is also %s's" % [role, k, seen.get(k)])
			seen[k] = role
	for role: String in MapSprites.RAMPS:
		check(MapSprites.ROLES.has(role), "ramps for %s, a role" % role)
		var keys: Array = MapSprites.ROLES.get(role, {}).get("keys", [])
		for ramp: String in MapSprites.RAMPS[role]:
			var colors: Array = MapSprites.RAMPS[role][ramp]
			check_eq(colors.size(), keys.size(), "%s/%s: a color per key" % [role, ramp])
			for c: String in colors:
				check(Color.html_is_valid(c), "%s/%s: %s is a color" % [role, ramp, c])
	# Every side has its faction colors.
	for role: String in MapSprites.ROLES:
		if MapSprites.ROLES[role].get("set_by", "") == "faction":
			for alias: String in Factions.ALIASES:
				check(MapSprites.RAMPS.get(role, {}).has(alias), "%s has a %s ramp" % [role, alias])
	for sheet: String in MapSprites.SHEETS:
		for sprite: String in MapSprites.SHEETS[sheet].sprites:
			var parts := sprite.split("/")
			check(Classes.DATA.has(parts[0]), "%s: %s is a class" % [sheet, parts[0]])
			if parts.size() > 1:
				check(Mounts.SPECIES.has(parts[1]), "%s: %s is a mount species" % [sheet, parts[1]])


func test_map_sprites_match_the_art() -> void:
	# The export is up to date with art/map_sprites/ (export again if not).
	var files := MapSpriteExporter.sheet_files()
	check(not files.is_empty(), "there's map sprite art")
	var expected := 0
	for file: String in files:
		var sheet: Dictionary = MapSprites.SHEETS.get(file.get_basename(), {})
		check(not sheet.is_empty(), file + " is in [sheets]")
		var ase := AseFile.open(MapSpriteExporter.ART_DIR + file)
		check_eq(ase.error, "", file + " reads")
		if sheet.is_empty() or not ase.error.is_empty():
			continue
		for sprite: String in sheet.sprites:
			expected += 1
			var info: Dictionary = MapSprites.SPRITES.get(sprite, {})
			check(not info.is_empty(), sprite + " is exported")
			if info.is_empty():
				continue
			var at: Array = sheet.sprites[sprite]
			var cell: int = sheet.cell
			var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
			var strips := {}
			for layer in ase.layers:
				if not layer.group and not layer.name.begins_with("_"):
					strips[layer.name] = MapSpriteExporter.cut(layer, area, ase.frame_count)
			var still := strips.values().all(func(strip: Image) -> bool: return MapSpriteExporter.is_still(strip, cell))
			check_eq(Array(info.durations), [] if still else Array(ase.durations),
				sprite + ": the art's frame durations (none for a single pose)")
			for layer in ase.layers:
				if not strips.has(layer.name):
					continue
				var strip: Image = strips[layer.name]
				if still:
					strip = strip.get_region(Rect2i(0, 0, cell, cell))
				if strip.is_invisible():
					check(not info.layers.has(layer.name), "%s: no empty %s layer" % [sprite, layer.name])
					continue
				check_eq(MapSpriteExporter.check_pixels(strip), [] as Array[String], "%s: %s: only key colors" % [sprite, layer.name])
				var exported := Image.new()
				exported.load_png_from_buffer(FileAccess.get_file_as_bytes(MapSprites.DIR + info.layers.get(layer.name, "")))
				exported.convert(Image.FORMAT_RGBA8)
				check(strip.get_data() == exported.get_data(), "%s: %s: the exported pixels are the art's" % [sprite, layer.name])
	check_eq(MapSprites.SPRITES.size(), expected, "nothing exported that the sheets don't have")


func test_map_sprite_exporter_checks() -> void:
	var image := Image.create_empty(3, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color("f7deb5"))  # skin key
	check_eq(MapSpriteExporter.check_pixels(image), [] as Array[String], "key colors pass")
	image.set_pixel(1, 0, Color("f7deb6"))  # one off
	image.set_pixel(2, 0, Color(Color("f7deb5"), 0.5))
	check_eq(MapSpriteExporter.check_pixels(image).size(), 2, "a near-miss color and a semi-transparent pixel fail")
	check_eq(MapSpriteExporter.folder("Cavalry/Pegasus"), "cavalry_pegasus", "folder names")


func test_map_sprite_recolor() -> void:
	var blue := _colors(MapSprites.compose("Footman", {"faction": "blue"}))
	var red := _colors(MapSprites.compose("Footman", {"faction": "red"}))
	var main_blue := Color(MapSprites.RAMPS.faction1.blue[4])
	var main_red := Color(MapSprites.RAMPS.faction1.red[4])
	check(blue.has(main_blue) and not blue.has(main_red), "blue is the art's own colors")
	check(red.has(main_red) and not red.has(main_blue), "red repaints the faction colors")
	var skin := Color(MapSprites.ROLES.skin["keys"][6])
	check(blue.has(skin) and red.has(skin), "skin isn't the faction's")
	var s := MapSprites.frames("Footman", {"faction": "red"})
	check(s.shadow != null, "the shadow is its own texture")
	check_eq(s.body.get_size(), Vector2(s.cell * s.durations.size(), s.cell), "frames side by side")


func test_map_sprite_idle() -> void:
	var idle: Dictionary = MapSprites.IDLE
	var steps: int = idle.durations.size()
	for layer: String in idle:
		check(layer == "durations" or MapSprites.LAYERS.has(layer), "[idle] %s is a layer" % layer)
		check_eq(idle[layer].size(), steps, "[idle] %s: an offset per step" % layer)
	var still := ""
	for name: String in MapSprites.SPRITES:
		if MapSprites.SPRITES[name].durations.is_empty():
			still = name
			break
	check(still != "", "some sprite is a single pose")
	if still == "":
		return
	var s := MapSprites.frames(still, {"faction": "blue"})
	check_eq(Array(s.durations), Array(idle.durations), "a single pose plays the data idle")
	check_eq(s.body.get_width(), s.cell * steps, "a frame per step")
	# A layer moved down a pixel at a step: its first frame's lowest row ends a row lower.
	var layer := ""
	for l in MapSprites.LAYERS:
		if layer == "" and idle.has(l) and MapSprites.SPRITES[still].layers.has(l) and idle[l][0] == 0 and idle[l].has(1):
			layer = l
	var moved: int = idle[layer].find(1)
	var frames := MapSprites._layer_frames(MapSprites.SPRITES[still].layers[layer], s.cell, steps, idle[layer], true)
	var rest := frames.get_region(Rect2i(0, 0, s.cell, s.cell)).get_used_rect()
	var down := frames.get_region(Rect2i(moved * s.cell, 0, s.cell, s.cell)).get_used_rect()
	check_eq(down.position, rest.position + Vector2i(0, 1), "%s moves down at step %d" % [layer, moved])
	var up := MapSprites._layer_frames(MapSprites.SPRITES[still].layers[layer], s.cell, 1, [-1], true)
	check_eq(up.get_used_rect().position, rest.position - Vector2i(0, 1), "negative offsets move up")
	# A drawn sprite can try the data idle on its first frame.
	check_eq(Array(MapSprites.frames("Footman", {"faction": "blue"}, true).durations), Array(idle.durations), "data idle on a drawn sprite")


func test_map_sprite_baker() -> void:
	# On a copy: the sprite's cell becomes its data idle, nothing else on the sheet changes.
	var dir := "user://test_map_sprite_bake/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file: String = MapSpriteExporter.sheet_files()[0]
	var path := dir + file
	DirAccess.copy_absolute(ProjectSettings.globalize_path(MapSpriteExporter.ART_DIR + file), ProjectSettings.globalize_path(path))
	var sheet: Dictionary = MapSprites.SHEETS[file.get_basename()]
	var sprite: String = sheet.sprites.keys()[0]
	var before := AseFile.open(path)
	var result := MapSpriteBaker.bake(path, sprite, dir + "backups")
	check(not result.has("error"), "bakes: %s" % result.get("error", ""))
	check(FileAccess.file_exists(result.get("backup", "")), "backs the sheet up first")
	var after := AseFile.open(path)
	check_eq(after.error, "", "the baked sheet reads")
	check_eq(Array(after.durations), Array(MapSprites.IDLE.durations), "the sheet takes the idle's timing")
	var cell: int = sheet.cell
	for name: String in sheet.sprites:
		var at: Array = sheet.sprites[name]
		var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
		for i in after.layers.size():
			var layer: Dictionary = after.layers[i]
			var now := MapSpriteExporter.cut(layer, area, after.frame_count)
			if name != sprite:
				check(now.get_data() == MapSpriteExporter.cut(before.layers[i], area, before.frame_count).get_data(),
					"%s: %s untouched" % [name, layer.name])
				continue
			var pose := MapSpriteExporter.cut(before.layers[i], area, 1)
			var offsets: Array = MapSprites.IDLE.get(layer.name, [])
			var expected := Image.create_empty(cell * after.frame_count, cell, false, Image.FORMAT_RGBA8)
			for f in after.frame_count:
				var down: int = offsets[f] if f < offsets.size() else 0
				expected.blit_rect(pose, Rect2i(0, maxi(-down, 0), cell, cell - absi(down)), Vector2i(f * cell, maxi(down, 0)))
			check(now.get_data() == expected.get_data(), "%s: %s is the data idle" % [sprite, layer.name])
	check(MapSpriteBaker.bake(path, "Nobody", dir + "backups").has("error"), "a sprite not on the sheet is refused")


func test_map_sprite_animation() -> void:
	var d := [100, 200, 100]
	check_eq([MapSprites.frame_at(d, 0), MapSprites.frame_at(d, 99), MapSprites.frame_at(d, 100),
		MapSprites.frame_at(d, 299), MapSprites.frame_at(d, 300), MapSprites.frame_at(d, 400)], [0, 0, 1, 1, 2, 0],
		"frames last their durations, then loop")
	check_eq(MapSprites.sprite_name("Cavalry"), "Cavalry", "a class's sprite")
	check_eq(MapSprites.sprite_name("Cavalry", "Horse"), "Cavalry", "a mounted class rides a horse by default")
	check_eq(MapSprites.sprite_name("Cavalry", "Pegasus"), "Cavalry/Pegasus", "...or its own species")
	check_eq(MapSprites.sprite_name("Cavalry", "Drake"), "", "no drake yet: the token")
	check_eq(MapSprites.sprite_name("Wraith"), "", "no sprite: the token")


func test_units_draw_their_sprites() -> void:
	await _fresh_battle()
	var stats := {"items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "mov": 5}
	var u := Unit.create("Spear", Unit.Team.ENEMY, Vector2i(1, 1), stats.merged({"class": "Footman"}))
	b.units_root.add_child(u)
	await process_frame
	await process_frame
	check(not u._sprite.is_empty(), "a Footman has a sprite")
	check_eq(u._sprite_for, "Footman|" + var_to_str({"faction": "red"}), "painted in its side's colors")
	u.team = Unit.Team.PLAYER
	await process_frame
	check_eq(u._sprite_for, "Footman|" + var_to_str({"faction": "blue"}), "repainted when it changes sides")
	var w := Unit.create("Ghost", Unit.Team.ENEMY, Vector2i(2, 1), stats.merged({"class": "Wraith"}))
	b.units_root.add_child(w)
	await process_frame
	check(w._sprite.is_empty(), "a class without one keeps the token")
	check(MapSprites.mirrored(Unit.Team.PLAYER) and not MapSprites.mirrored(Unit.Team.ENEMY),
		"the player's units face right, the art's left")


func _colors(image: Image) -> Dictionary:
	var seen := {}
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a8 != 0:
				seen[c] = true
	return seen
