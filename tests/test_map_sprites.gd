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
	# The export is up to date with art/map_sprites/ (export again if not): each tag drawn
	# or not as in the art, with its frames (or pose) and durations.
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
		var tags := MapSpriteExporter.animation_tags(ase)
		for tag in tags:
			check(MapSprites.ANIMATIONS.has(tag.name), "%s: tag %s is an animation" % [file, tag.name])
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
			var exported := {}
			for layer: String in strips:
				check_eq(MapSpriteExporter.check_pixels(strips[layer]), [] as Array[String], "%s: %s: only key colors" % [sprite, layer])
				var image := Image.new()
				if info.layers.has(layer):
					image.load_png_from_buffer(FileAccess.get_file_as_bytes(MapSprites.DIR + info.layers[layer]))
					image.convert(Image.FORMAT_RGBA8)
				exported[layer] = image
			for tag in tags:
				var anim: Dictionary = info.animations.get(tag.name, {})
				check(not anim.is_empty(), "%s: has %s" % [sprite, tag.name])
				if anim.is_empty():
					continue
				var drawn := strips.values().any(func(strip: Image) -> bool:
					return not MapSpriteExporter.is_still(strip, cell, tag.from, tag.to))
				check_eq(anim.has("frames"), drawn, "%s: %s is drawn or not, as in the art" % [sprite, tag.name])
				var pairs := []  # [frame on the sheet, frame in the exported files]
				if drawn:
					check_eq(Array(anim.durations), Array(ase.durations.slice(tag.from, tag.to + 1)), "%s: %s's durations" % [sprite, tag.name])
					for i in anim.frames.size():
						pairs.append([tag.from + i, anim.frames[i]])
				else:
					pairs.append([tag.from, anim.pose])
				for layer: String in strips:
					for pair in pairs:
						var art: Image = strips[layer].get_region(Rect2i(pair[0] * cell, 0, cell, cell))
						var image: Image = exported[layer]
						if image.is_empty():
							check(art.is_invisible(), "%s: %s: an unexported layer is empty" % [sprite, layer])
						else:
							check(art.get_data() == image.get_region(Rect2i(pair[1] * cell, 0, cell, cell)).get_data(),
								"%s: %s, %s frame %d: the exported pixels are the art's" % [sprite, layer, tag.name, pair[0]])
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


func test_map_sprite_animation_data() -> void:
	for anim in MapSprites.ANIMATION_LIST:
		var data: Dictionary = MapSprites.ANIMATIONS[anim]
		if data.has("mirror_of"):
			check(MapSprites.ANIMATIONS.has(data.mirror_of), "%s stands in with an animation" % anim)
			continue
		var steps: int = data.get("durations", []).size()
		check(steps > 0, "[%s] has steps" % anim)
		check(data.get("mirror", "") in ["", "side"], "[%s] mirror is side or nothing" % anim)
		for key: String in data:
			if key in ["durations", "mirror"]:
				continue
			check(MapSprites.LAYERS.has(key), "[%s] %s is a layer" % [anim, key])
			check_eq(data[key].size(), steps, "[%s] %s: an offset per step" % [anim, key])
	# A sprite that hasn't drawn an animation plays its data version on the pose.
	var still := ""
	for name: String in MapSprites.SPRITES:
		if MapSprites.SPRITES[name].animations.get("idle", {}).has("pose"):
			still = name
			break
	check(still != "", "some sprite hasn't drawn its idle")
	if still == "":
		return
	var idle: Dictionary = MapSprites.ANIMATIONS.idle
	var steps: int = idle.durations.size()
	var s := MapSprites.frames(still, {"faction": "blue"})
	check_eq(Array(s.durations), Array(idle.durations), "the data version's timing")
	check_eq(s.body.get_width(), s.cell * steps, "a frame per step")
	# A layer moved down a pixel at a step: its pose's lowest row ends a row lower.
	var layer := ""
	for l in MapSprites.LAYERS:
		if layer == "" and idle.has(l) and MapSprites.SPRITES[still].layers.has(l) and idle[l][0] == 0 and idle[l].has(1):
			layer = l
	var moved: int = idle[layer].find(1)
	var pose: int = MapSprites.SPRITES[still].animations.idle.pose
	var poses := []
	poses.resize(steps)
	poses.fill(pose)
	var frames := MapSprites._layer_frames(MapSprites.SPRITES[still].layers[layer], s.cell, poses, idle[layer])
	var rest := frames.get_region(Rect2i(0, 0, s.cell, s.cell)).get_used_rect()
	var down := frames.get_region(Rect2i(moved * s.cell, 0, s.cell, s.cell)).get_used_rect()
	check_eq(down.position, rest.position + Vector2i(0, 1), "%s moves down at step %d" % [layer, moved])
	var up := MapSprites._layer_frames(MapSprites.SPRITES[still].layers[layer], s.cell, [pose], [-1])
	check_eq(up.get_used_rect().position, rest.position - Vector2i(0, 1), "negative offsets move up")
	# A drawn idle can try the data version on its first frame.
	check(not MapSprites.uses_data("Footman", "idle"), "the Footman's idle is drawn")
	check_eq(Array(MapSprites.frames("Footman", {"faction": "blue"}, "idle", true).durations), Array(idle.durations), "data version of a drawn idle")


