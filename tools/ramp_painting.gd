class_name RampPainting
extends RefCounted
## A free-colored draft sprite being turned into key colors, for the ramp painter
## (tools/ramp_painter.tscn; design: docs/map_sprites.md). Each pixel of each layer is
## painted as a role (data/map_sprites.cfg [roles]); each role's draft colors then map onto
## that role's shades, by brightness or spread evenly over the ramp (overridable color by
## color). Pixels already in a key color count as that key's role and shade until painted
## otherwise. The painting is saved beside the draft (<draft>.roles.json), so the draft can
## be redrawn and painted again; write_keyed() writes the result as an indexed sheet in the
## sprite sheets' palette, ready to copy into a sheet.
##
## Drafts are the first frame of an .ase (RGBA or indexed), any size, any layers.

const DRAFT_DIR := "res://art/map_sprites/drafts/"
## How a role's draft colors pick shades: "brightness" (the shade nearest each color's
## brightness: for drafts drawn near the ramp's colors), "fit" (the same after stretching
## the colors' darkest-to-lightest range over the ramp's: for drafts in other colors), or
## "spread" (darkest to lightest, spread evenly over the shades).
const MODES: Array[String] = ["brightness", "fit", "spread"]

var draft_path := ""
var size := Vector2i.ZERO
var layer_names: Array[String] = []
## Per layer, the draft's first frame (RGBA, canvas-sized).
var images: Array[Image] = []
## Per layer, the role each pixel is painted as (an index into role_names), or -1.
var painted: Array[PackedInt32Array] = []
var role_names: Array = []
## role -> {"mode", "overrides": {draft color (hex): shade}}.
var settings := {}
var error := ""

## Key color (hex) -> [role index, shade].
var _keys := {}


static func open(path: String) -> RampPainting:
	var p := RampPainting.new()
	p.draft_path = path
	p.role_names = MapSprites.ROLES.keys()
	for r in p.role_names.size():
		var keys: Array = MapSprites.ROLES[p.role_names[r]]["keys"]
		for shade in keys.size():
			p._keys[String(keys[shade]).to_lower()] = [r, shade]
	p.reload_draft()
	if p.error.is_empty():
		p._load_roles()
	return p


## Reads the draft again (after it was redrawn), keeping the painting where it still fits.
func reload_draft() -> void:
	var ase := AseFile.open(draft_path)
	if not ase.error.is_empty():
		error = ase.error
		return
	error = ""
	var old_names := layer_names.duplicate()
	var old_painted := painted.duplicate()
	var old_size := size
	size = ase.size
	layer_names.clear()
	images.clear()
	painted.clear()
	for layer in ase.layers:
		if layer.group:
			continue
		var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		if layer.cels.has(0):
			var cel: Dictionary = layer.cels[0]
			image.blend_rect(cel.image, Rect2i(Vector2i.ZERO, cel.image.get_size()), cel.pos)
		layer_names.append(layer.name)
		images.append(image)
		var roles := PackedInt32Array()
		roles.resize(size.x * size.y)
		roles.fill(-1)
		var was := old_names.find(layer.name)
		if was >= 0 and old_size == size:
			roles = old_painted[was]
		painted.append(roles)


func color_at(layer: int, at: Vector2i) -> Color:
	return images[layer].get_pixelv(at)


## The role a pixel counts as: painted, or its key's; -1 if neither (or transparent).
func role_at(layer: int, at: Vector2i) -> int:
	var c := color_at(layer, at)
	if c.a8 == 0:
		return -1
	var r := painted[layer][at.y * size.x + at.x]
	if r >= 0:
		return r
	return _keys.get(c.to_html(false), [-1])[0]


## Paints (or with role -1, unpaints) a square brush of `radius` around `at`, on the
## opaque pixels of `layers`.
func brush(layers: Array, at: Vector2i, role: int, radius := 0) -> void:
	for layer: int in layers:
		for y in range(at.y - radius, at.y + radius + 1):
			for x in range(at.x - radius, at.x + radius + 1):
				if x >= 0 and y >= 0 and x < size.x and y < size.y and images[layer].get_pixel(x, y).a8 != 0:
					painted[layer][y * size.x + x] = role


## Paints (or unpaints) the pixels of `layers` with the same color as the one at `at`:
## the touching ones (`contiguous`) or every one on the layer.
func fill(layers: Array, at: Vector2i, role: int, contiguous := true) -> void:
	for layer: int in layers:
		var target := color_at(layer, at)
		if target.a8 == 0:
			continue
		if not contiguous:
			for y in size.y:
				for x in size.x:
					if images[layer].get_pixel(x, y) == target:
						painted[layer][y * size.x + x] = role
			continue
		var seen := {}
		var todo: Array[Vector2i] = [at]
		while not todo.is_empty():
			var p: Vector2i = todo.pop_back()
			if seen.has(p) or p.x < 0 or p.y < 0 or p.x >= size.x or p.y >= size.y:
				continue
			seen[p] = true
			if images[layer].get_pixelv(p) != target:
				continue
			painted[layer][p.y * size.x + p.x] = role
			todo.append_array([p + Vector2i.LEFT, p + Vector2i.RIGHT, p + Vector2i.UP, p + Vector2i.DOWN])


