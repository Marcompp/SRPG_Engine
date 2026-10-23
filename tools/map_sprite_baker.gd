class_name MapSpriteBaker
extends RefCounted
## Writes the data version of a map sprite's animation (data/map_sprites.cfg, the
## animation's section) into its sheet as drawn frames: a starting point for drawing that
## sprite's own (design: docs/map_sprites.md). In the animation's frame tag, each layer's
## first frame in the sprite's cell (the idle's first, where the tag is still empty
## there) is copied to every frame of the tag, moved by that
## layer's offsets (a "Layer@variant" layer by its base layer's), and the tag's frame
## durations become the data's (durations belong to the whole sheet: other drawn sprites
## on it take the new timing too). The sheet is copied to art/map_sprites/backups/ first.
##
## Only the cels of the sprite's layers in the tag's frames change, and only inside its
## cell; every other chunk (palette, layers, tags, other cels) is kept byte for byte.
## Indexed sheets only, with as many frames in the tag as the data has steps. Run from
## the map sprite viewer (B).

const BACKUP_DIR := "res://art/map_sprites/backups/"
const CEL := 0x2005
const CEL_EXTRA := 0x2006
const LAYER := 0x2004


## Bakes `sprite`'s `anim` into the sheet at `path`. Returns {"backup": the backup's
## path} or {"error": why nothing was written}.
static func bake(path: String, sprite: String, anim := "idle", backup_dir := BACKUP_DIR) -> Dictionary:
	var sheet: Dictionary = MapSprites.SHEETS.get(path.get_file().get_basename(), {})
	if not sheet.get("sprites", {}).has(sprite):
		return {"error": "%s isn't on %s (data/map_sprites.cfg [sheets])" % [sprite, path.get_file()]}
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 128 or b.decode_u16(4) != 0xA5E0:
		return {"error": "can't read " + path}
	if b.decode_u16(12) != 8:
		return {"error": "only indexed sheets can be written"}
	var size := Vector2i(b.decode_u16(8), b.decode_u16(10))
	var frame_count := b.decode_u16(6)
	var transparent := b[28]
	var tag: Dictionary = {}
	for t in MapSpriteExporter.animation_tags(AseFile.open(path)):
		if t.name == anim:
			tag = t
	if tag.is_empty():
		return {"error": "%s has no %s frame tag" % [path.get_file(), anim]}
	var section: Dictionary = MapSprites.ANIMATIONS.get(anim, {})
	var durations: Array = section.get("durations", [])
	if durations.is_empty():
		return {"error": "%s has no data version to bake (data/map_sprites.cfg [%s])" % [anim, anim]}
	if durations.size() != tag.to - tag.from + 1:
		return {"error": "the %s tag has %d frames and [%s] %d steps: make them match first" % [anim,
			tag.to - tag.from + 1, anim, durations.size()]}

	# Every frame's chunks, the layers (index order), and each layer's cel in each frame
	# as a canvas-sized buffer of palette indices.
	var frames := []
	var layers := []
	var cels := {}  # layer -> frame -> {"pixels", "opacity", "z"}
	var off := 128
	for frame in frame_count:
		var frame_size := b.decode_u32(off)
		var count := b.decode_u32(off + 12)
		if count == 0:
			count = b.decode_u16(off + 6)
		var chunks := []
		var p := off + 16
		for _i in count:
			var chunk := b.slice(p, p + b.decode_u32(p))
			match chunk.decode_u16(4):
				LAYER:
					var name_length := chunk.decode_u16(22)
					layers.append({"name": chunk.slice(24, 24 + name_length).get_string_from_utf8(),
						"group": chunk.decode_u16(8) == 1})
				CEL:
					var cel := _read_cel(chunk, size, transparent, cels)
					if cel.has("error"):
						return cel
					cels.get_or_add(chunk.decode_u16(6), {})[frame] = cel
			chunks.append(chunk)
			p += chunk.size()
		frames.append({"header": b.slice(off, off + 16), "chunks": chunks})
		off += frame_size

	var at: Array = sheet.sprites[sprite]
	var cell: int = sheet.cell
	var area := Rect2i(Vector2i(at[0], at[1]) * cell, Vector2i(cell, cell))
	if not Rect2i(Vector2i.ZERO, size).encloses(area):
		return {"error": "%s's cell is outside the sheet" % sprite}
	# The pose: the tag's first frame, or the idle's first where the tag is empty in the
	# cell (as the exporter plays it), so a bake always starts from the current idle.
	var source: int = tag.from
	if _cell_blank(layers, cels, tag.from, area, size, transparent):
		for t in MapSpriteExporter.animation_tags(AseFile.open(path)):
			if t.name == "idle":
				source = t.from
	var baked := {}  # layer -> frame (in the tag) -> cel chunk (or empty: no cel)
	for layer in layers.size():
		var info: Dictionary = layers[layer]
		if info.group or info.name.begins_with("_"):
			continue
		var offsets: Array = section.get(MapSprites.base_layer(info.name), [])
		var own: Dictionary = cels.get(layer, {})
		var pose: PackedByteArray = own[source].pixels if own.has(source) else _blank(size, transparent)
		baked[layer] = {}
		for frame in range(tag.from, tag.to + 1):
			var step: int = frame - tag.from
			var old: Dictionary = own.get(frame, {})
			var pixels: PackedByteArray = old.pixels.duplicate() if not old.is_empty() else _blank(size, transparent)
			var down: int = offsets[step] if step < offsets.size() else 0
			for y in cell:
				for x in cell:
					pixels[(area.position.y + y) * size.x + area.position.x + x] = transparent
			for y in cell:
				var to := y + down
				if to < 0 or to >= cell:
					continue
				for x in cell:
					var v := pose[(area.position.y + y) * size.x + area.position.x + x]
					if v != transparent:
						pixels[(area.position.y + to) * size.x + area.position.x + x] = v
			baked[layer][frame] = _cel_chunk(layer, pixels, size, transparent, old.get("opacity", 255), old.get("z", 0))

	# The new file: the tag's frames keep their other chunks and get the baked cels; the
	# other frames are kept as they are.
	var out := b.slice(0, 128)
	for frame in frame_count:
		if frame < tag.from or frame > tag.to:
			out.append_array(frames[frame].header)
			for chunk: PackedByteArray in frames[frame].chunks:
				out.append_array(chunk)
			continue
		var chunks := PackedByteArray()
		var count := 0
		var dropped := false
		for chunk: PackedByteArray in frames[frame].chunks:
			var type := chunk.decode_u16(4)
			if type == CEL and baked.has(chunk.decode_u16(6)) or type == CEL_EXTRA and dropped:
				dropped = type == CEL
				continue
			dropped = false
			chunks.append_array(chunk)
			count += 1
		for layer: int in baked:
			var chunk: PackedByteArray = baked[layer][frame]
			if not chunk.is_empty():
				chunks.append_array(chunk)
				count += 1
		var header: PackedByteArray = frames[frame].header.duplicate()
		header.encode_u32(0, 16 + chunks.size())
		header.encode_u16(6, mini(count, 0xFFFF))
		header.encode_u16(8, durations[frame - tag.from])
		header.encode_u32(12, count if count >= 0xFFFF else 0)
		out.append_array(header)
		out.append_array(chunks)
	out.encode_u32(0, out.size())

	var backup := backup_path(path, backup_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(backup_dir))
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup)) != OK:
		return {"error": "couldn't back up to " + backup}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"error": "can't write %s (backup at %s)" % [path, backup]}
	f.store_buffer(out)
	f.close()
	return {"backup": backup}


