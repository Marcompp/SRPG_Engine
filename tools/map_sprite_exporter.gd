class_name MapSpriteExporter
extends RefCounted
## Exports map sprites from art/map_sprites/*.ase to map_sprites/ (design:
## docs/map_sprites.md). Each sheet's sprites are the cells data/map_sprites.cfg
## [sheets] names, and its animations its frame tags (a sheet without tags is all
## idle). For each sprite and each layer with pixels in its cell, a PNG of the frames it
## needs side by side, plus index.cfg with each sprite's cell size, tile position, layer
## files and animations: an animation drawn with frames of its own lists them and their
## durations; one whose frames are all the same pose (not drawn yet) gives that pose,
## which the game animates from its data/map_sprites.cfg section; one with nothing under it
## for that sprite is left out (the idle's first frame stands in, like a missing tag). An
## empty frame in a tag counts as its first frame (not drawn yet). Every pixel must be a
## key color, fully opaque. A "Layer@variant" layer (Arms@unarmed) is exported like any
## other, under its full name, for MapSprites to swap in. Layers and tags starting with "_" and group layers are
## skipped. A head (the Head layer and its variants) only moves up and down between
## frames, so any head can stand in for it: index.cfg gets where its neck is and how far
## each frame moves it (see head_shifts, neck_point). A legs version (Legs@naga) is drawn
## on the body as it stands; index.cfg gets how far the body goes down so it ends where
## the plain legs do (see ground_drop). Run by tools/export_map_sprites.gd, the map
## sprite viewer, or on startup from the editor when stale().

const ART_DIR := "res://art/map_sprites/"
const DATA_FILE := "res://data/map_sprites.cfg"
const HEAD_LAYER := MapSprites.HEAD_LAYER
const LEGS_LAYER := MapSprites.LEGS_LAYER
## Pixels from the left eye's column to the right eye's, on every head drawn so far.
const EYE_GAP := 3
## The neck from the right eye's top pixel: the row under the chin, below the middle of
## the face (so on 50 of the 53 heads that showed their eyes, 2026-11-03).
const NECK_FROM_EYES := Vector2i(-1, 4)


