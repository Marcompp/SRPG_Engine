extends "res://tests/test_base.gd"
## Map sprites (MapSprites, tools/map_sprite_exporter.gd, data/map_sprites.cfg): the
## data, the exported sprites against the art, recoloring, animation, units drawing
## them, and the colors they're painted with (units', mounts' and weapons').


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
			if sheet == "steeds":
				check(Mounts.SPECIES.has(sprite) or Mounts.FAMILIES.has(sprite), "steeds: %s is a mount species or family" % sprite)
				check(not Classes.DATA.has(sprite) or Classes.is_creature(sprite), "steeds: %s isn't also a class" % sprite)
				continue
			var parts := sprite.split("/")
			check(Classes.DATA.has(parts[0]), "%s: %s is a class" % [sheet, parts[0]])
			if parts.size() > 1:
				check(Mounts.SPECIES.has(parts[1]), "%s: %s is a mount species" % [sheet, parts[1]])
	for variant: String in MapSprites.VARIANTS:
		for layer: String in MapSprites.VARIANTS[variant].get("hide", []):
			check(MapSprites.LAYERS.has(layer) or layer == MapSprites.SHADOW_LAYER, "[variants] %s hides %s, a layer" % [variant, layer])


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
				var steps := MapSpriteExporter.tag_frames(strips, cell, tag)
				var drawn := steps.any(func(f: int) -> bool: return not MapSpriteExporter.same_frame(strips, cell, f, tag.from))
				if not drawn and MapSpriteExporter.is_blank(strips, cell, tag.from):
					check(anim.is_empty(), "%s: %s is empty, so it's left out" % [sprite, tag.name])
					continue
				check(not anim.is_empty(), "%s: has %s" % [sprite, tag.name])
				if anim.is_empty():
					continue
				check_eq(anim.has("frames"), drawn, "%s: %s is drawn or not, as in the art" % [sprite, tag.name])
				var pairs := []  # [frame on the sheet, frame in the exported files]
				if drawn:
					check_eq(Array(anim.durations), Array(ase.durations.slice(tag.from, tag.to + 1)), "%s: %s's durations" % [sprite, tag.name])
					for i in anim.frames.size():
						pairs.append([steps[i], anim.frames[i]])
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


func test_map_sprite_heads() -> void:
	# A head's frames: the first moved up or down, or the export fails.
	var eye_l := Color(MapSprites.ROLES.eye_l["keys"][0])
	var eye_r := Color(MapSprites.ROLES.eye_r["keys"][0])
	var skin := Color(MapSprites.ROLES.skin["keys"][0])
	var strip := Image.create_empty(24, 8, false, Image.FORMAT_RGBA8)
	for frame in 3:
		var dy: int = [0, 1, -2][frame]
		strip.fill_rect(Rect2i(frame * 8 + 2, 3 + dy, 4, 3), skin)
		strip.set_pixel(frame * 8 + 2, 4 + dy, eye_l)
	check_eq(MapSpriteExporter.head_shifts(strip, 8, [0, 1, 2]), {"dy": [0, 1, -2]}, "frames moved up and down pass, with how far")
	check_eq(MapSpriteExporter.head_shifts(strip, 8, [1, 0]), {"dy": [0, -1]}, "shifts count from the first frame asked for")
	var changed := strip.duplicate()
	changed.set_pixel(8 + 5, 4, eye_l)
	check(MapSpriteExporter.head_shifts(changed, 8, [0, 1, 2]).has("error"), "a frame that changes the head fails")
	var sideways := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
	sideways.blit_rect(strip, Rect2i(0, 0, 8, 8), Vector2i.ZERO)
	sideways.blit_rect(strip, Rect2i(0, 0, 8, 8), Vector2i(9, 0))
	check(MapSpriteExporter.head_shifts(sideways, 8, [0, 1]).has("error"), "a head moved sideways fails")
	var gone := strip.duplicate()
	gone.fill_rect(Rect2i(16, 0, 8, 8), Color(0, 0, 0, 0))
	check(MapSpriteExporter.head_shifts(gone, 8, [0, 2]).has("error"), "a frame without the head fails")

	# Its neck: below its eyes (the right one's top pixel, or the left's moved over), or a guess.
	var head := strip.get_region(Rect2i(0, 0, 8, 8))
	check_eq(MapSpriteExporter.neck_point(head), {"neck": Vector2i(2 + MapSpriteExporter.EYE_GAP, 4) + MapSpriteExporter.NECK_FROM_EYES}, "the left eye alone places the right")
	head.set_pixel(5, 3, eye_r)
	check_eq(MapSpriteExporter.neck_point(head), {"neck": Vector2i(5, 3) + MapSpriteExporter.NECK_FROM_EYES}, "the neck is below the right eye")
	var helmet := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	helmet.fill_rect(Rect2i(1, 1, 5, 6), skin)  # columns 1-5, rows 1-6
	check_eq(MapSpriteExporter.neck_point(helmet), {"neck": Vector2i(3, 7), "guessed": true}, "no eyes: guessed under the middle of its bottom")

	# The export: every sprite with a head has its neck and a shift per exported frame.
	for name: String in MapSprites.SPRITES:
		var sprite: Dictionary = MapSprites.SPRITES[name]
		if not sprite.layers.has(MapSpriteExporter.HEAD_LAYER):
			check(not sprite.has("head"), name + ": no head, no head data")
			continue
		check(sprite.has("head") and sprite.head.neck is Vector2i, name + ": its head's neck is exported")
		if not sprite.has("head"):
			continue
		var image := Image.new()
		image.load_png_from_buffer(FileAccess.get_file_as_bytes(MapSprites.DIR + sprite.layers[MapSpriteExporter.HEAD_LAYER]))
		check_eq(sprite.head.dy.size(), image.get_width() / sprite.cell, name + ": a shift per exported frame")
		check_eq(sprite.head.dy[0], 0, name + ": shifts count from the first frame")


func test_map_sprite_legs_ground() -> void:
	# A legs version stands where the plain legs do: the body goes down by how far its
	# bottom row is above theirs, on the first frame both are drawn.
	var skin := Color(MapSprites.ROLES.skin["keys"][0])
	var plain := Image.create_empty(24, 8, false, Image.FORMAT_RGBA8)
	var tail := Image.create_empty(24, 8, false, Image.FORMAT_RGBA8)
	plain.fill_rect(Rect2i(2, 4, 3, 3), skin)  # frame 1: rows 4-6
	plain.fill_rect(Rect2i(10, 4, 3, 3), skin)
	tail.fill_rect(Rect2i(9, 3, 4, 3), skin)  # frame 2 only: rows 3-5
	check_eq(MapSpriteExporter.ground_drop(plain, tail, 8, [0, 1, 2]), 1, "a row short: 1 px down, from the first frame both have")
	check_eq(MapSpriteExporter.ground_drop(plain, plain, 8, [0, 1]), 0, "the same ground: no drop")
	check_eq(MapSpriteExporter.ground_drop(plain, tail, 8, [0, 2]), 0, "never drawn together: no drop")
	var tall := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	tall.fill_rect(Rect2i(2, 4, 3, 4), skin)  # rows 4-7
	check_eq(MapSpriteExporter.ground_drop(plain, tall, 8, [0]), -1, "taller legs lift the body")
	var head := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	head.fill_rect(Rect2i(2, 0, 3, 2), skin)
	var strips := {"Legs": plain.get_region(Rect2i(0, 0, 8, 8)), "Legs@naga": tall, "Head": head}
	check(MapSpriteExporter.clipped(strips, "Legs@naga", 8, [0], -1).contains("Head"), "lifting the head out of the cell fails")
	check(MapSpriteExporter.clipped(strips, "Legs@naga", 8, [0], 1).contains("Legs@naga"), "pushing the legs out the bottom fails")
	strips.erase("Legs@naga")
	strips["Legs@naga"] = tail.get_region(Rect2i(8, 0, 8, 8))
	check_eq(MapSpriteExporter.clipped(strips, "Legs@naga", 8, [0], 1), "", "room to move: fine")

	# The export: each grounded version as its art says (or [legs] ground gives).
	var given: Dictionary = GameData.section("map_sprites", "legs").get("ground", {})
	for name: String in MapSprites.SPRITES:
		var sprite: Dictionary = MapSprites.SPRITES[name]
		for layer: String in sprite.layers:
			if MapSprites.base_layer(layer) != MapSprites.LEGS_LAYER or layer == MapSprites.LEGS_LAYER:
				continue
			var expected: int = given.get(name, {}).get(layer, 0)
			if not given.get(name, {}).has(layer) and sprite.layers.has(MapSprites.LEGS_LAYER):
				var legs := MapSprites._image(sprite.layers[MapSprites.LEGS_LAYER])
				expected = MapSpriteExporter.ground_drop(legs, MapSprites._image(sprite.layers[layer]), sprite.cell,
					range(legs.get_width() / sprite.cell))
			check_eq(sprite.get("ground", {}).get(layer, 0), expected, "%s: %s's ground" % [name, layer])

	# Drawn: the body moves by it, the shadow stays put; other variants keep it.
	var images := {"test legs": plain.get_region(Rect2i(0, 0, 8, 8)), "test tail": tail.get_region(Rect2i(8, 0, 8, 8)),
		"test torso": Image.create_empty(8, 8, false, Image.FORMAT_RGBA8), "test shadow": Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)}
	images["test torso"].fill_rect(Rect2i(3, 1, 2, 3), skin)  # rows 1-3, over the legs
	images["test shadow"].fill_rect(Rect2i(1, 7, 6, 1), Color(MapSprites.ROLES.shadow["keys"][0]))
	for file: String in images:
		MapSprites._images[file] = images[file]
	MapSprites.SPRITES["Test grounded"] = {"cell": 8, "tile": Vector2i.ZERO, "animations": {"idle": {"pose": 0}},
		"layers": {"Legs": "test legs", "Legs@naga": "test tail", "Torso": "test torso", MapSprites.SHADOW_LAYER: "test shadow"},
		"ground": {"Legs@naga": 1}}
	check_eq(MapSprites.ground_drop("Test grounded", []), 0, "plain legs: no drop")
	check_eq(MapSprites.ground_drop("Test grounded", ["naga"]), 1, "naga legs: its drop")
	check_eq(MapSprites.ground_drop("Test grounded", ["female", "naga"]), 1, "with other variants too")
	var plan := MapSprites._flown("Test grounded", {"frames": [0, 0], "durations": [100, 100]}, {"variants": ["naga"]}, "idle")
	check_eq(plan.lift, [1, 1], "every step lifted by it")
	var standing := MapSprites.frames("Test grounded", {"variants": ["naga"]}, "idle", true)
	var on_feet := MapSprites.frames("Test grounded", {}, "idle", true)
	var body: Image = standing.body.get_image().get_region(Rect2i(0, 0, 8, 8))
	var feet: Image = on_feet.body.get_image().get_region(Rect2i(0, 0, 8, 8))
	check_eq(body.get_used_rect().end.y, feet.get_used_rect().end.y, "the tail ends where the feet do")
	check_eq(body.get_used_rect().position.y, feet.get_used_rect().position.y + 1, "the torso a row lower")
	check_eq(standing.shadow.get_image().get_data(), on_feet.shadow.get_image().get_data(), "the shadow stays put")
	MapSprites.reload()  # drops the fake sprite and its images
	for name: String in MapSprites.SPRITES:
		for layer: String in MapSprites.SPRITES[name].get("ground", {}):
			var variants := Array(MapSprites.layer_variants(layer))
			check_eq(MapSprites._flown(name, MapSprites._plan(name, "idle", false), {"variants": variants}, "idle").lift[0],
				int(MapSprites.SPRITES[name].ground[layer]), "%s: %s lifts the body by its ground" % [name, layer])