func test_map_sprite_stand_ins() -> void:
	# Walking right is walking left, mirrored, unless a sheet draws walk_right.
	var r := MapSprites.resolve("Footman", "walk_right")
	check_eq(r.data, "walk_side", "walk_right stands in with walk_side")
	check(r.flip, "...mirrored")
	var look := {"faction": "blue"}
	var idle := MapSprites.frames("Footman", look, "idle")
	check(MapSprites.mirror(idle, "idle", Unit.Team.PLAYER) and not MapSprites.mirror(idle, "idle", Unit.Team.ENEMY),
		"standing, the player's units face right, the art's left")
	var right := MapSprites.frames("Footman", look, "walk_right")
	check(MapSprites.mirror(right, "walk_right", Unit.Team.PLAYER) and MapSprites.mirror(right, "walk_right", Unit.Team.ENEMY),
		"anyone walking right faces right")
	var left := MapSprites.frames("Footman", look, "walk_side")
	check(not MapSprites.mirror(left, "walk_side", Unit.Team.PLAYER), "anyone walking left faces left")
	# A sheet without an animation's tag: the idle's first frame plays its data version.
	var fake: Dictionary = MapSprites.SPRITES.Footman.duplicate(true)
	fake.animations = {"idle": fake.animations.idle}
	MapSprites.SPRITES["Test sprite"] = fake
	var stand_in := MapSprites.resolve("Test sprite", "selected")
	MapSprites.SPRITES.erase("Test sprite")
	var first: int = fake.animations.idle.frames[0] if fake.animations.idle.has("frames") else fake.animations.idle.pose
	check_eq(stand_in.entry, {"pose": first}, "no selected tag: the idle's first frame")
	check_eq(stand_in.data, "selected", "...with selected's data version")
	check_eq([Unit.walk_toward(Vector2i.DOWN), Unit.walk_toward(Vector2i.UP), Unit.walk_toward(Vector2i.LEFT),
		Unit.walk_toward(Vector2i.RIGHT)], ["walk_down", "walk_up", "walk_side", "walk_right"], "walks by direction")