## A new backup's path for the sheet at `path`: named by the time, never reusing a name.
static func backup_path(path: String, backup_dir := BACKUP_DIR) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	var backup := backup_dir.path_join("%s_%s.ase" % [path.get_file().get_basename(), stamp])
	var n := 2
	while FileAccess.file_exists(backup):
		backup = backup_dir.path_join("%s_%s_%d.ase" % [path.get_file().get_basename(), stamp, n])
		n += 1
	return backup


## A cel as {"pixels" (canvas-sized indices), "opacity", "z"}; a linked cel copies the
## earlier frame's (in `cels`).
static func _read_cel(chunk: PackedByteArray, size: Vector2i, transparent: int, cels: Dictionary) -> Dictionary:
	var d := chunk.slice(6)
	var cel := {"opacity": d[6], "z": d.decode_s16(9)}
	var type := d.decode_u16(7)
	if type == 1:
		var linked: Dictionary = cels.get(d.decode_u16(0), {}).get(d.decode_u16(16), {})
		cel.pixels = linked.pixels.duplicate() if not linked.is_empty() else _blank(size, transparent)
		return cel
	if type != 0 and type != 2:
		return {"error": "tilemap layers aren't supported"}
	var pos := Vector2i(d.decode_s16(2), d.decode_s16(4))
	var w := d.decode_u16(16)
	var h := d.decode_u16(18)
	var data := d.slice(20)
	if type == 2:
		data = data.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	if data.size() != w * h:
		return {"error": "unreadable cel"}
	var pixels := _blank(size, transparent)
	for y in h:
		for x in w:
			var to := pos + Vector2i(x, y)
			if to.x >= 0 and to.y >= 0 and to.x < size.x and to.y < size.y:
				pixels[to.y * size.x + to.x] = data[y * w + x]
	cel.pixels = pixels
	return cel