func test_map_sprites_wear_other_heads() -> void:
	# A look's "head" puts that sprite's head on another, its neck on the other's neck,
	# bobbing with it, in drawn animations and data ones.
	var body := "Footman"
	var worn := "Axeman"
	for name in [body, worn]:
		check(MapSprites.SPRITES[name].has("head") and not MapSprites.SPRITES[name].head.get("guessed", false), name + " shows its eyes (the test needs it)")
		check(not GameData.section("map_sprites", "heads").get("neck", {}).has(name), name + "'s neck isn't set by hand (the test needs it)")
	check_eq(MapSprites.worn_head(body, {"head": worn}), worn, "it wears the other's head")
	check_eq(MapSprites.worn_head(body, {}), "", "no head set: its own")
	check_eq(MapSprites.worn_head(body, {"head": body}), "", "its own head: its own")
	check_eq(MapSprites.worn_head(body, {"head": "Nobody"}), "", "an unknown sprite's head: its own")
	check_eq(MapSprites.worn_head("Horse", {"head": worn}), "", "a sprite without a head keeps none")
	var own := MapSprites.compose(body, {"head": body})
	check(own.get_data() == MapSprites.compose(body, {}).get_data(), "wearing its own head changes nothing")
	# Neither neck is set by hand, so each is NECK_FROM_EYES below its right eye.
	var eye_point: Vector2i = MapSprites.SPRITES[body].head.neck - MapSpriteExporter.NECK_FROM_EYES
	var worn_eye := MapSprites._image(MapSprites.SPRITES[worn].layers.Head).get_pixelv(MapSprites.SPRITES[worn].head.neck - MapSpriteExporter.NECK_FROM_EYES)
	check(MapSprites.key(worn_eye)[0] == "eye_r", "the worn head's eye point is its right eye")
	var cell: int = MapSprites.SPRITES[body].cell
	for anim: String in ["idle", "selected"]:
		for data in [false, true]:
			var image := MapSprites.compose(body, {"head": worn}, anim, data)
			var dy := MapSprites.head_dy(body, anim, data)
			check_eq(dy.size(), image.get_width() / cell, "%s%s: a head shift per step" % [anim, " (data)" if data else ""])
			for step in dy.size():
				var at := eye_point + Vector2i(step * cell, dy[step])
				check_eq(image.get_pixelv(at), worn_eye, "%s%s, step %d: the worn head's eye is on the body's" % [anim, " (data)" if data else "", step])
	check(MapSprites.compose(body, {"head": worn}).get_data() != own.get_data(), "another head looks different")