func test_map_sprite_baker() -> void:
	# On a copy: the sprite's cell in the animation's frames becomes its data version;
	# nothing else on the sheet changes.
	var dir := "user://test_map_sprite_bake/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file: String = MapSpriteExporter.sheet_files()[0]
	var path := dir + file
	DirAccess.copy_absolute(ProjectSettings.globalize_path(MapSpriteExporter.ART_DIR + file), ProjectSettings.globalize_path(path))
	var sheet: Dictionary = MapSprites.SHEETS[file.get_basename()]
	var sprite: String = sheet.sprites.keys()[0]
	var before := AseFile.open(path)
	var anim := "selected"
	var tag: Dictionary = MapSpriteExporter.animation_tags(before).filter(func(t): return t.name == anim)[0]
	var data: Dictionary = MapSprites.ANIMATIONS[anim]
	var result := MapSpriteBaker.bake(path, sprite, anim, dir + "backups")
	check(not result.has("error"), "bakes: %s" % result.get("error", ""))
	check(FileAccess.file_exists(result.get("backup", "")), "backs the sheet up first")
	var after := AseFile.open(path)
	check_eq(after.error, "", "the baked sheet reads")
	check_eq(after.tags, before.tags, "the tags are kept")
	var timing := Array(before.durations)
	for i in data.durations.size():
		timing[tag.from + i] = data.durations[i]
	check_eq(Array(after.durations), timing, "the tag takes the data's timing, the other frames keep theirs")
	var cell: int = sheet.cell
	for name: String in sheet.sprites:
		var at: Array = sheet.sprites[name]
		var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
		for i in after.layers.size():
			var layer: Dictionary = after.layers[i]
			var now := MapSpriteExporter.cut(layer, area, after.frame_count)
			var was := MapSpriteExporter.cut(before.layers[i], area, before.frame_count)
			if name != sprite:
				check(now.get_data() == was.get_data(), "%s: %s untouched" % [name, layer.name])
				continue
			var outside := true
			for f in after.frame_count:
				if f < tag.from or f > tag.to:
					outside = outside and now.get_region(Rect2i(f * cell, 0, cell, cell)).get_data() == was.get_region(Rect2i(f * cell, 0, cell, cell)).get_data()
			check(outside, "%s: %s outside the tag untouched" % [sprite, layer.name])
			var pose := was.get_region(Rect2i(tag.from * cell, 0, cell, cell))
			var offsets: Array = data.get(layer.name, [])
			for step in tag.to - tag.from + 1:
				var down: int = offsets[step] if step < offsets.size() else 0
				var expected := Image.create_empty(cell, cell, false, Image.FORMAT_RGBA8)
				expected.blit_rect(pose, Rect2i(0, maxi(-down, 0), cell, cell - absi(down)), Vector2i(0, maxi(down, 0)))
				check(now.get_region(Rect2i((tag.from + step) * cell, 0, cell, cell)).get_data() == expected.get_data(),
					"%s: %s, step %d is the data version" % [sprite, layer.name, step])
	check(MapSpriteBaker.bake(path, "Nobody", anim, dir + "backups").has("error"), "a sprite not on the sheet is refused")
	check(MapSpriteBaker.bake(path, sprite, "walk_right", dir + "backups").has("error"), "an animation without a tag is refused")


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
	check_eq(u._sprite_for, "Footman|%s|idle" % var_to_str({"faction": "red"}), "painted in its side's colors")
	u.team = Unit.Team.PLAYER
	await process_frame
	check_eq(u._sprite_for, "Footman|%s|idle" % var_to_str({"faction": "blue"}), "repainted when it changes sides")
	var w := Unit.create("Ghost", Unit.Team.ENEMY, Vector2i(2, 1), stats.merged({"class": "Wraith"}))
	b.units_root.add_child(w)
	await process_frame
	check(w._sprite.is_empty(), "a class without one keeps the token")
	check(MapSprites.mirrored(Unit.Team.PLAYER) and not MapSprites.mirrored(Unit.Team.ENEMY),
		"the player's units face right, the art's left")


func test_units_animate() -> void:
	await _fresh_battle()
	var stats := {"items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "mov": 5}
	var u := Unit.create("Spear", Unit.Team.PLAYER, Vector2i(0, 0), stats.merged({"class": "Footman"}))
	b.units_root.add_child(u)
	clear_board([u])
	u.set_cell(Vector2i(2, 2))
	await process_frame
	check_eq(u.animation(), "idle", "standing")
	# As in GBA Fire Emblem: the player's unit under the cursor plays "selected".
	b.cursor.cell = u.cell
	await process_frame
	await process_frame
	check(u.focused, "hovered by the cursor")
	check_eq(u.animation(), "selected", "...it plays selected")
	check(u._sprite_for.ends_with("|selected"), "...and draws it")
	u.has_acted = true
	check_eq(u.animation(), "idle", "not once it has acted")
	u.has_acted = false
	b.cursor.cell = Vector2i(5, 5)
	await process_frame
	check(not u.focused, "the cursor moved away")
	var foe := _spawn_enemy(Vector2i(6, 6))
	b.cursor.cell = foe.cell
	await process_frame
	check(not foe.focused, "enemies don't play selected")
	# Walking: the walk for each step's direction, then back to standing.
	u.moving = true
	u._walk = Unit.walk_toward(Vector2i.UP)
	check_eq(u.animation(), "walk_up", "walking up")
	u.moving = false
	u._walk = ""
	check_eq(u.animation(), "idle", "stopped")


func _colors(image: Image) -> Dictionary:
	var seen := {}
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a8 != 0:
				seen[c] = true
	return seen
