class_name MapSpriteSeams
extends RefCounted
## Seams in map sprites (design: docs/map_sprites.md): pixels that open up between layers
## as they shift against each other a pixel at a time. A seam is a pixel that's empty in
## a frame, with pixels right above and below it, where the animation's first frame (its
## rest) has one, and one above and below it too (else it's a gap in the art, moved along
## with the figure). holes() finds them in a composed sprite (the viewer marks them); fill()
## writes the pixels that close them into the sheet:
##
## - in a drawn frame, onto the layer behind (of the two around the hole), in that frame;
## - in a data version (layers moved by data/map_sprites.cfg), as a buffer pixel on the
##   layer behind in the pose, under a layer in front of it at rest, so the pose doesn't
##   change. One that would show at rest in any of the sprite's variants is left out.
##
## A fill copies the layer's own pixel next to the hole (the next one in, if that's an
## outline and there's a color past it). The sheet is backed up first. Run from the map
## sprite viewer (F).

const OUTLINE_ROLE := "outline"
## Fill passes at most (a fill can only close holes, so a second pass seldom finds any).
const PASSES := 4


## The seams in `strip` (frames of `cell` side by side, as MapSprites.compose makes them;
## the first is the rest): {frame: [cell-local Vector2i]}.
static func holes(strip: Image, cell: int) -> Dictionary:
	var image := strip
	if image.get_format() != Image.FORMAT_RGBA8:
		image = strip.duplicate()
		image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	var width := image.get_width()
	var found := {}
	for frame in range(1, width / cell):
		for y in range(1, cell - 1):
			for x in cell:
				var at := (y * width + frame * cell + x) * 4 + 3
				if data[at] != 0 or data[at - width * 4] == 0 or data[at + width * 4] == 0:
					continue
				var rest := (y * width + x) * 4 + 3
				if data[rest] != 0 and data[rest - width * 4] != 0 and data[rest + width * 4] != 0:
					found.get_or_add(frame, []).append(Vector2i(x, y))
	return found


## Fills the seams of `sprites` (all of them on the sheet, if empty) in the sheet at
## `path`. Returns {"filled": [{"sprite", "anim", "step", "pos" (cell-local)}: the holes
## closed], "pixels" (written), "left" (holes that couldn't be), "backup" (if anything
## was written)} or {"error": why nothing was written}.
static func fill(path: String, sprites := [], backup_dir := MapSpriteBaker.BACKUP_DIR) -> Dictionary:
	var info: Dictionary = MapSprites.SHEETS.get(path.get_file().get_basename(), {})
	if info.get("sprites", {}).is_empty():
		return {"error": "%s has no sprites (data/map_sprites.cfg [sheets])" % path.get_file()}
	var sheet := AseSheet.open(path)
	if sheet.error != "":
		return {"error": sheet.error}
	var tags := MapSpriteExporter.animation_tags(AseFile.open(path))
	if sprites.is_empty():
		sprites = info.sprites.keys()
	var cell: int = info.cell
	var filled := []
	var pixels := 0
	var left := 0
	for sprite: String in sprites:
		if not info.sprites.has(sprite):
			return {"error": "%s isn't on %s" % [sprite, path.get_file()]}
		var at: Array = info.sprites[sprite]
		var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
		if not Rect2i(Vector2i.ZERO, sheet.size).encloses(area):
			return {"error": "%s's cell is outside the sheet" % sprite}
		var result := _fill_sprite(sheet, area, tags, sprite)
		for hole: Dictionary in result.filled:
			hole.sprite = sprite
			filled.append(hole)
		pixels += result.pixels
		left += result.left
	var done := {"filled": filled, "pixels": pixels, "left": left}
	if pixels == 0:
		return done
	var backup := MapSpriteBaker.backup_path(path, backup_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(backup_dir))
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup)) != OK:
		return {"error": "couldn't back up to " + backup}
	if sheet.save(path) != OK:
		return {"error": "can't write %s (backup at %s)" % [path, backup]}
	done.backup = backup
	return done