func test_units_keep_their_heads() -> void:
	check_eq(MapSprites.head_piece_problems(), [] as Array[String], "[heads] portrait names exported heads and portrait parts")
	check(not MapSprites.HEAD_PIECES.is_empty(), "some heads have portrait pieces (the test needs one)")
	var stats := {"class": "Archer", "items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}
	var hats: Array = MapSprites.HEAD_PIECES.Archer.hat
	# A rolled portrait (a generic's) wears its first class's head, and that head's hat.
	for i in 10:
		var g := Unit.create("G", Unit.Team.ENEMY, Vector2i.ZERO, stats.merged({"generic": true}))
		check_eq(g.head, "Archer", "a generic wears its first class's head")
		check(hats.has(g.portrait.parts.get("hat", "")), "its portrait wears that head's hat: %s" % g.portrait.parts)
		check_eq(MapSprites.look_for(g).get("head"), "Archer", "its look names its head")
		g.set_class("Footman")
		check_eq(g.head, "Archer", "it keeps its head in another class")
		check_eq(MapSprites.worn_head(MapSprites.sprite_of(g), MapSprites.look_for(g)), "Archer", "and the Footman sprite wears it")
		g.free()
	# A roster rider starts in its mounted class: that class's head, and its hat.
	for i in 10:
		var rider := Unit.create("R", Unit.Team.ENEMY, Vector2i.ZERO, stats.merged({"class": "Footman", "generic": true,
			"mount": {"species": "Rouncey"}}, true))
		check_eq(rider.unit_class, "Jouster", "it rides as a Jouster (the test needs it)")
		check_eq(rider.head, "Jouster", "a generic rider wears its mounted class's head")
		check(MapSprites.head_pieces("Jouster").hat.has(rider.portrait.parts.get("hat", "")), "and its hat: %s" % rider.portrait.parts)
		rider.free()
	check_eq(MapSprites.head_pieces("Jouster/Camel"), MapSprites.head_pieces("Jouster"), "a Class/Species sprite: its class's pieces")
	# A headband head: its portrait wears the headband, and no hat over it.
	for i in 10:
		var sword := Unit.create("W", Unit.Team.ENEMY, Vector2i.ZERO, stats.merged({"class": "Swordsman", "generic": true}, true))
		check(MapSprites.head_pieces("Swordsman").headband.has(sword.portrait.parts.get("headband", "")) \
			and sword.portrait.parts.get("hat", "") == "", "a Swordsman wears its headband, no hat: %s" % sword.portrait.parts)
		sword.free()
	check_eq(MapSprites.starting_head({"parts": {"headband": "plain"}}, "Archer"), "Swordsman", "a headband picks its head")
	check_eq(MapSprites.starting_head({"parts": {"hat": "kettle", "headband": "plain"}}, "Footman"), "Archer", "a hat beats a headband")
	# A given portrait picks the head from its hat (the first head listing it), else its class's.
	var helm := {"parts": {"hat": "plain_helm"}}
	check_eq(MapSprites.starting_head(helm, "Archer"), "Footman", "a plain helm is the Footman's head (listed first)")
	check_eq(MapSprites.starting_head({"parts": {"hat": ""}}, "Archer"), "Archer", "no hat with a head: its class's")
	# The head whose pieces all match wins, then the one matching more of them.
	check_eq(MapSprites.starting_head({"parts": {"hat": "plumed_hat", "headband": "domino_lens"}}, "Archer"), "Phantom",
		"a plumed hat and a mask: the Phantom's head, though the Marksman lists the hat first")
	check_eq(MapSprites.starting_head({"parts": {"hat": "plumed_hat"}}, "Archer"), "Marksman",
		"a plumed hat alone: the Marksman's (the Phantom's mask is missing)")
	check_eq(MapSprites.starting_head({"parts": {"hat": "plumed_hat", "headband": "domino"}}, "Archer"), "Marksman",
		"a mask the Phantom doesn't list: the Marksman's")
	check_eq(MapSprites.starting_head({"parts": {"headband": "masquerade_lens"}}, "Archer"), "Phantom",
		"only a partial match: still that head")
	check_eq(MapSprites.starting_head(null, "Archer"), "Archer", "a rolled portrait: its class's")
	var named := Unit.create("N", Unit.Team.PLAYER, Vector2i.ZERO, stats.merged({"portrait": helm}))
	check_eq(named.head, "Footman", "a named unit's head follows its portrait's hat")
	named.free()
	var set := Unit.create("S", Unit.Team.PLAYER, Vector2i.ZERO, stats.merged({"head": "Mage"}))
	check_eq(set.head, "Mage", "roster \"head\" sets it")
	check(MapSprites.HEAD_PIECES.Mage.hat.has(set.portrait.parts.get("hat", "")), "and its rolled portrait wears that head's hat")
	# Saves keep it; older ones pick it once, and renamed classes follow.
	var saved := SaveGame.unit_to_dict(set)
	check_eq(saved.get("head"), "Mage", "saved")
	var loaded := SaveGame.unit_from_dict(saved)
	check_eq(loaded.head, "Mage", "loaded")
	loaded.free()
	saved.erase("head")
	saved.portrait = helm
	loaded = SaveGame.unit_from_dict(saved)
	check_eq(loaded.head, "Footman", "a save from before heads: its portrait's")
	loaded.free()
	saved.head = "Gendarme"
	loaded = SaveGame.unit_from_dict(saved)
	check_eq(loaded.head, "Chevalier", "a renamed class's head takes its new name")
	loaded.free()
	set.free()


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
			if key.ends_with("_durations") and BattleMap.MOVE_TYPES.has(key.trim_suffix("_durations")):
				var move := key.trim_suffix("_durations")
				var sum := func(ms: Array) -> int: return ms.reduce(func(a: int, d: int) -> int: return a + d, 0)
				check_eq(data[key].size(), data.get(move, []).size(), "[%s] %s: an offset per hover step" % [anim, move])
				check_eq(sum.call(data[key]), sum.call(data.durations), "[%s] %s: the loop's length" % [anim, key])
				continue
			if BattleMap.MOVE_TYPES.has(key):
				if not data.has(key + "_durations"):
					check_eq(data[key].size(), steps, "[%s] %s: an offset per step" % [anim, key])
				continue
			check(MapSprites.LAYERS.has(key), "[%s] %s is a layer" % [anim, key])
			check_eq(data[key].size(), steps, "[%s] %s: an offset per step" % [anim, key])
	# A sprite that hasn't drawn an animation plays its data version on the pose.
	var still := ""
	var anim := ""
	for name: String in MapSprites.SPRITES:
		for a: String in MapSprites.SPRITES[name].animations:
			if still == "" and MapSprites.SPRITES[name].animations[a].has("pose") and MapSprites.ANIMATIONS.has(a):
				still = name
				anim = a
	check(still != "", "some sprite hasn't drawn an animation")
	if still == "":
		return
	var data: Dictionary = MapSprites.ANIMATIONS[anim]
	var steps: int = data.durations.size()
	var s := MapSprites.frames(still, {"faction": "blue"}, anim)
	check_eq(Array(s.durations), Array(data.durations), "the data version's timing")
	check_eq(s.body.get_width(), s.cell * steps, "a frame per step")
	# A layer that moves at some step: its pose shifts by that step's offset there.
	var layer := ""
	for l in MapSprites.LAYERS:
		if layer == "" and data.has(l) and MapSprites.SPRITES[still].layers.has(l) and data[l][0] == 0 \
				and data[l].any(func(o): return o != 0):
			layer = l
	var moved: int = data[layer].find(data[layer].filter(func(o): return o != 0)[0])
	var shift: int = data[layer][moved]
	var pose: int = MapSprites.SPRITES[still].animations[anim].pose
	var poses := []
	poses.resize(steps)
	poses.fill(pose)
	var frames := MapSprites._layer_frames(MapSprites.SPRITES[still].layers[layer], s.cell, poses, data[layer])
	var rest := frames.get_region(Rect2i(0, 0, s.cell, s.cell)).get_used_rect()
	var shifted := frames.get_region(Rect2i(moved * s.cell, 0, s.cell, s.cell)).get_used_rect()
	check_eq(shifted.position, rest.position + Vector2i(0, shift), "%s %s moves %d at step %d" % [anim, layer, shift, moved])
	var other := MapSprites._layer_frames(MapSprites.SPRITES[still].layers[layer], s.cell, [pose], [-shift])
	check_eq(other.get_used_rect().position, rest.position - Vector2i(0, shift), "offsets move both ways")
	var idle: Dictionary = MapSprites.ANIMATIONS.idle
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
	check(not MapSprites.mirror(idle, "idle", Unit.Team.PLAYER, -1) and MapSprites.mirror(idle, "idle", Unit.Team.ENEMY, 1),
		"a unit that last turned the other way stands facing that way")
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
	var file := _sheet_with_sprites()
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
	# The pose: each layer's in the tag's first frame, or the idle's first where that
	# layer is empty there.
	var idle_from: int = MapSpriteExporter.animation_tags(before).filter(func(t): return t.name == "idle")[0].from
	for name: String in sheet.sprites:
		var at: Array = sheet.sprites[name]
		var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
		for i in after.layers.size():
			var layer: Dictionary = after.layers[i]
			var now := MapSpriteExporter.cut(layer, area, after.frame_count)
			var was := MapSpriteExporter.cut(before.layers[i], area, before.frame_count)
			if name != sprite or layer.name.begins_with("_"):
				check(now.get_data() == was.get_data(), "%s: %s untouched" % [name, layer.name])
				continue
			var outside := true
			for f in after.frame_count:
				if f < tag.from or f > tag.to:
					outside = outside and now.get_region(Rect2i(f * cell, 0, cell, cell)).get_data() == was.get_region(Rect2i(f * cell, 0, cell, cell)).get_data()
			check(outside, "%s: %s outside the tag untouched" % [sprite, layer.name])
			var source: int = tag.from
			if was.get_region(Rect2i(tag.from * cell, 0, cell, cell)).is_invisible():
				source = idle_from
			var pose := was.get_region(Rect2i(source * cell, 0, cell, cell))
			var offsets: Array = data.get(MapSprites.base_layer(layer.name), [])
			for step in tag.to - tag.from + 1:
				var down: int = offsets[step] if step < offsets.size() else 0
				var expected := Image.create_empty(cell, cell, false, Image.FORMAT_RGBA8)
				expected.blit_rect(pose, Rect2i(0, maxi(-down, 0), cell, cell - absi(down)), Vector2i(0, maxi(down, 0)))
				check(now.get_region(Rect2i((tag.from + step) * cell, 0, cell, cell)).get_data() == expected.get_data(),
					"%s: %s, step %d is the data version" % [sprite, layer.name, step])
	check(MapSpriteBaker.bake(path, "Nobody", anim, dir + "backups").has("error"), "a sprite not on the sheet is refused")
	check(MapSpriteBaker.bake(path, sprite, "walk_right", dir + "backups").has("error"), "an animation without a tag is refused")


func test_map_sprite_offsets_per_sprite() -> void:
	# A sprite's own offsets play over its animation's, layer by layer.
	check_eq(MapSprites.offset_problems(MapSprites.SPRITES.keys()), [] as Array[String], "[sprite_offsets] names sprites, layers and steps")
	var sprite := "Footman"
	var idle: Dictionary = MapSprites.ANIMATIONS.idle
	var layer := "Torso"
	var steps: int = idle.durations.size()
	var own := []
	own.resize(steps)
	own.fill(0)
	own[1] = 2
	var was: Variant = MapSprites.SPRITE_OFFSETS.get(sprite, {}).get("idle", {}).get(layer)
	var look := {"faction": "blue"}
	var before := MapSprites.compose(sprite, look, "idle", true)
	MapSprites.set_offsets(sprite, "idle", layer, own)
	check_eq(MapSprites.data_offsets(sprite, "idle")[layer], own, "the sprite's own offsets")
	check_eq(MapSprites.data_offsets(sprite, "idle").get("Head"), idle.get("Head"), "other layers keep the animation's")
	check_eq(MapSprites.data_offsets("Mage", "idle").get(layer), idle.get(layer), "other sprites keep the animation's")
	check(MapSprites.compose(sprite, look, "idle", true).get_data() != before.get_data(), "and play")
	MapSprites.set_offsets(sprite, "idle", layer, was)
	check(MapSprites.compose(sprite, look, "idle", true).get_data() == before.get_data(), "back on the animation's")
	MapSprites.SPRITE_OFFSETS["Nobody"] = {"idle": {"Torso": own}}
	MapSprites.SPRITE_OFFSETS["Footman/x"] = {"walk_right": {}, "idle": {"Tail": own, "Head": [0]}}
	var problems := MapSprites.offset_problems(MapSprites.SPRITES.keys())
	MapSprites.SPRITE_OFFSETS.erase("Nobody")
	MapSprites.SPRITE_OFFSETS.erase("Footman/x")
	check_eq(problems.size(), 5, "unknown sprites, stand-in animations, unknown layers, wrong step counts: %s" % [problems])
	# A layer in focus: on top, the others faint.
	var focused := MapSprites.compose(sprite, look.merged({"focus": "Head"}), "idle")
	var plain := MapSprites.compose(sprite, look, "idle")
	check_eq(focused.get_used_rect(), plain.get_used_rect(), "focus keeps every layer")
	check(focused.get_data() != plain.get_data(), "...faint")


func test_map_sprite_baker_layers() -> void:
	# On a copy: a bake of one layer, with the sprite's own offsets; clearing; undoing.
	var dir := "user://test_map_sprite_bake_layers/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := _sheet_with_sprites()
	var path := dir + file
	DirAccess.copy_absolute(ProjectSettings.globalize_path(MapSpriteExporter.ART_DIR + file), ProjectSettings.globalize_path(path))
	var sheet: Dictionary = MapSprites.SHEETS[file.get_basename()]
	var sprite: String = sheet.sprites.keys()[0]
	var cell: int = sheet.cell
	var at: Array = sheet.sprites[sprite]
	var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
	var anim := "selected"
	var steps: int = MapSprites.ANIMATIONS[anim].durations.size()
	check(not MapSpriteBaker.bake(path, sprite, anim, dir + "backups").has("error"), "bakes the whole sprite")
	var whole := AseFile.open(path)
	var tag: Dictionary = MapSpriteExporter.animation_tags(whole).filter(func(t): return t.name == anim)[0]
	# The layer to bake alone: one the sprite draws, moved 3 down at the last step.
	var layer := ""
	for l: Dictionary in whole.layers:
		if layer == "" and MapSprites.LAYERS.has(l.name) and not MapSpriteExporter.cut(l, area, whole.frame_count).get_region(
				Rect2i(tag.from * cell, 0, cell, cell)).is_invisible():
			layer = l.name
	var own := []
	own.resize(steps)
	own.fill(0)
	own[steps - 1] = 3
	var was: Variant = MapSprites.SPRITE_OFFSETS.get(sprite, {}).get(anim, {}).get(layer)
	MapSprites.set_offsets(sprite, anim, layer, own)
	var result := MapSpriteBaker.bake(path, sprite, anim, dir + "backups", [layer])
	MapSprites.set_offsets(sprite, anim, layer, was)
	check(not result.has("error"), "bakes one layer: %s" % result.get("error", ""))
	var after := AseFile.open(path)
	check_eq(Array(after.durations), Array(whole.durations), "a layer's bake keeps the tag's timing")
	for i in after.layers.size():
		var now := MapSpriteExporter.cut(after.layers[i], area, after.frame_count)
		var then := MapSpriteExporter.cut(whole.layers[i], area, whole.frame_count)
		if after.layers[i].group or MapSprites.base_layer(after.layers[i].name) != layer:
			check(now.get_data() == then.get_data(), "%s: %s untouched" % [sprite, after.layers[i].name])
			continue
		var pose := then.get_region(Rect2i(tag.from * cell, 0, cell, cell))
		var expected := Image.create_empty(cell, cell, false, Image.FORMAT_RGBA8)
		expected.blit_rect(pose, Rect2i(0, 0, cell, cell - 3), Vector2i(0, 3))
		check(now.get_region(Rect2i(tag.to * cell, 0, cell, cell)).get_data() == expected.get_data(),
			"%s: %s, the last step is the sprite's own offset" % [sprite, after.layers[i].name])
	# Clearing: the sprite's cell under the tag is empty, other sprites' untouched.
	var md5_before := FileAccess.get_md5(path)
	var cleared := MapSpriteBaker.clear(path, sprite, anim, dir + "backups")
	check(not cleared.has("error"), "clears: %s" % cleared.get("error", ""))
	var empty := AseFile.open(path)
	for i in empty.layers.size():
		if empty.layers[i].group or empty.layers[i].name.begins_with("_"):
			continue
		var strip := MapSpriteExporter.cut(empty.layers[i], area, empty.frame_count)
		var kept := MapSpriteExporter.cut(after.layers[i], area, after.frame_count)
		for f in range(tag.from, tag.to + 1):
			check(strip.get_region(Rect2i(f * cell, 0, cell, cell)).is_invisible(), "%s: %s cleared at %d" % [sprite, empty.layers[i].name, f])
		check(strip.get_region(Rect2i(0, 0, cell * tag.from, cell)).get_data() == kept.get_region(Rect2i(0, 0, cell * tag.from, cell)).get_data(),
			"%s: %s before the tag kept" % [sprite, empty.layers[i].name])
	for name: String in sheet.sprites:
		if name == sprite:
			continue
		var other := Rect2i(Vector2i(sheet.sprites[name][0], sheet.sprites[name][1]) * cell, Vector2i(cell, cell))
		for i in empty.layers.size():
			check(MapSpriteExporter.cut(empty.layers[i], other, empty.frame_count).get_data() == MapSpriteExporter.cut(after.layers[i],
				other, after.frame_count).get_data(), "%s: %s untouched by the clear" % [name, empty.layers[i].name])
	check(MapSpriteBaker.bake(path, sprite, anim, dir + "backups", [layer]).has("error"),
		"a layer's bake under an empty tag is refused (the others would go missing)")
	# Undoing: only while the sheet is as the write left it.
	var written := FileAccess.get_md5(path)
	check(MapSpriteBaker.restore(path, cleared.backup, "not it").has("error"), "a sheet changed since isn't undone")
	check_eq(MapSpriteBaker.restore(path, cleared.backup, written), {}, "undoes")
	check_eq(FileAccess.get_md5(path), md5_before, "...back as it was")


func test_map_sprite_variants() -> void:
	# Sheet layer names: a layer, or a layer and a variant.
	check_eq(MapSprites.layer_error("Arms"), "", "a layer")
	check_eq(MapSprites.layer_error("Arms@unarmed"), "", "a layer's variant")
	check(MapSprites.layer_error("Arms@nope") != "", "an unknown variant is refused")
	check(MapSprites.layer_error("Hat@unarmed") != "", "a variant of an unknown layer is refused")
	check_eq(MapSprites.base_layer("Arms@unarmed"), "Arms", "a variant layer's base")
	check_eq(MapSprites.layer_error("Torso@male"), "", "a gendered layer")
	check_eq(MapSprites.layer_error("Arms@female@unarmed"), "", "a layer for two variants")
	check_eq(MapSprites.layer_variants("Arms@female@unarmed"), PackedStringArray(["female", "unarmed"]), "...both of them")
	check(MapSprites.layer_error("Arms@unarmed@unarmed") != "", "a variant twice is refused")
	check(MapSprites.layer_error("Arms@female@nope") != "", "...and an unknown one after a known one")
	# On a test sprite with an unarmed version of its arms (the head's file, so it shows).
	var fake: Dictionary = MapSprites.SPRITES.Footman.duplicate(true)
	check(fake.layers.has("Weapon") and fake.layers.has("Arms"), "the Footman has a weapon and arms")
	var plain := fake.duplicate(true)
	plain.layers.erase("Weapon")
	var swapped := plain.duplicate(true)
	swapped.layers.Arms = fake.layers.Head
	fake.layers["Arms@unarmed"] = fake.layers.Head
	MapSprites.SPRITES["Test sprite"] = fake
	MapSprites.SPRITES["Test plain"] = plain
	MapSprites.SPRITES["Test swapped"] = swapped
	var look := {"faction": "blue"}
	var unarmed := {"faction": "blue", "variants": ["unarmed"]}
	var armed := MapSprites.compose("Test sprite", look).get_data()
	var bare := MapSprites.compose("Test sprite", unarmed).get_data()
	var expected := MapSprites.compose("Test swapped", look).get_data()
	var no_swap := MapSprites.compose("Test plain", look).get_data()
	fake.layers.erase("Arms@unarmed")
	var kept := MapSprites.compose("Test sprite", unarmed).get_data()
	for name in ["Test sprite", "Test plain", "Test swapped"]:
		MapSprites.SPRITES.erase(name)
	check(armed != bare, "unarmed looks different")
	check(bare == expected, "unarmed: no weapon, and the unarmed arms instead of the arms")
	check(kept == no_swap, "without unarmed arms: no weapon, the arms kept")
	# Which version of a layer a sprite draws: the one naming the most variants that are
	# all on, the earliest in [variants] on a tie, else the layer itself.
	var layers := {"Torso": "torso", "Torso@male": "torso male", "Arms": "arms", "Arms@unarmed": "arms unarmed",
		"Arms@female": "arms female", "Arms@female@unarmed": "arms female unarmed", "Weapon": "weapon"}
	MapSprites.SPRITES["Test sprite"] = {"layers": layers}
	var cases := [
		[[], "Torso", "torso"], [["male"], "Torso", "torso male"], [["female"], "Torso", "torso"],
		[["unarmed", "male"], "Arms", "arms unarmed"], [["female"], "Arms", "arms female"],
		[["unarmed", "female"], "Arms", "arms female unarmed"], [["unarmed"], "Weapon", ""],
		[["male"], "Weapon", "weapon"]]
	for c in cases:
		check_eq(MapSprites.layer_file("Test sprite", c[1], c[0]), c[2], "%s in %s" % [c[1], c[0]])
	layers.erase("Arms@female@unarmed")
	var tie := MapSprites.layer_file("Test sprite", "Arms", ["unarmed", "female"])
	check_eq(tie, "arms unarmed" if MapSprites.VARIANTS.keys().find("unarmed") < MapSprites.VARIANTS.keys().find("female")
		else "arms female", "a tie goes to the earliest in [variants]")
	# A tier 2 sprite: a weapon per type, no plain one.
	MapSprites.SPRITES["Test sprite"] = {"layers": {"Arms": "arms", "Arms@bow": "arms bow", "Weapon@sword": "sword",
		"Weapon@bow": "bow"}}
	check_eq(MapSprites.layer_file("Test sprite", "Weapon", ["sword", "male"]), "sword", "the weapon of its type")
	check_eq(MapSprites.layer_file("Test sprite", "Arms", ["bow"]), "arms bow", "...and the arms that hold it")
	check_eq(MapSprites.layer_file("Test sprite", "Weapon", ["axe"]), "", "a type it hasn't drawn: no weapon")
	MapSprites.SPRITES.erase("Test sprite")
	# Units are unarmed with no equipped weapon, else in its type's variant, and in their
	# gender's variant.
	var stats := {"class": "Footman", "items": ["Cheap Spear"], "gender": "female", "hp": 20, "str": 5, "dex": 5,
		"agi": 5, "lck": 5, "def": 5}
	var u := Unit.create("Spear", Unit.Team.ENEMY, Vector2i.ZERO, stats)
	check_eq(MapSprites.look_for(u).get("variants", []), ["spear", "female"], "armed: its weapon's type and its gender")
	u.items.clear()
	check_eq(MapSprites.look_for(u).get("variants", []), ["unarmed", "female"], "no weapon: unarmed too, in [variants] order")
	u.gender = "none"
	check_eq(MapSprites.look_for(u).get("variants", []), ["unarmed"], "genderless: no gender variant")
	u.free()
	# The Unarmed Parade map shows every class unarmed, on each side (mounted ones by
	# riding into them): the players male (but the Pegasus riders), the enemies female.
	var level := Levels.get_level("unarmed_parade")
	for side in ["players", "enemies"]:
		var seen := {}
		for data: Dictionary in level[side]:
			var unit := Unit.create(data.name, Unit.Team.PLAYER, data.cell, data)
			check(MapSprites.look_for(unit).get("variants", []).has("unarmed"), "%s %s: unarmed" % [side, data.name])
			var pegasus := not unit.mount.is_empty() and Mounts.family(unit.mount.species) == "Pegasus"
			var gender := "female" if side == "enemies" or pegasus else "male"
			check_eq(unit.gender, gender, "%s %s: its gender" % [side, data.name])
			check_eq(unit.unit_class, data.name, "%s %s: named for its class" % [side, data.name])
			seen[unit.unit_class] = true
			unit.free()
		check_eq(Classes.DATA.keys().filter(func(c): return not seen.has(c)), [], "%s: every class" % side)


func test_ase_sheet_round_trip() -> void:
	# Opening a sheet for editing and saving it unchanged keeps every pixel, tag,
	# duration and palette entry.
	var dir := "user://test_ase_sheet/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var src: String = MapSpriteExporter.ART_DIR + _sheet_with_sprites()
	var sheet := AseSheet.open(src)
	check_eq(sheet.error, "", "opens")
	check_eq(sheet.save(dir + "copy.ase"), OK, "saves")
	var a := AseFile.open(src)
	var b := AseFile.open(dir + "copy.ase")
	check_eq(b.error, "", "the copy reads")
	check_eq([b.tags, Array(b.durations), b.layers.size()], [a.tags, Array(a.durations), a.layers.size()], "tags, durations and layers kept")
	var full := Rect2i(Vector2i.ZERO, a.size)
	for i in a.layers.size():
		check(MapSpriteExporter.cut(a.layers[i], full, a.frame_count).get_data() == MapSpriteExporter.cut(b.layers[i], full, b.frame_count).get_data(),
			"%s: same pixels" % a.layers[i].name)
	var again := AseSheet.open(dir + "copy.ase")
	check(again.colors == sheet.colors and again.names == sheet.names, "same palette and names")


func test_ramp_merger() -> void:
	var roles := MapSprites.ROLES
	var used := RampMerger.usage([MapSpriteExporter.ART_DIR + _sheet_with_sprites()])
	var last: int = roles.faction1["keys"].size() - 1
	while last > 2 and used.get(String(roles.faction1["keys"][last]), 0) == 0:
		last -= 1  # the lightest shade the sheet uses, so merging it shows
	check_eq(RampMerger.resolve({"faction1": {last: last - 1, last - 1: last - 2}}), {"faction1": {last: last - 2, last - 1: last - 2}},
		"chains merge into the last shade")
	check(RampMerger.resolve({"faction1": {1: 2, 2: 1}}).has("error"), "cycles are refused")
	check(RampMerger.resolve({"faction1": {99: 1}}).has("error"), "shades the role doesn't have are refused")
	var merged := RampMerger.merged_roles({"leather": {0: 1}})
	check_eq(merged.leather["keys"], roles.leather["keys"].slice(1), "a merged shade leaves the keys")
	check_eq(merged.skin["keys"], roles.skin["keys"], "other roles keep theirs")
	# The preview paints a merged shade as the one it goes into.
	var paint := MapSprites.paint_table({"faction": "red"}, {"faction1": {last: last - 1}})
	check_eq(paint[Color(roles.faction1["keys"][last]).to_rgba32()], Color(MapSprites.RAMPS.faction1.red[last - 1]), "previewed in the side's ramp")
	# Applied, on copies of the sheets and data.
	var dir := "user://test_ramp_merger/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := _sheet_with_sprites()
	var sheet := dir + file
	for pair in [[MapSpriteExporter.ART_DIR + file, sheet], [RampMerger.ROLES_FILE, dir + "map_sprites.cfg"],
			[RampMerger.RAMPS_FILE, dir + "map_sprite_ramps.cfg"]]:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(pair[0]), ProjectSettings.globalize_path(pair[1]))
	var keys: Array = roles.faction1["keys"]
	var before := RampMerger.usage([sheet])
	var colors_before := AseSheet.open(sheet).colors.size()
	var result := RampMerger.apply({"faction1": {last: last - 1}}, [sheet], dir + "map_sprites.cfg", dir + "map_sprite_ramps.cfg", dir + "backups")
	check(not result.has("error"), "applies: %s" % result.get("error", ""))
	check_eq(result.get("backups", []).size(), 3, "backs up the sheet and both data files")
	var after := RampMerger.usage([sheet])
	check(before.get(keys[last], 0) > 0, "the merged shade is used (or the test proves little)")
	check_eq(after.get(keys[last - 1], 0), before.get(keys[last - 1], 0) + before.get(keys[last], 0), "the merged shade's pixels join the other")
	check_eq(after.get(keys[last], 0), 0, "none of it is left")
	var edited := AseSheet.open(sheet)
	check_eq(edited.colors.size(), colors_before - 1, "its color leaves the palette")
	check(not Array(edited.names).has("faction1 %d" % (keys.size() - 1)), "the names follow the shorter ramp")
	var config := ConfigFile.new()
	config.load(dir + "map_sprites.cfg")
	check_eq(config.get_value("roles", "faction1")["keys"], _without(keys, last), "the role's keys lose it")
	var ramps := ConfigFile.new()
	ramps.load(dir + "map_sprite_ramps.cfg")
	for ramp: String in MapSprites.RAMPS.faction1:
		check_eq(ramps.get_value("faction1", ramp), _without(MapSprites.RAMPS.faction1[ramp], last), "%s ramp loses it" % ramp)
	check_eq(ramps.get_value("faction2", "red"), MapSprites.RAMPS.faction2.red, "other roles' ramps are kept")
	check(FileAccess.get_file_as_string(dir + "map_sprites.cfg").contains("; What a pixel can be"), "comments are kept")
	# Adding a lightest shade, on fresh copies.
	for pair in [[MapSpriteExporter.ART_DIR + file, sheet], [RampMerger.ROLES_FILE, dir + "map_sprites.cfg"],
			[RampMerger.RAMPS_FILE, dir + "map_sprite_ramps.cfg"]]:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(pair[0]), ProjectSettings.globalize_path(pair[1]))
	var colors := AseSheet.open(sheet).colors.size()
	var trim_ramps := {}
	for ramp: String in MapSprites.RAMPS.trim:
		trim_ramps[ramp] = "0b0c0d"
	check(RampMerger.add_shades({"trim": {"key": "0a0b0c"}}, [sheet], dir + "map_sprites.cfg", dir + "map_sprite_ramps.cfg",
		dir + "backups").has("error"), "a role with ramps needs a color for each")
	check(RampMerger.add_shades({"skin": {"key": roles.hair["keys"][0]}}, [sheet], dir + "map_sprites.cfg", dir + "map_sprite_ramps.cfg",
		dir + "backups").has("error"), "a key can't be another role's")
	result = RampMerger.add_shades({"trim": {"key": "0a0b0c", "ramps": trim_ramps}}, [sheet], dir + "map_sprites.cfg",
		dir + "map_sprite_ramps.cfg", dir + "backups")
	check(not result.has("error"), "adds: %s" % result.get("error", ""))
	edited = AseSheet.open(sheet)
	check_eq(edited.colors.size(), colors + 1, "the key joins the palette")
	check(Array(edited.names).has("trim %d" % roles.trim["keys"].size()), "named as the new shade")
	config.load(dir + "map_sprites.cfg")
	check_eq(config.get_value("roles", "trim")["keys"][-1], "0a0b0c", "the role gets the key")
	ramps.load(dir + "map_sprite_ramps.cfg")
	check_eq(ramps.get_value("trim", "red")[-1], "0b0c0d", "each ramp gets its color")