## A compressed cel chunk holding `pixels`' used part, or empty if it has none.
static func _cel_chunk(layer: int, pixels: PackedByteArray, size: Vector2i, transparent: int, opacity: int, z: int) -> PackedByteArray:
	var low := size
	var high := Vector2i(-1, -1)
	for y in size.y:
		for x in size.x:
			if pixels[y * size.x + x] != transparent:
				low = low.min(Vector2i(x, y))
				high = high.max(Vector2i(x, y))
	if high.x < 0:
		return PackedByteArray()
	var used := Rect2i(low, high - low + Vector2i.ONE)
	var rows := PackedByteArray()
	for y in range(used.position.y, used.end.y):
		rows.append_array(pixels.slice(y * size.x + used.position.x, y * size.x + used.end.x))
	var data := rows.compress(FileAccess.COMPRESSION_DEFLATE)
	var chunk := PackedByteArray()
	chunk.resize(26)
	chunk.encode_u32(0, 26 + data.size())
	chunk.encode_u16(4, CEL)
	chunk.encode_u16(6, layer)
	chunk.encode_s16(8, used.position.x)
	chunk.encode_s16(10, used.position.y)
	chunk[12] = opacity
	chunk.encode_u16(13, 2)  # compressed image
	chunk.encode_s16(15, z)
	chunk.encode_u16(22, used.size.x)
	chunk.encode_u16(24, used.size.y)
	chunk.append_array(data)
	return chunk


## Whether every drawn layer is empty inside `area` in `frame`.
static func _cell_blank(layers: Array, cels: Dictionary, frame: int, area: Rect2i, size: Vector2i, transparent: int) -> bool:
	for layer in layers.size():
		if layers[layer].group or layers[layer].name.begins_with("_"):
			continue
		var cel: Dictionary = cels.get(layer, {}).get(frame, {})
		if cel.is_empty():
			continue
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				if cel.pixels[y * size.x + x] != transparent:
					return false
	return true


static func _blank(size: Vector2i, transparent: int) -> PackedByteArray:
	var pixels := PackedByteArray()
	pixels.resize(size.x * size.y)
	pixels.fill(transparent)
	return pixels