## One sprite's fills, written into `sheet`: {"filled", "pixels", "left"} (see fill()).
static func _fill_sprite(sheet: AseSheet, area: Rect2i, tags: Array, sprite := "") -> Dictionary:
	var own := _layers_in(sheet, area)
	if own.is_empty():
		return {"filled": [], "pixels": 0, "left": 0}
	var box := _used_box(sheet, area, own)
	var plans := _plans(sheet, area, own, tags, sprite)
	var stacks := _stacks(sheet, own)
	var filled := {}  # "anim|step|pos" -> hole
	var pixels := 0
	var left := {}
	for _pass in PASSES:
		var writes := {}  # "layer|frame|index" -> write
		var closes := {}
		left = {}
		var rests := {}  # "stack|frame" -> owners at rest, for the hidden check
		for plan: Dictionary in plans:
			for stack: Array in stacks:
				for hole: Dictionary in _plan_holes(sheet, area, box, stack, plan):
					var k := "%s|%d|%s" % [plan.anim, hole.step, hole.pos]
					# The layer behind, else the one in front, else one that showed there at rest.
					var write := {}
					var behind := _rank(sheet, hole.up) <= _rank(sheet, hole.down)
					var tries := [hole.up if behind else hole.down, hole.down if behind else hole.up]
					for layer: int in hole.rest:
						if not tries.has(layer):
							tries.append(layer)
					for layer: int in tries:
						write = _fill_for(sheet, area, plan, hole, layer)
						if not write.is_empty() and plan.data and not _hidden(sheet, area, box, stacks, rests, write):
							write = {}
						if not write.is_empty():
							break
					if write.is_empty():
						left[k] = true
						continue
					writes.get_or_add("%d|%d|%d" % [write.layer, write.frame, write.index], write)
					closes[k] = {"anim": plan.anim, "step": hole.step, "pos": hole.pos}
		if writes.is_empty():
			break
		for write: Dictionary in writes.values():
			_set_pixel(sheet, write.layer, write.frame, write.index, write.value)
		pixels += writes.size()
		filled.merge(closes)
	return {"filled": filled.values(), "pixels": pixels, "left": left.size()}


## The sheet's layers with pixels in `area` that the exporter exports: {index: name}.
static func _layers_in(sheet: AseSheet, area: Rect2i) -> Dictionary:
	var found := {}
	for i in sheet.layers.size():
		var layer: Dictionary = sheet.layers[i]
		if layer.group or layer.name.begins_with("_") or MapSprites.layer_error(layer.name) != "":
			continue
		for frame: int in sheet.cels.get(i, {}):
			if not _blank_in(sheet, sheet.cels[i][frame].pixels, area):
				found[i] = layer.name
				break
	return found


## The part of the cell (cell-local) any of `layers` draws in, in any frame, a pixel
## wider each way (as far as layers move), within the cell.
static func _used_box(sheet: AseSheet, area: Rect2i, layers: Dictionary) -> Rect2i:
	var low := area.size
	var high := Vector2i(-1, -1)
	for i: int in layers:
		for frame: int in sheet.cels.get(i, {}):
			var px: PackedByteArray = sheet.cels[i][frame].pixels
			for y in area.size.y:
				var row := (area.position.y + y) * sheet.size.x + area.position.x
				for x in area.size.x:
					if px[row + x] != sheet.transparent:
						low = low.min(Vector2i(x, y))
						high = high.max(Vector2i(x, y))
	return Rect2i(low - Vector2i.ONE, high - low + Vector2i(3, 3)).intersection(Rect2i(Vector2i.ZERO, area.size))


## How the sprite plays each animation, as the exporter and MapSprites.resolve() have it:
## [{"anim", "frames" (the sheet frame of each step), "offsets" (the data section, or {}
## for drawn frames), "data"}]. Stand-ins mirrored from another animation are left out.
## `sprite`'s own offsets ([sprite_offsets]) count.
static func _plans(sheet: AseSheet, area: Rect2i, layers: Dictionary, tags: Array, sprite := "") -> Array:
	var by_name := {}
	for tag: Dictionary in tags:
		by_name[tag.name] = tag
	var idle_pose: int = by_name.idle.from if by_name.has("idle") else 0
	var plans := []
	for anim: String in MapSprites.ANIMATION_LIST:
		var section := MapSprites.data_offsets(sprite, anim)
		var tag: Dictionary = by_name.get(anim, {})
		var pose := idle_pose
		if not tag.is_empty():
			var steps := range(tag.from, tag.to + 1).map(func(f: int) -> int:
				return tag.from if f != tag.from and _blank_frame(sheet, area, layers, f) else f)
			if steps.any(func(f: int) -> bool: return not _same_frame(sheet, area, layers, f, tag.from)):
				plans.append({"anim": anim, "frames": steps, "offsets": {}, "data": false})
				continue
		if not tag.is_empty() and not _blank_frame(sheet, area, layers, tag.from):
			pose = tag.from
		elif section.has("mirror_of"):
			continue
		var frames := []
		frames.resize(section.get("durations", [0]).size())
		frames.fill(pose)
		plans.append({"anim": anim, "frames": frames, "offsets": section, "data": true})
	return plans