func test_ramp_painting() -> void:
	# A small draft in free colors: a layer with a dark, a mid and a light color in a row,
	# then a gap and the same mid color again.
	var dir := "user://test_ramp_painting/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + f))
	var palette := PackedColorArray([Color(0, 0, 0, 0), Color("301010"), Color("a04040"), Color("f0c0c0")])
	var draft := AseSheet.create(Vector2i(6, 1), palette, PackedStringArray(["", "", "", ""]), ["Torso"])
	var pixels := draft.blank()
	pixels.encode_u8(0, 1)
	pixels.encode_u8(1, 2)
	pixels.encode_u8(2, 3)
	pixels.encode_u8(4, 2)
	draft.cels[0] = {0: {"pixels": pixels, "opacity": 255, "z": 0, "link": -1}}
	check_eq(draft.save(dir + "draft.ase"), OK, "a draft can be written")
	var p := RampPainting.open(dir + "draft.ase")
	check_eq(p.error, "", "opens")
	var template: String = MapSpriteExporter.ART_DIR + _sheet_with_sprites()
	check(p.write_keyed(dir + "draft_keyed.ase", template).contains("aren't painted"), "an unpainted draft isn't written")
	var cloth := p.role_names.find("cloth")
	p.fill([0], Vector2i(1, 0), cloth, true)
	check_eq([p.role_at(0, Vector2i(1, 0)), p.role_at(0, Vector2i(4, 0))], [cloth, -1], "fill paints the touching pixels of that color only")
	p.fill([0], Vector2i(1, 0), cloth, false)
	check_eq(p.role_at(0, Vector2i(4, 0)), cloth, "...the color fill reaches every one")
	p.brush([0], Vector2i(1, 0), cloth, 1)
	check_eq(p.sources(cloth).keys(), ["301010", "a04040", "f0c0c0"], "a role's draft colors, darkest first")
	var keys: Array = MapSprites.ROLES.cloth["keys"]
	var mapping := p.mapping(cloth)
	check(mapping["301010"] <= mapping["a04040"] and mapping["a04040"] <= mapping["f0c0c0"], "brightness keeps the order")
	p.settings["cloth"] = {"mode": "fit"}
	mapping = p.mapping(cloth)
	check_eq([mapping["301010"], mapping["f0c0c0"]], [0, keys.size() - 1], "fit stretches the colors over the ramp")
	check(mapping["301010"] < mapping["a04040"] and mapping["a04040"] < mapping["f0c0c0"], "...keeping them apart")
	p.settings["cloth"] = {"mode": "spread"}
	mapping = p.mapping(cloth)
	check_eq([mapping["301010"], mapping["f0c0c0"]], [0, keys.size() - 1], "spread reaches both ends of the ramp")
	p.settings["cloth"].overrides = {"a04040": 2}
	check_eq(p.mapping(cloth)["a04040"], 2, "a color can be sent to any shade")
	p.save_roles()
	var again := RampPainting.open(dir + "draft.ase")
	check(again.painted == p.painted and again.mapping(cloth) == p.mapping(cloth), "the painting is saved beside the draft")
	check_eq(p.write_keyed(dir + "draft_keyed.ase", template), "", "a painted draft is written")
	var out := AseFile.open(dir + "draft_keyed.ase")
	check_eq(out.error, "", "the keyed draft reads")
	var image: Image = out.layers[0].cels[0].image
	check_eq(MapSpriteExporter.check_pixels(image), [] as Array[String], "every pixel is a key color")
	var cel_x: int = out.layers[0].cels[0].pos.x
	check_eq(image.get_pixel(1 - cel_x, 0), Color(keys[2]), "in the shade it maps to")
	check(AseSheet.open(dir + "draft_keyed.ase").colors == AseSheet.open(template).colors, "in the sheets' palette")


