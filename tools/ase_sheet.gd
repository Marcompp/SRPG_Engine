class_name AseSheet
extends RefCounted
## An indexed .ase file opened for editing, for the tools that rewrite sprite sheets
## (the ramp tool and its palette legend): the palette (colors and names), the layers,
## and each layer's cels as canvas-sized buffers of palette indices. save() writes back
## every chunk it doesn't edit as it was read; the palette and the cels come from here.
## Spec: github.com/aseprite/aseprite, docs/ase-file-specs.md (see also AseFile, which
## reads any .ase as Images).

const LAYER := 0x2004
const CEL := 0x2005
const CEL_EXTRA := 0x2006
const OLD_PALETTE := 0x0004
const PALETTE := 0x2019
const USER_DATA := 0x2020

var size := Vector2i.ZERO
var transparent := 0
var colors := PackedColorArray()
## Palette entry names ("" for none), by index.
var names := PackedStringArray()
## In index order: {"name", "group", "hidden"}.
var layers: Array[Dictionary] = []
## Layer index -> frame -> {"pixels" (size.x * size.y indices), "opacity", "z", "link"
## (the frame it's linked to, or -1)}.
var cels := {}
var frame_count := 0
var error := ""

var _header := PackedByteArray()
## Per frame: {"header": 16 bytes, "chunks": [PackedByteArray]}.
var _frames := []


## A new one-frame indexed sheet of `canvas` size with `palette` (and its `palette_names`;
## index 0 is transparent) and `layer_names` (bottom to top, empty); save() writes it.
static func create(canvas: Vector2i, palette: PackedColorArray, palette_names: PackedStringArray, layer_names: Array) -> AseSheet:
	var sheet := AseSheet.new()
	sheet.size = canvas
	sheet.colors = palette
	sheet.names = palette_names
	sheet.frame_count = 1
	var header := PackedByteArray()
	header.resize(128)
	header.encode_u16(4, 0xA5E0)
	header.encode_u16(6, 1)
	header.encode_u16(8, canvas.x)
	header.encode_u16(10, canvas.y)
	header.encode_u16(12, 8)  # indexed
	header.encode_u32(14, 1)  # layer opacity is valid
	header.encode_u16(18, 100)
	header[34] = 1  # square pixels
	header[35] = 1
	sheet._header = header
	var frame := PackedByteArray()
	frame.resize(16)
	frame.encode_u16(4, 0xF1FA)
	frame.encode_u16(8, 100)
	# Placeholders: save() writes the palette chunks from `colors`.
	var old_palette := PackedByteArray([0, 0, 0, 0, OLD_PALETTE & 0xFF, OLD_PALETTE >> 8])
	var palette_chunk := PackedByteArray([0, 0, 0, 0, PALETTE & 0xFF, PALETTE >> 8])
	sheet._frames = [{"header": frame, "chunks": [old_palette, palette_chunk]}]
	for layer_name: String in layer_names:
		sheet.add_layer(layer_name)
	return sheet


static func open(path: String) -> AseSheet:
	var sheet := AseSheet.new()
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 128 or b.decode_u16(4) != 0xA5E0:
		sheet.error = "can't read " + path
	elif b.decode_u16(12) != 8:
		sheet.error = "only indexed sheets can be edited"
	else:
		sheet._parse(b)
	return sheet


func _parse(b: PackedByteArray) -> void:
	_header = b.slice(0, 128)
	size = Vector2i(b.decode_u16(8), b.decode_u16(10))
	transparent = b[28]
	frame_count = b.decode_u16(6)
	var off := 128
	for frame in frame_count:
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
						"group": chunk.decode_u16(8) == 1, "hidden": chunk.decode_u16(6) & 1 == 0})
				PALETTE:
					_read_palette(chunk)
				CEL:
					_read_cel(chunk, frame)
			if not error.is_empty():
				return
			chunks.append(chunk)
			p += chunk.size()
		_frames.append({"header": b.slice(off, off + 16), "chunks": chunks})
		off += b.decode_u32(off)


func _read_palette(chunk: PackedByteArray) -> void:
	var first := chunk.decode_u32(10)
	var last := chunk.decode_u32(14)
	if colors.size() <= last:
		colors.resize(last + 1)
		names.resize(last + 1)
	var p := 26
	for i in range(first, last + 1):
		var flags := chunk.decode_u16(p)
		colors[i] = Color8(chunk[p + 2], chunk[p + 3], chunk[p + 4], chunk[p + 5])
		p += 6
		if flags & 1:
			var length := chunk.decode_u16(p)
			names[i] = chunk.slice(p + 2, p + 2 + length).get_string_from_utf8()
			p += 2 + length