## Each different stack of layers the sprite shows over every combination of variants:
## [[sheet layer index, back to front]] (no shadow).
static func _stacks(sheet: AseSheet, layers: Dictionary) -> Array:
	var names := layers.values()
	var stacks := []
	for set in MapSprites.variant_sets():
		var stack := []
		for base: String in MapSprites.LAYERS:
			var name := MapSprites.layer_version(names, base, set)
			if name != "":
				stack.append(layers.find_key(name))
		if not stacks.has(stack):
			stacks.append(stack)
	return stacks


## The seams of one plan in one stack: [{"step", "pos" (cell-local), "up", "down" (the
## layers right above and below), "rest" (the layers there and right above and below at
## rest)}].
static func _plan_holes(sheet: AseSheet, area: Rect2i, box: Rect2i, stack: Array, plan: Dictionary) -> Array:
	var cell := area.size.x
	var rest := _owners(sheet, area, box, stack, plan.frames[0], {}, 0)
	var found := []
	for step in range(1, plan.frames.size()):
		var now := _owners(sheet, area, box, stack, plan.frames[step], plan.offsets, step)
		for y in range(maxi(box.position.y, 1), mini(box.end.y, cell - 1)):
			for x in range(box.position.x, box.end.x):
				var i := y * cell + x
				if now[i] != -1 or now[i - cell] == -1 or now[i + cell] == -1:
					continue
				if rest[i] == -1 or rest[i - cell] == -1 or rest[i + cell] == -1:
					continue
				found.append({"step": step, "pos": Vector2i(x, y), "up": now[i - cell], "down": now[i + cell],
					"rest": [rest[i - cell], rest[i], rest[i + cell]]})
	return found


## Which layer shows at each pixel of the cell (cell-local, row by row; -1: none) in
## `frame`, each layer moved by its `offsets` at `step`.
static func _owners(sheet: AseSheet, area: Rect2i, box: Rect2i, stack: Array, frame: int, offsets: Dictionary, step: int) -> PackedInt32Array:
	var cell := area.size.x
	var owners := PackedInt32Array()
	owners.resize(cell * cell)
	owners.fill(-1)
	for layer: int in stack:
		var cel: Dictionary = sheet.cels.get(layer, {}).get(frame, {})
		if cel.is_empty():
			continue
		var px: PackedByteArray = cel.pixels
		var down := _down(sheet, layer, offsets, step)
		for y in range(box.position.y, box.end.y):
			var to := y + down
			if to < 0 or to >= cell:
				continue
			var row := (area.position.y + y) * sheet.size.x + area.position.x
			for x in range(box.position.x, box.end.x):
				if px[row + x] != sheet.transparent:
					owners[to * cell + x] = layer
	return owners


## What closes `hole` with `layer` reaching into it from its own pixel above or below
## (the side it's on first): {"layer", "frame", "index" (in the canvas), "value", "pos"
## (cell-local, unmoved)}, or {} if it can't. In a data version, it's where that layer is
## in the pose.
static func _fill_for(sheet: AseSheet, area: Rect2i, plan: Dictionary, hole: Dictionary, layer: int) -> Dictionary:
	var frame: int = plan.frames[hole.step]
	var pos: Vector2i = hole.pos - Vector2i(0, _down(sheet, layer, plan.offsets, hole.step))
	var sides := [1, -1] if hole.down == layer and hole.up != layer else [-1, 1]
	var value := -1
	for side: int in sides:
		var next := _pixel(sheet, area, layer, frame, pos + Vector2i(0, side))
		if next == sheet.transparent:
			continue
		if not _outline(sheet, next):
			value = next
			break
		var past := _pixel(sheet, area, layer, frame, pos + Vector2i(0, side * 2))
		if past != sheet.transparent and not _outline(sheet, past):
			value = past
			break
		if value == -1:
			value = next
	if value == -1 or pos.y < 0 or pos.y >= area.size.y or _pixel(sheet, area, layer, frame, pos) != sheet.transparent:
		return {}
	var index := (area.position.y + pos.y) * sheet.size.x + area.position.x + pos.x
	return {"layer": layer, "frame": frame, "index": index, "value": value, "pos": pos}