func test_map_sprite_animation() -> void:
	var d := [100, 200, 100]
	check_eq([MapSprites.frame_at(d, 0), MapSprites.frame_at(d, 99), MapSprites.frame_at(d, 100),
		MapSprites.frame_at(d, 299), MapSprites.frame_at(d, 300), MapSprites.frame_at(d, 400)], [0, 0, 1, 1, 2, 0],
		"frames last their durations, then loop")
	check_eq(MapSprites.sprite_name("Jouster"), "Jouster", "a class's sprite")
	check_eq(MapSprites.sprite_name("Jouster", "Horse"), "Jouster", "a mounted class rides its family's species")
	check_eq(MapSprites.sprite_name("Flier", "Pegasus"), "Flier", "each family has its own classes")
	check_eq(MapSprites.sprite_name("Wraith"), "", "no sprite: the token")


func test_units_draw_their_sprites() -> void:
	await _fresh_battle()
	var stats := {"items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}
	var u := Unit.create("Spear", Unit.Team.ENEMY, Vector2i(1, 1), stats.merged({"class": "Footman"}))
	b.units_root.add_child(u)
	await process_frame
	await process_frame
	check(not u._sprite.is_empty(), "a Footman has a sprite")
	check_eq(MapSprites.look_for(u).faction, "red", "painted in its side's colors")
	check_eq(u._sprite_for, "Footman|%s|idle" % var_to_str(MapSprites.look_for(u)), "made for its look")
	u.team = Unit.Team.PLAYER
	await process_frame
	check_eq(u._sprite_for, "Footman|%s|idle" % var_to_str(MapSprites.look_for(u)), "repainted when it changes sides")
	check_eq(MapSprites.look_for(u).faction, "blue", "in its new side's colors")
	var w := Unit.create("Ghost", Unit.Team.ENEMY, Vector2i(2, 1), stats.merged({"class": "Wraith"}))
	b.units_root.add_child(w)
	await process_frame
	check(w._sprite.is_empty(), "a class without one keeps the token")
	check(MapSprites.mirrored(Unit.Team.PLAYER) and not MapSprites.mirrored(Unit.Team.ENEMY),
		"the player's units face right, the art's left")


func test_units_animate() -> void:
	await _fresh_battle()
	var stats := {"items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}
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


## `list` without its item at `index`.
func test_map_sprite_seams() -> void:
	# On a copy: filling a sprite's seams changes no pose at rest in any of its variants,
	# only fills empty pixels in drawn frames, leaves the other sprites alone, and leaves
	# nothing to do the second time.
	var dir := "user://test_map_sprite_seams/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := _sheet_with_sprites()
	var path := dir + file
	DirAccess.copy_absolute(ProjectSettings.globalize_path(MapSpriteExporter.ART_DIR + file), ProjectSettings.globalize_path(path))
	var info: Dictionary = MapSprites.SHEETS[file.get_basename()]
	var cell: int = info.cell
	var tags := MapSpriteExporter.animation_tags(AseFile.open(path))
	var before := AseSheet.open(path)
	var sprite: String = info.sprites.keys()[0]
	var result := MapSpriteSeams.fill(path, [sprite], dir + "backups")
	check(not result.has("error"), "fills: %s" % result.get("error", ""))
	check(result.pixels == 0 or FileAccess.file_exists(result.get("backup", "")), "backs the sheet up first")
	var after := AseSheet.open(path)
	check_eq(after.error, "", "the filled sheet reads")
	for name: String in info.sprites:
		var at: Array = info.sprites[name]
		var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
		var own := MapSpriteSeams._layers_in(before, area)
		if own.is_empty():
			continue
		var box := Rect2i(Vector2i.ZERO, area.size)
		for stack: Array in MapSpriteSeams._stacks(before, own):
			for plan: Dictionary in MapSpriteSeams._plans(before, area, own, tags):
				for step in plan.frames.size():
					var frame: int = plan.frames[step]
					var was := _seam_colors(before, area, box, stack, frame)
					var now := _seam_colors(after, area, box, stack, frame)
					if name != sprite or plan.data or step == 0:
						check(was == now, "%s, %s step %d: unchanged at rest" % [name, plan.anim, step])
					else:
						var only_empty := true
						for i in was.size():
							only_empty = only_empty and (was[i] == now[i] or was[i] == -1)
						check(only_empty, "%s, %s step %d: only empty pixels filled" % [name, plan.anim, step])
	var again := MapSpriteSeams.fill(path, [sprite], dir + "backups")
	check_eq(again.get("pixels"), 0, "nothing left to fill the second time")
	check_eq(again.get("left"), result.get("left"), "the same holes left")
	check(MapSpriteSeams.fill(path, ["Nobody"], dir + "backups").has("error"), "a sprite not on the sheet is refused")


## The palette index showing at each pixel of `area` in `frame` (-1: none), layers unmoved.
func _seam_colors(sheet: AseSheet, area: Rect2i, box: Rect2i, stack: Array, frame: int) -> Array:
	var owners := MapSpriteSeams._owners(sheet, area, box, stack, frame, {}, 0)
	var colors := []
	for i in owners.size():
		colors.append(-1 if owners[i] == -1 else MapSpriteSeams._pixel(sheet, area, owners[i], frame, Vector2i(i % area.size.x, i / area.size.x)))
	return colors


func test_map_sprite_seam_marks() -> void:
	# A layer moved off another opens a seam; a gap drawn into the art and moved along
	# with it doesn't count.
	var strip := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
	for y in range(1, 7):
		strip.set_pixel(3, y, Color.WHITE)  # rest: a column, no gaps
		strip.set_pixel(8 + 3, y, Color.WHITE)
		strip.set_pixel(5, y, Color.WHITE)  # rest: a column with a gap at y 4
		strip.set_pixel(8 + 5, y, Color.WHITE)
	strip.set_pixel(8 + 3, 3, Color.TRANSPARENT)  # opens in frame 1
	strip.set_pixel(5, 4, Color.TRANSPARENT)
	strip.set_pixel(8 + 5, 3, Color.TRANSPARENT)  # the gap, a pixel up
	check_eq(MapSpriteSeams.holes(strip, 8), {1: [Vector2i(3, 3)]}, "only the opened pixel is a seam")


func _without(list: Array, index: int) -> Array:
	var result := list.duplicate()
	result.remove_at(index)
	return result


## The first sheet in art/map_sprites/ that has sprites.
func _sheet_with_sprites() -> String:
	for file: String in MapSpriteExporter.sheet_files():
		if not MapSprites.SHEETS.get(file.get_basename(), {}).get("sprites", {}).is_empty():
			return file
	return MapSpriteExporter.sheet_files()[0]


func _colors(image: Image) -> Dictionary:
	var seen := {}
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a8 != 0:
				seen[c] = true
	return seen


# --- Colors ----------------------------------------------------------------------

## The roles each kind of color name paints: {pool key: [map sprite roles]}.
const _UNIT_ROLES := {"skin": ["skin"], "hair": ["hair"], "eye": ["eye_l", "eye_r"]}
const _MOUNT_ROLES := {"fur": ["fur"], "mane": ["mane"], "eye": ["steed_eye"]}
## The portrait families a unit's color names must have ramps in too.
const _PORTRAIT_FAMILIES := {"skin": "skin", "hair": "hair", "eye": "iris"}


func test_color_names_have_ramps() -> void:
	check_eq(MapSprites.RAMPS.eye_l.keys(), MapSprites.RAMPS.eye_r.keys(), "both eyes offer the same colors")
	for race: String in Races.DATA:
		var pools: Dictionary = Races.DATA[race].get("colors", {})
		for key: String in _UNIT_ROLES:
			check(not pools.get(key, []).is_empty(), "%s: a %s pool" % [race, key])
			var names: Array = pools.get(key, [])
			if key == "hair" and names == ["skin"]:
				names = pools.get("skin", [])
			for name: String in names:
				for role: String in _UNIT_ROLES[key]:
					check(MapSprites.RAMPS[role].has(name), "%s %s: %s has a map sprite %s ramp" % [race, key, name, role])
				check(Portraits.RAMPS[_PORTRAIT_FAMILIES[key]].has(name), "%s %s: %s has a portrait ramp" % [race, key, name])
		for key: String in pools:
			check(_UNIT_ROLES.has(key) or key == "wings", "%s: unknown color pool %s" % [race, key])
		var winged: bool = Races.DATA[race].get("skills", []).has("Winged")
		check(pools.has("wings") == winged, "%s: a wings pool if and only if it's Winged" % race)
		for name: String in pools.get("wings", []):
			check(MapSprites.RAMPS.wings.has(name), "%s wings: %s has a map sprite ramp" % [race, name])
	for species: String in Mounts.SPECIES:
		var pools: Dictionary = Mounts.SPECIES[species].get("colors", {})
		for key: String in _MOUNT_ROLES:
			check(not pools.get(key, []).is_empty(), "%s: a %s pool" % [species, key])
			for name: String in pools.get(key, []):
				check(MapSprites.RAMPS[_MOUNT_ROLES[key][0]].has(name), "%s %s: %s has a ramp" % [species, key, name])
	for weapon: String in Weapons.DATA:
		if Weapons.is_natural(Weapons.DATA[weapon]):
			continue  # drawn as part of the body
		var colors: Dictionary = Weapons.DATA[weapon].get("colors", {})
		for role in ["shaft", "edge"]:
			check(MapSprites.RAMPS[role].has(colors.get(role, "")), "%s: a %s color with a ramp" % [weapon, role])


func test_units_roll_their_colors() -> void:
	var pools: Dictionary = Races.DATA.Human.colors
	var odd := 0
	var runs := 2000
	for i in runs:
		var c := Races.roll_colors("Human")
		if not (pools.skin.has(c.skin) and pools.hair.has(c.hair) and pools.eye.has(c.eye_l) and pools.eye.has(c.eye_r)):
			check(false, "rolled from the race's pools: %s" % c)
			break
		if c.eye_l != c.eye_r:
			odd += 1
	check_eq(Races.roll_colors("Human").keys().size(), Races.COLOR_KEYS.size(), "every color")
	check(Races.COLOR_KEYS.all(func(k): return Races.roll_colors("Human").has(k)), "every color, by name")
	check_eq(Races.roll_colors("Human").wings, "", "no wings for a race without them")
	for i in 20:
		var fairy := Races.roll_colors("Fairy")
		if not Races.DATA.Fairy.colors.wings.has(fairy.wings):
			check(false, "a fairy's wings rolled from its race's pool: %s" % fairy)
			break
	check_eq(Races.roll_colors("Harpy", {"wings": "crimson"}).wings, "crimson", "hand-set wings")
	for i in 20:
		var stone := Races.roll_colors("Stoneborn")
		if stone.hair != stone.skin:
			check(false, "a Stoneborn's hair is carved from its skin's stone: %s" % stone)
			break
	# 5% of 2000 is 100 (a little less: an odd roll can't land on the same color);
	# this range fails by chance far less than once in a million runs.
	check(odd > 50 and odd < 160, "odd eyes about %d%% of the time (%d of %d)" % [Races.ODD_EYES_CHANCE * 100, odd, runs])
	var set := Races.roll_colors("Human", {"hair": "teal", "skin": "frost"})
	check(set.hair == "teal" and set.skin == "frost", "hand-set colors win, even off the race's pools")
	for i in 50:
		var both := Races.roll_colors("Human", {"eye": "red"})
		var left := Races.roll_colors("Human", {"eye_l": "gold"})
		if both.eye_l != "red" or both.eye_r != "red" or left.eye_r != "gold":
			check(false, "\"eye\" sets both eyes, and one eye set makes the other match")
			break
	var mixed := Races.roll_colors("Human", {"eye_l": "gold", "eye_r": "violet"})
	check(mixed.eye_l == "gold" and mixed.eye_r == "violet", "hand-set odd eyes")
	var stats := {"class": "Footman", "items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}
	var u := Unit.create("Lizal", Unit.Team.ENEMY, Vector2i.ZERO, stats.merged({"race": "Lizal", "colors": {"hair": "red"}}))
	check(u.colors.hair == "red" and Races.DATA.Lizal.colors.skin.has(u.colors.skin), "a roster unit: set and rolled")
	u.free()


func test_mounts_roll_their_colors() -> void:
	var m := Mounts.generate("Pegasus", 1)
	var pools: Dictionary = Mounts.SPECIES.Pegasus.colors
	check(pools.fur.has(m.colors.fur) and pools.mane.has(m.colors.mane) and pools.eye.has(m.colors.eye),
		"rolled from the species' pools")
	var set := Mounts.generate("Rouncey", 1, {"colors": {"fur": "red"}})
	check(set.colors.fur == "red" and Mounts.SPECIES.Rouncey.colors.mane.has(set.colors.mane), "hand-set and rolled")


func test_steeds_on_their_own() -> void:
	check_eq(MapSprites.steed_name("Rouncey"), "Horse", "a breed drawn as its family")
	check_eq(MapSprites.steed_name("Warg"), "Beast", "else its family's")
	check_eq(MapSprites.steed_name("Hippogryph"), "Gryphon", "a variant named apart from its family")
	var m := Mounts.generate("Rouncey", 1, {"colors": {"fur": "grey", "mane": "white", "eye": "black", "hoof": "tan"}})
	check_eq(MapSprites.steed_look(m, Unit.Team.PLAYER), {"faction": "blue", "fur": "grey", "mane": "white",
		"steed_eye": "black", "hoof": "tan"}, "its side's tack and its own colors")
	var colors := _colors(MapSprites.compose("Horse", MapSprites.steed_look(m, Unit.Team.PLAYER)))
	check(colors.has(Color(MapSprites.RAMPS.fur.grey[2])), "painted with them")
	check_eq(MapSprites.steed_look(Mounts.generate("Pegasus", 1), Unit.Team.PLAYER).get("move", ""), "flying",
		"a flying mount hovers in the Stable too")


func test_units_wear_their_colors() -> void:
	var stats := {"class": "Footman", "items": ["Cheap Spear", "Silver Spear"], "gender": "male", "hp": 20, "str": 5,
		"dex": 5, "agi": 5, "lck": 5, "def": 5,
		"colors": {"skin": "dark", "hair": "red", "eye_l": "green", "eye_r": "blue"},
		"mount": {"species": "Rouncey", "colors": {"fur": "grey", "mane": "white", "eye": "black", "hoof": "tan"}}}
	var u := Unit.create("Rider", Unit.Team.PLAYER, Vector2i.ZERO, stats)
	check_eq(MapSprites.look_for(u), {"faction": "blue", "skin": "dark", "hair": "red", "eye_l": "green",
		"eye_r": "blue", "fur": "grey", "mane": "white", "steed_eye": "black", "hoof": "tan", "shaft": "wood", "edge": "iron",
		"variants": ["spear", "male"], "head": "Jouster"}, "its look: its side, its colors, its mount's and its weapon's, its variants and its head")
	# Their own heads (the Jouster's plain helm would hide the hair).
	var bare := MapSprites.look_for(u)
	bare.erase("head")
	var rider := _colors(MapSprites.compose("Swordsman", bare))
	var steed := _colors(MapSprites.compose("Jouster", bare))
	check(rider.has(Color(MapSprites.RAMPS.hair.red[4])) and steed.has(Color(MapSprites.RAMPS.fur.grey[2])),
		"sprites are painted with them")
	check(not rider.has(Color(MapSprites.ROLES.hair["keys"][4])), "not the art's own hair")
	u.equip(1)
	check_eq(MapSprites.look_for(u).edge, "silver", "the equipped weapon's colors")
	u.items.clear()
	check(not MapSprites.look_for(u).has("edge"), "unarmed: the art's own")
	# Saves keep them; saves from before colors roll them once.
	var data := SaveGame.unit_to_dict(u)
	var back := SaveGame.unit_from_dict(data)
	check_eq(back.colors, u.colors, "saved")
	check_eq(back.mount.colors, u.mount.colors, "the mount's too")
	data.erase("colors")
	data.mount.erase("colors")
	var old := SaveGame.unit_from_dict(data)
	check(Races.DATA.Human.colors.hair.has(old.colors.hair) and Mounts.SPECIES.Rouncey.colors.fur.has(old.mount.colors.fur),
		"an old save rolls them")
	data.colors = {"skin": "dark", "hair": "red", "eye_l": "green", "eye_r": "blue"}
	var before_wings := SaveGame.unit_from_dict(data)
	check(before_wings.colors.skin == "dark" and before_wings.colors.get("wings") == "",
		"a save from before wings keeps its colors and gets the race's (none for a human)")
	for x in [u, back, old, before_wings]:
		x.free()


func test_winged_races_wear_their_wings() -> void:
	var stats := {"class": "Footman", "items": [], "gender": "female", "race": "Harpy", "hp": 20, "str": 5,
		"dex": 5, "agi": 5, "lck": 5, "def": 5, "colors": {"wings": "golden"}}
	var u := Unit.create("Valkyrie", Unit.Team.PLAYER, Vector2i.ZERO, stats)
	var look := MapSprites.look_for(u)
	check_eq(look.get("wings"), "golden", "its wings' color")
	check_eq(look.variants, ["unarmed", "female", "harpy"], "its race's variant (for Wings@harpy)")
	u.race = "Human"
	check(not MapSprites.look_for(u).variants.has("harpy"), "other races aren't in it")
	u.free()


func test_fliers_hover() -> void:
	# A flying look lifts its body over its shadow, on the hover's own clock if it has one.
	var idle: Dictionary = MapSprites.ANIMATIONS.idle
	check(idle.has("flying"), "the idle has a hover")
	var name := "Footman"
	var ground := MapSprites.frames(name, {"faction": "blue"}, "idle")
	var flying := MapSprites.frames(name, {"faction": "blue", "move": "flying"}, "idle")
	var sum := func(ms: Array) -> int: return ms.reduce(func(a: int, d: int) -> int: return a + d, 0)
	check_eq(sum.call(Array(flying.durations)), sum.call(Array(ground.durations)), "the same loop")
	check_eq(flying.body.get_width(), flying.cell * flying.durations.size(), "a frame per step")
	check_eq(flying.shadow.get_width(), flying.body.get_width(), "the shadow keeps step")
	var first: Rect2i = flying.body.get_image().get_region(Rect2i(0, 0, flying.cell, flying.cell)).get_used_rect()
	var still: Rect2i = ground.body.get_image().get_region(Rect2i(0, 0, ground.cell, ground.cell)).get_used_rect()
	check_eq(first.position.y - still.position.y, int(idle.flying[0]), "lifted by its first offset")
	check_eq(flying.shadow.get_image().get_region(Rect2i(0, 0, flying.cell, flying.cell)).get_used_rect(),
		ground.shadow.get_image().get_region(Rect2i(0, 0, ground.cell, ground.cell)).get_used_rect(), "the shadow stays put")


func test_spirits_hover_see_through() -> void:
	# A spirit hovers on its own clock and is see-through; its shadow stays as it is.
	check(MapSprites.ANIMATIONS.idle.has("spirit"), "the idle has a spirit hover")
	var alpha: float = MapSprites.MOVES.spirit.alpha
	check(alpha < 1.0, "spirits are see-through")
	var ground := MapSprites.frames("Footman", {"faction": "blue"}, "idle")
	var spirit := MapSprites.frames("Footman", {"faction": "blue", "move": "spirit"}, "idle")
	var cell: int = spirit.cell
	var body: Image = spirit.body.get_image().get_region(Rect2i(0, 0, cell, cell))
	var solid: Image = ground.body.get_image().get_region(Rect2i(0, 0, cell, cell))
	check_eq(body.get_used_rect().position.y - solid.get_used_rect().position.y, int(MapSprites.ANIMATIONS.idle.spirit[0]),
		"lifted by its first offset")
	var at := solid.get_used_rect().get_center()
	at = Vector2i(at.x, at.y + int(MapSprites.ANIMATIONS.idle.spirit[0]))
	check(absf(body.get_pixelv(at).a - alpha) < 0.01, "its body at [moves] alpha")
	check_eq(spirit.acted.get_image().get_pixelv(at).a, body.get_pixelv(at).a, "greyed too")
	check_eq(spirit.shadow.get_image().get_region(Rect2i(0, 0, cell, cell)).get_data(),
		ground.shadow.get_image().get_region(Rect2i(0, 0, cell, cell)).get_data(), "the shadow as it is")
	var u := Unit.create("Wisp", Unit.Team.ENEMY, Vector2i.ZERO, {"class": "Wraith", "hp": 20, "str": 5, "dex": 5,
		"agi": 5, "lck": 5, "def": 5})
	check_eq(MapSprites.look_for(u).get("move", ""), "spirit", "a spirit's look says so")
	u.free()