## Exports everything; returns the problems found (nothing is written if there are any).
static func run() -> Array[String]:
	MapSprites.reload()
	var errors: Array[String] = []
	var sprites := {}  # name -> {"sheet", "cell", "tile", "animations", "images": {layer: Image}}
	var necks_given: Dictionary = GameData.section("map_sprites", "heads").get("neck", {})
	var grounds_given: Dictionary = GameData.section("map_sprites", "legs").get("ground", {})
	var files := sheet_files()
	if files.is_empty():
		errors.append("no .ase files in " + ART_DIR)
	for file: String in files:
		var sheet_name := file.get_basename()
		var sheet: Dictionary = MapSprites.SHEETS.get(sheet_name, {})
		if sheet.is_empty():
			errors.append("%s: no \"%s\" in data/map_sprites.cfg [sheets]" % [file, sheet_name])
			continue
		var ase := AseFile.open(ART_DIR + file)
		if not ase.error.is_empty():
			errors.append("%s: %s" % [file, ase.error])
			continue
		var cell: int = sheet.cell
		var layers := []
		for layer in ase.layers:
			if layer.group or layer.name.begins_with("_"):
				continue
			var problem := MapSprites.layer_error(layer.name)
			if problem != "":
				errors.append("%s: %s" % [file, problem])
				continue
			layers.append(layer)
		var tags := animation_tags(ase)
		for tag in tags:
			if not MapSprites.ANIMATIONS.has(tag.name):
				errors.append("%s: tag \"%s\" isn't in data/map_sprites.cfg [animations] (start it with _ to skip it)" % [file, tag.name])
		for sprite: String in sheet.sprites:
			var at: Array = sheet.sprites[sprite]
			var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
			var where := "%s, %s (cell %d, %d)" % [file, sprite, at[0], at[1]]
			if not Rect2i(Vector2i.ZERO, ase.size).encloses(area):
				errors.append(where + ": outside the sheet")
				continue
			if sprites.has(sprite):
				errors.append("%s: also in %s" % [where, sprites[sprite].sheet])
				continue
			var strips := {}
			for layer in layers:
				var strip := cut(layer, area, ase.frame_count)
				if strip.is_invisible():
					continue
				errors.append_array(check_pixels(strip).map(func(e): return "%s, layer \"%s\": %s" % [where, layer.name, e]))
				strips[layer.name] = strip
			if strips.is_empty():
				errors.append(where + ": empty")
				continue
			# The frames each animation needs: all of a drawn one's, a still one's first.
			var needed: Array[int] = []
			var animations := {}
			for tag in tags:
				var steps := tag_frames(strips, cell, tag)
				var drawn := steps.any(func(f: int) -> bool: return not same_frame(strips, cell, f, tag.from))
				if not drawn and is_blank(strips, cell, tag.from):
					continue  # nothing under this tag yet: the idle's first frame stands in
				var frames: Array = steps if drawn else [tag.from]
				for f: int in frames:
					if not needed.has(f):
						needed.append(f)
				if drawn:
					animations[tag.name] = {"frames": frames.map(func(f): return needed.find(f)),
						"durations": range(tag.from, tag.to + 1).map(func(f): return ase.durations[f])}
				else:
					animations[tag.name] = {"pose": needed.find(tag.from)}
			var images := {}
			for layer: String in strips:
				var strip := Image.create_empty(cell * needed.size(), cell, false, Image.FORMAT_RGBA8)
				for i in needed.size():
					strip.blit_rect(strips[layer], Rect2i(needed[i] * cell, 0, cell, cell), Vector2i(i * cell, 0))
				if not strip.is_invisible():
					images[layer] = strip
			var head := {}
			for layer: String in strips:
				if MapSprites.base_layer(layer) != HEAD_LAYER:
					continue
				var shifts := head_shifts(strips[layer], cell, needed)
				if shifts.has("error"):
					errors.append("%s, layer \"%s\": %s" % [where, layer, shifts.error])
				elif layer == HEAD_LAYER:
					var first: Image = strips[layer].get_region(Rect2i(needed[0] * cell, 0, cell, cell))
					head = neck_point(first) if not necks_given.has(sprite) else {"neck": necks_given[sprite]}
					head["dy"] = shifts.dy
			var ground := {}
			var given: Dictionary = grounds_given.get(sprite, {}) if grounds_given.get(sprite) is Dictionary else {}
			for layer: String in strips:
				if MapSprites.base_layer(layer) != LEGS_LAYER or layer == LEGS_LAYER:
					continue
				var drop: int = given[layer] if given.get(layer) is int else \
					ground_drop(strips[LEGS_LAYER], strips[layer], cell, needed) if strips.has(LEGS_LAYER) else 0
				if drop == 0:
					continue
				var clip := clipped(strips, layer, cell, needed, drop)
				if clip != "":
					errors.append("%s, layer \"%s\": standing it on the ground moves the body %d px %s, %s" %
						[where, layer, absi(drop), "down" if drop > 0 else "up", clip])
				ground[layer] = drop
			sprites[sprite] = {"sheet": sheet_name, "cell": cell, "tile": Vector2i(sheet.tile[0], sheet.tile[1]),
				"animations": animations, "images": images, "head": head, "ground": ground}
	for sprite: String in necks_given:
		if sprites.get(sprite, {}).get("head", {}).is_empty():
			errors.append("data/map_sprites.cfg [heads] neck: %s has no %s layer" % [sprite, HEAD_LAYER])
	for sprite: String in grounds_given:
		var where := "data/map_sprites.cfg [legs] ground: " + sprite
		if not sprites.has(sprite):
			errors.append(where + ": no such sprite")
		elif not grounds_given[sprite] is Dictionary:
			errors.append(where + ": not {legs version: pixels down}")
		else:
			for layer: String in grounds_given[sprite]:
				if MapSprites.base_layer(layer) != LEGS_LAYER or layer == LEGS_LAYER or not sprites[sprite].images.has(layer):
					errors.append("%s: %s isn't one of its %s versions" % [where, layer, LEGS_LAYER])
				elif not grounds_given[sprite][layer] is int:
					errors.append("%s, %s: not a whole number of pixels" % [where, layer])
	errors.append_array(MapSprites.offset_problems(sprites.keys()))
	if errors.is_empty():
		_write(sprites)
	return errors


## The sheets to export, by file name.
static func sheet_files() -> Array:
	var files := Array(DirAccess.get_files_at(ART_DIR)).filter(func(f): return f.ends_with(".ase"))
	files.sort()
	return files


## Whether the art or its data changed since the last export (or there's none).
static func stale() -> bool:
	var exported := FileAccess.get_modified_time(MapSprites.DIR + "index.cfg")
	if exported == 0 or FileAccess.get_modified_time(DATA_FILE) > exported:
		return true
	for file: String in sheet_files():
		if FileAccess.get_modified_time(ART_DIR + file) > exported:
			return true
	return false


## One layer's pixels in `area` (a cell of the sheet), every frame side by side.
static func cut(layer: Dictionary, area: Rect2i, frame_count: int) -> Image:
	var strip := Image.create_empty(area.size.x * frame_count, area.size.y, false, Image.FORMAT_RGBA8)
	for frame in frame_count:
		if not layer.cels.has(frame):
			continue
		var cel: Dictionary = layer.cels[frame]
		var image: Image = cel.image
		var inside := Rect2i(cel.pos, image.get_size()).intersection(area)
		if inside.has_area():
			strip.blit_rect(image, Rect2i(inside.position - cel.pos, inside.size),
				inside.position - area.position + Vector2i(area.size.x * frame, 0))
	return strip