## The draft colors painted as `role`, darkest first: {hex: pixel count}.
func sources(role: int) -> Dictionary:
	var counts := {}
	for layer in images.size():
		for i in painted[layer].size():
			if painted[layer][i] == role:
				var c := images[layer].get_pixel(i % size.x, i / size.x)
				if c.a8 != 0:
					var hex := c.to_html(false)
					counts[hex] = counts.get(hex, 0) + 1
	var order := counts.keys()
	order.sort_custom(func(a, b): return _brightness(Color(a)) < _brightness(Color(b)))
	var result := {}
	for hex in order:
		result[hex] = counts[hex]
	return result


## Which shade each of `role`'s draft colors becomes: {hex: shade}.
func mapping(role: int) -> Dictionary:
	var name: String = role_names[role]
	var keys: Array = MapSprites.ROLES[name]["keys"]
	var setting: Dictionary = settings.get(name, {})
	var overrides: Dictionary = setting.get("overrides", {})
	var colors := sources(role).keys()
	var mode: String = setting.get("mode", "brightness")
	# For "fit": the colors' brightness range and the ramp's.
	var low := 1.0
	var high := 0.0
	for hex: String in colors:
		low = minf(low, _brightness(Color(hex)))
		high = maxf(high, _brightness(Color(hex)))
	var ramp_low := _brightness(Color(keys[0]))
	var ramp_high := _brightness(Color(keys[-1]))
	var result := {}
	for i in colors.size():
		var hex: String = colors[i]
		if overrides.has(hex):
			result[hex] = clampi(int(overrides[hex]), 0, keys.size() - 1)
		elif mode == "spread":
			result[hex] = 0 if colors.size() == 1 else roundi(i * (keys.size() - 1) / float(colors.size() - 1))
		else:
			var target := _brightness(Color(hex))
			if mode == "fit" and high > low:
				target = lerpf(ramp_low, ramp_high, (target - low) / (high - low))
			var best := 0
			for shade in keys.size():
				if absf(_brightness(Color(keys[shade])) - target) < absf(_brightness(Color(keys[best])) - target):
					best = shade
			result[hex] = best
	return result


## A layer in key colors (and a count of the opaque pixels it couldn't key: unpainted
## and not already a key color): {"image", "unkeyed"}.
func keyed(layer: int, mappings := {}) -> Dictionary:
	if mappings.is_empty():
		for r in role_names.size():
			mappings[r] = mapping(r)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var unkeyed := 0
	for y in size.y:
		for x in size.x:
			var c := images[layer].get_pixel(x, y)
			if c.a8 == 0:
				continue
			var r := painted[layer][y * size.x + x]
			var hex := c.to_html(false)
			if r >= 0:
				var keys: Array = MapSprites.ROLES[role_names[r]]["keys"]
				image.set_pixel(x, y, Color(keys[mappings[r][hex]]))
			elif _keys.has(hex):
				image.set_pixel(x, y, Color(hex))
			else:
				image.set_pixel(x, y, c)
				unkeyed += 1
	return {"image": image, "unkeyed": unkeyed}


## Writes every layer in key colors to `path` as an indexed sheet in the palette of the
## sheet at `palette_from`. Returns an error, or "" (nothing is written if any pixel isn't
## keyed yet).
func write_keyed(path: String, palette_from: String) -> String:
	var template := AseSheet.open(palette_from)
	if not template.error.is_empty():
		return "%s: %s" % [palette_from.get_file(), template.error]
	var index_of := {}
	for i in range(1, template.colors.size()):
		index_of[template.colors[i].to_html(false)] = i
	var mappings := {}
	for r in role_names.size():
		mappings[r] = mapping(r)
	var sheet := AseSheet.create(size, template.colors, template.names, layer_names)
	for layer in images.size():
		var result := keyed(layer, mappings)
		if result.unkeyed > 0:
			return "%d pixels of %s aren't painted yet" % [result.unkeyed, layer_names[layer]]
		var image: Image = result.image
		var pixels := sheet.blank()
		for y in size.y:
			for x in size.x:
				var c := image.get_pixel(x, y)
				if c.a8 == 0:
					continue
				var hex := c.to_html(false)
				if not index_of.has(hex):
					return "%s: #%s isn't in the palette of %s" % [layer_names[layer], hex, palette_from.get_file()]
				pixels[y * size.x + x] = index_of[hex]
		sheet.cels[layer] = {0: {"pixels": pixels, "opacity": 255, "z": 0, "link": -1}}
	return "" if sheet.save(path) == OK else "couldn't write " + path


## Where the painting is saved: beside the draft.
func roles_path() -> String:
	return draft_path.get_basename() + ".roles.json"


## Saves the painting (each layer's painted pixels by role, and the roles' settings).
func save_roles() -> void:
	var layers := {}
	for layer in layer_names.size():
		var by_role := {}
		for i in painted[layer].size():
			var r := painted[layer][i]
			if r >= 0:
				by_role.get_or_add(role_names[r], []).append(i)
		layers[layer_names[layer]] = by_role
	var f := FileAccess.open(roles_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"size": [size.x, size.y], "layers": layers, "settings": settings}, "\t"))
		f.close()


func _load_roles() -> void:
	if not FileAccess.file_exists(roles_path()):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(roles_path()))
	if not data is Dictionary:
		return
	settings = data.get("settings", {})
	if Vector2i(data.get("size", [0, 0])[0], data.get("size", [0, 0])[1]) != size:
		return
	for layer_name: String in data.get("layers", {}):
		var layer := layer_names.find(layer_name)
		if layer < 0:
			continue
		for role: String in data.layers[layer_name]:
			var r := role_names.find(role)
			if r < 0:
				continue
			for i in data.layers[layer_name][role]:
				painted[layer][int(i)] = r


static func _brightness(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
