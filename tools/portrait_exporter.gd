class_name PortraitExporter
extends RefCounted
## Exports portrait parts from art/portraits/components/ to portraits/parts/ (design:
## docs/portraits.md): one PNG per part, trimmed, plus index.cfg with each part's place
## on the canvas. Run by tools/export_portraits.gd or the portrait editor.
##
## A slot's art (a slot from data/portraits.cfg [stack]) is <slot>.ase, or any number of
## files in a <slot>/ folder, named freely (hat/helms.ase, hat/hoods.ase), or both; a
## variant can't be in two of them. Folders starting with "_" are skipped. Its layers
## are variants: "Plumed Helm" or "Plumed Helm:piece" (letters, digits and spaces; the
## variant's id is the name in lowercase with "_" for spaces, plumed_helm). Pieces:
## "left"/"right" (one side: sided colors, spacing), "shadow"/"light" (shade what's
## under them, drawn in skin keys: the darker, the stronger), "mask" (where the slots
## it cuts can't be, any color; a slot's [slots] "masks" can name others, as clothes
## name "collar"), "dye" (the skin under it takes the role it's drawn in,
## any key but skin's and the outlines'), or one the stack places on its own ("back").
## Variants are listed top layer first, as the art program shows them. Layers starting
## with "_" (references) and group layers are skipped, hidden or not. Every other
## pixel must be a key color, fully opaque.

const ART_DIR := "res://art/portraits/components/"
const PALETTE_FILE := "res://art/portraits/keys.gpl"


## Exports everything; returns the problems found (no parts are written if there are any).
static func run() -> Array[String]:
	write_palette()
	var errors: Array[String] = []
	var parts := {}  # slot -> variant -> piece -> {"image", "pos", "from"}
	var canvas := Vector2i.ZERO
	var files := art_files()
	if files.is_empty():
		errors.append("no .ase files in " + ART_DIR)
	for entry: Dictionary in files:
		var file: String = entry.file
		var slot: String = entry.slot
		if not Portraits.slots().has(slot):
			errors.append("%s: no slot \"%s\" (data/portraits.cfg [stack]; start a folder with _ to skip it)" % [file, slot])
			continue
		var ase := AseFile.open(ART_DIR + file)
		if not ase.error.is_empty():
			errors.append("%s: %s" % [file, ase.error])
			continue
		if canvas == Vector2i.ZERO:
			canvas = ase.size
		elif ase.size != canvas:
			errors.append("%s: %dx%d, but the other files are %dx%d" % [file, ase.size.x, ase.size.y, canvas.x, canvas.y])
			continue
		for i in range(ase.layers.size() - 1, -1, -1):
			var layer: Dictionary = ase.layers[i]
			if layer.group or layer.name.begins_with("_"):
				continue
			var where := "%s, layer \"%s\"" % [file, layer.name]
			var name := parse_name(layer.name, slot)
			if name.has("error"):
				errors.append("%s: %s" % [where, name.error])
				continue
			if not layer.cels.has(0):
				continue  # empty
			var image: Image = layer.cels[0].image
			errors.append_array(check_pixels(image, name.piece, slot).map(func(e): return "%s: %s" % [where, e]))
			var used := image.get_used_rect()
			if used.size == Vector2i.ZERO:
				continue
			var pieces: Dictionary = parts.get_or_add(slot, {}).get_or_add(name.variant, {})
			if pieces.has(name.piece):
				var other: String = pieces[name.piece].from
				errors.append("%s: two layers are %s" % [where, layer.name] if other == file
					else "%s: %s is in %s too" % [where, layer.name, other])
				continue
			pieces[name.piece] = {"image": image.get_region(used), "pos": layer.cels[0].pos + used.position, "from": file}
	if not errors.is_empty():
		return errors
	_write(parts, canvas)
	return errors


## The portrait art files, by path under ART_DIR, sorted: [{"file", "slot"}]. <slot>.ase
## files, then each folder's .ase files, the folder naming their slot (whether or not
## it's one: run() says). Folders starting with "_" are skipped.
static func art_files() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var top := Array(DirAccess.get_files_at(ART_DIR)).filter(func(f: String) -> bool: return f.ends_with(".ase"))
	top.sort()
	for f: String in top:
		result.append({"file": f, "slot": f.get_basename()})
	var folders := Array(DirAccess.get_directories_at(ART_DIR)).filter(func(d: String) -> bool: return not d.begins_with("_"))
	folders.sort()
	for folder: String in folders:
		var inside := Array(DirAccess.get_files_at(ART_DIR + folder)).filter(func(f: String) -> bool: return f.ends_with(".ase"))
		inside.sort()
		for f: String in inside:
			result.append({"file": folder + "/" + f, "slot": folder})
	return result