## A sheet's animations: its frame tags (not those starting with "_"), or the whole
## sheet as "idle" if it has none. [{"name", "from", "to"}].
static func animation_tags(ase: AseFile) -> Array[Dictionary]:
	var tags: Array[Dictionary] = []
	for tag in ase.tags:
		if not tag.name.begins_with("_"):
			tags.append(tag)
	if tags.is_empty():
		tags.append({"name": "idle", "from": 0, "to": ase.frame_count - 1})
	return tags


## The frame each step of `tag` shows: its own, or the tag's first where it's empty (an
## empty frame isn't drawn yet, so it repeats the first rather than blinking out).
static func tag_frames(strips: Dictionary, cell: int, tag: Dictionary) -> Array:
	return range(tag.from, tag.to + 1).map(func(f: int) -> int:
		return tag.from if f != tag.from and is_blank(strips, cell, f) else f)


## Whether frames `a` and `b` are the same on every layer.
static func same_frame(strips: Dictionary, cell: int, a: int, b: int) -> bool:
	return strips.values().all(func(strip: Image) -> bool:
		return strip.get_region(Rect2i(a * cell, 0, cell, cell)).get_data() == strip.get_region(Rect2i(b * cell, 0, cell, cell)).get_data())


## Whether every layer's `frame` is empty.
static func is_blank(strips: Dictionary, cell: int, frame: int) -> bool:
	return strips.values().all(func(strip: Image) -> bool:
		return strip.get_region(Rect2i(frame * cell, 0, cell, cell)).is_invisible())


## Whether frames `from` to `to` (default: all) of a strip are the same as the first of them.
static func is_still(strip: Image, cell: int, from := 0, to := -1) -> bool:
	if to < 0:
		to = strip.get_width() / cell - 1
	var first := strip.get_region(Rect2i(from * cell, 0, cell, cell)).get_data()
	for frame in range(from + 1, to + 1):
		if strip.get_region(Rect2i(frame * cell, 0, cell, cell)).get_data() != first:
			return false
	return true


## How far down each of `frames` (the sheet's) of a head layer is from the first:
## {"dy": [pixels per frame]}, or {"error"} if one isn't the first moved straight up or
## down (or has no head). Frames are numbered from 1 in errors, as in the art program.
static func head_shifts(strip: Image, cell: int, frames: Array) -> Dictionary:
	var first := strip.get_region(Rect2i(frames[0] * cell, 0, cell, cell))
	var used := first.get_used_rect()
	var pixels := first.get_region(used).get_data()
	var dy := []
	for f: int in frames:
		var image := strip.get_region(Rect2i(f * cell, 0, cell, cell))
		if image.is_invisible():
			return {"error": "frame %d has no head" % (f + 1)}
		var rect := image.get_used_rect()
		if rect.size != used.size or rect.position.x != used.position.x or image.get_region(rect).get_data() != pixels:
			return {"error": "frame %d isn't frame %d moved up or down (heads have to be, so any head can replace them)" % [f + 1, frames[0] + 1]}
		dy.append(rect.position.y - used.position.y)
	return {"dy": dy}


## Where a head's neck is (`head`: one frame of it), found from its eyes: {"neck":
## NECK_FROM_EYES from the top pixel of the right eye (eye_r's keys; EYE_GAP right of the
## left eye's when only that one shows)}. A head that shows neither gets a guess, {"neck",
## "guessed": true}: under the middle of its bottom row, as on most heads with eyes
## (within a pixel on nearly all). data/map_sprites.cfg [heads] overrides either.
static func neck_point(head: Image) -> Dictionary:
	var left := Vector2i(-1, -1)
	for y in head.get_height():
		for x in head.get_width():
			var k := MapSprites.key(head.get_pixel(x, y)) if head.get_pixel(x, y).a8 > 0 else []
			var role: String = k[0] if not k.is_empty() else ""
			if role == "eye_r":
				return {"neck": Vector2i(x, y) + NECK_FROM_EYES}
			if role == "eye_l" and left.x < 0:
				left = Vector2i(x, y)
	if left.x >= 0:
		return {"neck": left + Vector2i(EYE_GAP, 0) + NECK_FROM_EYES}
	var used := head.get_used_rect()
	return {"neck": Vector2i(used.position.x + (used.size.x - 1) / 2, used.end.y), "guessed": true}