func _read_cel(chunk: PackedByteArray, frame: int) -> void:
	var d := chunk.slice(6)
	var layer := d.decode_u16(0)
	var cel := {"opacity": d[6], "z": d.decode_s16(9), "link": -1}
	match d.decode_u16(7):
		1:
			var linked: Dictionary = cels.get(layer, {}).get(d.decode_u16(16), {})
			cel.link = d.decode_u16(16)
			cel.pixels = linked.get("pixels", blank())
		0, 2:
			var pos := Vector2i(d.decode_s16(2), d.decode_s16(4))
			var w := d.decode_u16(16)
			var h := d.decode_u16(18)
			var data := d.slice(20)
			if d.decode_u16(7) == 2:
				data = data.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
			if data.size() != w * h:
				error = "layer %d: unreadable cel" % layer
				return
			var pixels := blank()
			for y in h:
				for x in w:
					var at := pos + Vector2i(x, y)
					if at.x >= 0 and at.y >= 0 and at.x < size.x and at.y < size.y:
						pixels[at.y * size.x + at.x] = data[y * w + x]
			cel.pixels = pixels
		_:
			error = "tilemap layers aren't supported"
			return
	cels.get_or_add(layer, {})[frame] = cel


## A canvas-sized buffer of transparent pixels.
func blank() -> PackedByteArray:
	var pixels := PackedByteArray()
	pixels.resize(size.x * size.y)
	pixels.fill(transparent)
	return pixels


## The index of the layer named `layer_name`, or -1.
func layer_index(layer_name: String) -> int:
	for i in layers.size():
		if layers[i].name == layer_name:
			return i
	return -1


## Adds an empty layer on top (hidden if `hidden`) and returns its index.
func add_layer(layer_name: String, hidden := false) -> int:
	var name_bytes := layer_name.to_utf8_buffer()
	var chunk := PackedByteArray()
	chunk.resize(24)
	chunk.encode_u32(0, 24 + name_bytes.size())
	chunk.encode_u16(4, LAYER)
	chunk.encode_u16(6, 2 if hidden else 3)  # editable, and visible unless hidden
	chunk[18] = 255  # opacity
	chunk.encode_u16(22, name_bytes.size())
	chunk.append_array(name_bytes)
	var first: Array = _frames[0].chunks
	var last := first.size() - 1  # after the other layers, or at the end if there are none
	for i in first.size():
		if first[i].decode_u16(4) == LAYER:
			last = i
	first.insert(last + 1, chunk)
	layers.append({"name": layer_name, "group": false, "hidden": hidden})
	return layers.size() - 1


## Keeps only the layers at `indices` (in their order in the sheet), dropping the others,
## their cels and the user data chunks that follow them. Kept layers keep their own
## chunks (flags, opacity, blend mode). Not for sheets with group layers.
func keep_layers(indices: Array) -> void:
	var renumber := {}
	for i in layers.size():
		if indices.has(i):
			renumber[i] = renumber.size()
	for frame: Dictionary in _frames:
		var chunks := []
		var layer := -1
		var dropping := false
		for chunk: PackedByteArray in frame.chunks:
			var type := chunk.decode_u16(4)
			if type == LAYER:
				layer += 1
				dropping = not renumber.has(layer)
			elif type != USER_DATA:
				dropping = false
			if not dropping:
				chunks.append(chunk)
		frame.chunks = chunks
	var kept_layers: Array[Dictionary] = []
	var kept_cels := {}
	for i: int in renumber:
		kept_layers.append(layers[i])
		if cels.has(i):
			kept_cels[renumber[i]] = cels[i]
	layers = kept_layers
	cels = kept_cels


## Repaints every cel: each pixel of index `from` in `remap` gets index remap[from].
func remap_pixels(remap: Dictionary) -> void:
	if remap.is_empty():
		return
	for layer: int in cels:
		for frame: int in cels[layer]:
			var cel: Dictionary = cels[layer][frame]
			if cel.link >= 0:
				continue  # shares its linked frame's buffer, done there
			var pixels: PackedByteArray = cel.pixels
			for i in pixels.size():
				if remap.has(pixels[i]):
					pixels[i] = remap[pixels[i]]
			cel.pixels = pixels
	for layer: int in cels:
		for frame: int in cels[layer]:
			var cel: Dictionary = cels[layer][frame]
			if cel.link >= 0:
				cel.pixels = cels[layer][cel.link].pixels