## Whether a data version's `write` stays hidden at rest: under a layer in front of it in
## every stack that has its layer.
static func _hidden(sheet: AseSheet, area: Rect2i, box: Rect2i, stacks: Array, rests: Dictionary, write: Dictionary) -> bool:
	var cell := area.size.x
	var i: int = write.pos.y * cell + write.pos.x
	for s in stacks.size():
		var stack: Array = stacks[s]
		if not stack.has(write.layer):
			continue
		var k := "%d|%d" % [s, write.frame]
		if not rests.has(k):
			rests[k] = _owners(sheet, area, box, stack, write.frame, {}, 0)
		var over: int = rests[k][i]
		if over == -1 or _rank(sheet, over) <= _rank(sheet, write.layer):
			return false
	return true


## Sets a pixel of a layer's cel in `frame` (making one if it has none). A linked cel
## gets a copy of its own first; cels linked to this one follow it.
static func _set_pixel(sheet: AseSheet, layer: int, frame: int, index: int, value: int) -> void:
	var by_frame: Dictionary = sheet.cels.get_or_add(layer, {})
	if not by_frame.has(frame):
		by_frame[frame] = {"pixels": sheet.blank(), "opacity": 255, "z": 0, "link": -1}
	var cel: Dictionary = by_frame[frame]
	cel.link = -1
	var px: PackedByteArray = cel.pixels
	px[index] = value
	cel.pixels = px
	for f: int in by_frame:
		if by_frame[f].link == frame:
			by_frame[f].pixels = px


## How far `layer` is moved down at `step` by `offsets` (by its base layer's).
static func _down(sheet: AseSheet, layer: int, offsets: Dictionary, step: int) -> int:
	var list: Array = offsets.get(MapSprites.base_layer(sheet.layers[layer].name), [])
	return list[step] if step < list.size() else 0


## A layer's place back to front (MapSprites.LAYERS).
static func _rank(sheet: AseSheet, layer: int) -> int:
	return MapSprites.LAYERS.find(MapSprites.base_layer(sheet.layers[layer].name))


## A layer's palette index at a cell-local `pos` in `frame` (transparent outside the cell).
static func _pixel(sheet: AseSheet, area: Rect2i, layer: int, frame: int, pos: Vector2i) -> int:
	var cel: Dictionary = sheet.cels.get(layer, {}).get(frame, {})
	if cel.is_empty() or not Rect2i(Vector2i.ZERO, area.size).has_point(pos):
		return sheet.transparent
	return cel.pixels[(area.position.y + pos.y) * sheet.size.x + area.position.x + pos.x]


static func _outline(sheet: AseSheet, index: int) -> bool:
	var role := MapSprites.key(sheet.colors[index])
	return not role.is_empty() and role[0] == OUTLINE_ROLE


static func _blank_in(sheet: AseSheet, px: PackedByteArray, area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if px[y * sheet.size.x + x] != sheet.transparent:
				return false
	return true


## Whether every layer is empty in the cell in `frame`.
static func _blank_frame(sheet: AseSheet, area: Rect2i, layers: Dictionary, frame: int) -> bool:
	for i: int in layers:
		var cel: Dictionary = sheet.cels.get(i, {}).get(frame, {})
		if not cel.is_empty() and not _blank_in(sheet, cel.pixels, area):
			return false
	return true


## Whether frames `a` and `b` are the same in the cell on every layer.
static func _same_frame(sheet: AseSheet, area: Rect2i, layers: Dictionary, a: int, b: int) -> bool:
	for i: int in layers:
		var blank := sheet.blank()
		var pa: PackedByteArray = sheet.cels.get(i, {}).get(a, {}).get("pixels", blank)
		var pb: PackedByteArray = sheet.cels.get(i, {}).get(b, {}).get("pixels", blank)
		for y in range(area.position.y, area.end.y):
			var row := y * sheet.size.x
			if pa.slice(row + area.position.x, row + area.end.x) != pb.slice(row + area.position.x, row + area.end.x):
				return false
	return true