## Writes art/portraits/keys.gpl, the key colors as a palette to draw with (Palette >
## Load in LibreSprite or Aseprite): the transparent slot, then each role's shades,
## darkest first. It's the art files' palette, in the same order.
static func write_palette() -> void:
	var lines := ["GIMP Palette", "Name: Portrait keys (from data/portraits.cfg)", "Columns: 10", "#",
		"  0   0   0\t(transparent)"]
	for role: String in Portraits.ROLES:
		var keys: Array = Portraits.ROLES[role]["keys"]
		for i in keys.size():
			var c := Color(keys[i])
			lines.append("%3d %3d %3d\t%s %d" % [c.r8, c.g8, c.b8, role, i + 1])
	var f := FileAccess.open(ProjectSettings.globalize_path(PALETTE_FILE), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()


## {"variant", "piece"} ("main" for none) from a layer name in `slot`'s file, or {"error"}.
static func parse_name(layer_name: String, slot: String) -> Dictionary:
	var re := RegEx.create_from_string("^([A-Za-z0-9]+(?: [A-Za-z0-9]+)*)(?::([a-z]+))?$")
	var m := re.search(layer_name)
	if m == null:
		return {"error": "name it \"Variant\" or \"Variant:piece\" (letters, digits, single spaces), or start it with _ to skip it"}
	var piece := m.get_string(2) if m.get_string(2) != "" else "main"
	if piece != "main" and not Portraits.SIDES.has(piece) and not Portraits.EFFECTS.has(piece) \
			and not Portraits.is_mask_piece(slot, piece) and not Portraits.STACK.has(slot + ":" + piece):
		return {"error": "unknown piece \"%s\" (the stack has no %s:%s)" % [piece, slot, piece]}
	return {"variant": m.get_string(1).to_lower().replace(" ", "_"), "piece": piece}


## Pixels that aren't fully opaque key colors. A mask (any of `slot`'s mask pieces)
## takes any opaque color; shadow and light pieces take skin keys; a dye takes any
## other role's keys but the outlines'.
static func check_pixels(image: Image, piece := "main", slot := "") -> Array[String]:
	var errors: Array[String] = []
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a8 == 0:
				continue
			var k := Portraits.key(c)
			if c.a8 != 255:
				errors.append("(%d, %d) is semi-transparent" % [x, y])
			elif piece in ["shadow", "light"] and (k.is_empty() or k[0] != "skin"):
				errors.append("(%d, %d) is #%s; shade with skin keys (darker is stronger)" % [x, y, c.to_html(false)])
			elif piece == "dye" and (k.is_empty() or k[0] == "skin" or Portraits.ROLES[k[0]].get("fixed", false)):
				errors.append("(%d, %d) is #%s; dye with the keys of the role the skin becomes (not skin, not outlines)" % [x, y, c.to_html(false)])
			elif not Portraits.is_mask_piece(slot, piece) and k.is_empty():
				errors.append("(%d, %d) is #%s, not a key color" % [x, y, c.to_html(false)])
			if errors.size() >= 10:
				errors.append("...")
				return errors
	return errors


static func _write(parts: Dictionary, canvas: Vector2i) -> void:
	var dir := ProjectSettings.globalize_path(Portraits.PARTS_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	# Clear what the last export had and this one doesn't (parts can be renamed or
	# removed). Files written again keep their .import, so Godot keeps their ids.
	var keep := {}
	for slot: String in parts:
		for variant: String in parts[slot]:
			for piece: String in parts[slot][variant]:
				keep["%s/%s%s.png" % [slot, variant, "" if piece == "main" else "_" + piece]] = true
	for sub in DirAccess.get_directories_at(dir):
		for f in DirAccess.get_files_at(dir.path_join(sub)):
			var png := f.trim_suffix(".import")
			if png.ends_with(".png") and not keep.has(sub + "/" + png):
				DirAccess.remove_absolute(dir.path_join(sub).path_join(f))
		if DirAccess.get_files_at(dir.path_join(sub)).is_empty():
			DirAccess.remove_absolute(dir.path_join(sub))
	var text := "; Made by tools/portrait_exporter.gd from art/portraits/components/. Don't edit: export again.\n"
	text += "; Each slot's variants: {piece: {\"file\", \"pos\"}} (\"main\" when it has no piece name);\n"
	text += "; [files]: each art file's variants.\n\n"
	text += "[canvas]\nsize=%s\n" % var_to_str(canvas)
	for slot in Portraits.slots():
		if not parts.has(slot):
			continue
		DirAccess.make_dir_recursive_absolute(dir.path_join(slot))
		text += "\n[%s]\n" % slot
		for variant: String in parts[slot]:
			var entry := {}
			for piece: String in parts[slot][variant]:
				var file := "%s/%s%s.png" % [slot, variant, "" if piece == "main" else "_" + piece]
				parts[slot][variant][piece].image.save_png(dir.path_join(file))
				entry[piece] = {"file": file, "pos": parts[slot][variant][piece].pos}
			text += "%s=%s\n" % [variant, var_to_str(entry).replace("\n", " ")]
	# Which art file each variant is from (portrait_rules.cfg can give a file's rules).
	var files := {}
	for slot: String in parts:
		for variant: String in parts[slot]:
			var from: String = parts[slot][variant].values()[0].from
			files.get_or_add(from, []).append(variant)
	text += "\n[files]\n"
	for entry: Dictionary in art_files():
		if files.has(entry.file):
			text += "%s=%s\n" % [entry.file, var_to_str(files[entry.file])]
	var f := FileAccess.open(dir.path_join("index.cfg"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	Portraits.reload()