## Takes `indices` out of the palette (none may still be used), moving the later colors
## down and repainting the cels to match.
func remove_colors(indices: Array) -> void:
	var remap := {}
	var kept := PackedColorArray()
	var kept_names := PackedStringArray()
	for i in colors.size():
		if indices.has(i):
			continue
		if i != kept.size():
			remap[i] = kept.size()
		kept.append(colors[i])
		kept_names.append(names[i])
	remap_pixels(remap)
	colors = kept
	names = kept_names


## Counts the pixels of each palette index over every frame of the layers that don't
## start with "_" (linked cels count once per frame, as they show).
func usage() -> Dictionary:
	var counts := {}
	for layer: int in cels:
		if layers[layer].name.begins_with("_") or layers[layer].group:
			continue
		for frame: int in cels[layer]:
			for v in cels[layer][frame].pixels:
				if v != transparent:
					counts[v] = counts.get(v, 0) + 1
	return counts


## Writes the sheet to `path`: the original chunks, with the palette and every cel
## rewritten from this object.
func save(path: String) -> Error:
	var out := _header.duplicate()
	out.encode_u16(32, colors.size())
	for frame in frame_count:
		var chunks := PackedByteArray()
		var count := 0
		var after_cel := false
		for chunk: PackedByteArray in _frames[frame].chunks:
			var type := chunk.decode_u16(4)
			if type == CEL or type == CEL_EXTRA and after_cel:
				after_cel = true
				continue
			after_cel = false
			match type:
				PALETTE: chunk = _palette_chunk()
				OLD_PALETTE: chunk = _old_palette_chunk()
			chunks.append_array(chunk)
			count += 1
		for layer: int in cels:
			if not cels[layer].has(frame):
				continue
			var chunk := _cel_chunk(layer, cels[layer][frame])
			if not chunk.is_empty():
				chunks.append_array(chunk)
				count += 1
		var header: PackedByteArray = _frames[frame].header.duplicate()
		header.encode_u32(0, 16 + chunks.size())
		header.encode_u16(6, mini(count, 0xFFFF))
		header.encode_u32(12, count if count >= 0xFFFF else 0)
		out.append_array(header)
		out.append_array(chunks)
	out.encode_u32(0, out.size())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(out)
	f.close()
	return OK


func _palette_chunk() -> PackedByteArray:
	var c := PackedByteArray()
	c.resize(26)
	c.encode_u16(4, PALETTE)
	c.encode_u32(6, colors.size())
	c.encode_u32(10, 0)
	c.encode_u32(14, colors.size() - 1)
	for i in colors.size():
		var named := names[i] != ""
		var entry := PackedByteArray([1 if named else 0, 0, colors[i].r8, colors[i].g8, colors[i].b8, colors[i].a8])
		if named:
			var name_bytes := names[i].to_utf8_buffer()
			entry.append_array(PackedByteArray([name_bytes.size() & 0xFF, name_bytes.size() >> 8]))
			entry.append_array(name_bytes)
		c.append_array(entry)
	c.encode_u32(0, c.size())
	return c


## The old palette chunk (older readers use it): one packet with every color.
func _old_palette_chunk() -> PackedByteArray:
	var c := PackedByteArray([0, 0, 0, 0, OLD_PALETTE & 0xFF, OLD_PALETTE >> 8, 1, 0, 0, colors.size() & 0xFF])
	for color in colors:
		c.append_array(PackedByteArray([color.r8, color.g8, color.b8]))
	c.encode_u32(0, c.size())
	return c


## A cel chunk: linked, or its used part compressed; empty if it has no pixels.
func _cel_chunk(layer: int, cel: Dictionary) -> PackedByteArray:
	var chunk := PackedByteArray()
	chunk.resize(22)
	chunk.encode_u16(4, CEL)
	chunk.encode_u16(6, layer)
	chunk[12] = cel.opacity
	chunk.encode_s16(15, cel.z)
	if cel.link >= 0:
		chunk.encode_u16(13, 1)
		chunk.resize(24)
		chunk.encode_u16(22, cel.link)
		chunk.encode_u32(0, chunk.size())
		return chunk
	var pixels: PackedByteArray = cel.pixels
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
	chunk.encode_s16(8, used.position.x)
	chunk.encode_s16(10, used.position.y)
	chunk.encode_u16(13, 2)
	chunk.resize(26)
	chunk.encode_u16(22, used.size.x)
	chunk.encode_u16(24, used.size.y)
	chunk.append_array(data)
	chunk.encode_u32(0, chunk.size())
	return chunk