## How far down the body goes so a legs version (`version`, drawn on the body as it
## stands) ends where the plain legs (`plain`) do: their bottom rows apart, on the first of
## `frames` (the sheet's) with both drawn; 0 if none has. A naga's tail ending a row above
## the feet: 1.
static func ground_drop(plain: Image, version: Image, cell: int, frames: Array) -> int:
	for f: int in frames:
		var a := plain.get_region(Rect2i(f * cell, 0, cell, cell))
		var b := version.get_region(Rect2i(f * cell, 0, cell, cell))
		if not a.is_invisible() and not b.is_invisible():
			return a.get_used_rect().end.y - b.get_used_rect().end.y
	return 0


## Where moving the body `drop` pixels down (up if negative) to ground legs version
## `legs` would push a body layer out of the cell, or "": the first such layer and frame
## (of `frames`, the sheet's, numbered from 1 as in the art program). The shadow and
## the other legs versions don't move with it.
static func clipped(strips: Dictionary, legs: String, cell: int, frames: Array, drop: int) -> String:
	for layer: String in strips:
		var base := MapSprites.base_layer(layer)
		if base == MapSprites.SHADOW_LAYER or base == LEGS_LAYER and layer != legs:
			continue
		for f: int in frames:
			var used: Rect2i = strips[layer].get_region(Rect2i(f * cell, 0, cell, cell)).get_used_rect()
			if used.has_area() and (used.end.y + drop > cell or used.position.y + drop < 0):
				return "out of the cell (layer \"%s\", frame %d)" % [layer, f + 1]
	return ""


## Pixels that aren't fully opaque key colors.
static func check_pixels(image: Image) -> Array[String]:
	var errors: Array[String] = []
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a8 == 0:
				continue
			if c.a8 != 255:
				errors.append("(%d, %d) is semi-transparent" % [x, y])
			elif MapSprites.key(c).is_empty():
				errors.append("(%d, %d) is #%s, not a key color" % [x, y, c.to_html(false)])
			if errors.size() >= 10:
				errors.append("...")
				return errors
	return errors


## A sprite's folder in map_sprites/: "Cavalry/Pegasus" -> "cavalry_pegasus".
static func folder(sprite: String) -> String:
	return sprite.to_lower().replace("/", "_").replace(" ", "_")


static func _write(sprites: Dictionary) -> void:
	var dir := ProjectSettings.globalize_path(MapSprites.DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	# Clear what the last export had and this one doesn't (sprites and layers can be
	# renamed or removed). Files written again keep their .import, so Godot keeps their ids.
	var keep := {}
	for sprite: String in sprites:
		for layer: String in sprites[sprite].images:
			keep["%s/%s.png" % [folder(sprite), layer.to_lower()]] = true
	for sub in DirAccess.get_directories_at(dir):
		for f in DirAccess.get_files_at(dir.path_join(sub)):
			var png := f.trim_suffix(".import")
			if png.ends_with(".png") and not keep.has(sub + "/" + png):
				DirAccess.remove_absolute(dir.path_join(sub).path_join(f))
		if DirAccess.get_files_at(dir.path_join(sub)).is_empty():
			DirAccess.remove_absolute(dir.path_join(sub))
	var text := "; Made by tools/map_sprite_exporter.gd from art/map_sprites/*.ase. Don't edit: export again.\n"
	text += "; Each sprite: its sheet, cell size, where the map tile is in a cell, {layer: file} (the\n"
	text += "; frames it needs, side by side), and its animations: {\"frames\" (in the files),\n"
	text += "; \"durations\"} when drawn, {\"pose\"} (the frame to animate from the data) when not;\n"
	text += "; and its head, if it has one: {\"neck\" (on its first frame), \"dy\" (pixels down, per\n"
	text += "; frame in the files), \"guessed\" (when it doesn't show its eyes)}; and \"ground\", if a\n"
	text += "; legs version needs it: {version: pixels its body goes down, to stand where the plain legs do}.\n\n[sprites]\n"
	for sprite: String in sprites:
		var s: Dictionary = sprites[sprite]
		var sub := folder(sprite)
		DirAccess.make_dir_recursive_absolute(dir.path_join(sub))
		var layers := {}
		for layer: String in s.images:
			var file := "%s/%s.png" % [sub, layer.to_lower()]
			s.images[layer].save_png(dir.path_join(file))
			layers[layer] = file
		var entry := {"sheet": s.sheet, "cell": s.cell, "tile": s.tile, "layers": layers, "animations": s.animations}
		if not s.head.is_empty():
			entry["head"] = s.head
		if not s.ground.is_empty():
			entry["ground"] = s.ground
		text += "%s=%s\n" % [var_to_str(sprite) if sprite.contains("/") else sprite, var_to_str(entry).replace("\n", " ")]
	var f := FileAccess.open(dir.path_join("index.cfg"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	MapSprites.reload()
