extends SceneTree
## Renders contact sheets of portraits, to check the parts and rules after an art change.
## Run from the project folder (export the art first: the sheets use the exported parts):
##   godot --headless --path . --script res://tools/portrait_sheet.gd -- [sheets] [options]
##
## Sheets (default: units hat:hair):
##   units        generics as the game rolls them (Unit.create): each class, as a player
##                and an enemy, a man and a woman. Every class, or --classes=A,B
##   <slot>:<slot>  every variant of the first slot (columns) with every variant of the
##                second (rows), "" first for optional slots, on one unit's portrait
##                (--base=Class). A red frame marks a pair the rules call a clash.
##   offsets:<slot>[:<slot>]  every offset a roll can give the first slot (rows: each
##                combination of its [slots] ranges) with every variant of the second
##                (columns; default hat), on --base's portrait. A red frame marks
##                offsets that break a gap rule.
## Options:
##   --out=DIR    where the PNGs and their .txt legends go (default res://gitignore/portrait_sheets/)
##   --scale=N    pixel scale (default 2)
##   --generic    show generics' eyes as the map does (the generic eyes); default shows
##                the rolled eyes and brows, as once recruited
##   --seed=N     the units sheet's rolls (default 1)

const COLUMNS := 8
const ROWS := 6
const BACKGROUND := Color(0.35, 0.37, 0.42)
const GAP := Color.BLACK
const CLASH := Color(0.9, 0.15, 0.15)
## Unit.create needs stats; these don't show.
const STATS := {"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}

var out := "res://gitignore/portrait_sheets/"
var scale := 2
var generic := false
var seed_ := 1
var classes: Array = []
var base_class := "Footman"


func _initialize() -> void:
	var sheets: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=").trim_suffix("/") + "/"
		elif arg.begins_with("--scale="):
			scale = maxi(1, arg.trim_prefix("--scale=").to_int())
		elif arg == "--generic":
			generic = true
		elif arg.begins_with("--seed="):
			seed_ = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--classes="):
			classes = Array(arg.trim_prefix("--classes=").split(","))
		elif arg.begins_with("--base="):
			base_class = arg.trim_prefix("--base=")
		else:
			sheets.append(arg)
	if sheets.is_empty():
		sheets = ["units", "hat:hair"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var errors: Array[String] = []
	for sheet in sheets:
		if sheet == "units":
			errors.append_array(_units())
		elif sheet.begins_with("offsets:"):
			var bits := sheet.split(":")
			errors.append_array(_offsets(bits[1], bits[2] if bits.size() > 2 else "hat"))
		elif sheet.contains(":"):
			errors.append_array(_pairs(sheet.get_slice(":", 0), sheet.get_slice(":", 1)))
		else:
			errors.append("unknown sheet \"%s\"" % sheet)
	for e in errors:
		printerr(e)
	quit(0 if errors.is_empty() else 1)


## Generics as the game rolls them.
func _units() -> Array[String]:
	var errors: Array[String] = []
	var names: Array = classes if not classes.is_empty() else Classes.DATA.keys()
	for c: String in names:
		if not Classes.DATA.has(c):
			errors.append("no class \"%s\"" % c)
	if not errors.is_empty():
		return errors
	seed(seed_)
	var cells: Array[Dictionary] = []
	for c: String in names:
		for team in [Unit.Team.PLAYER, Unit.Team.ENEMY]:
			for sex in ["male", "female"]:
				var u := Unit.create("", team, Vector2i.ZERO, STATS.merged({"class": c, "gender": sex, "generic": true}))
				if not u.portrait.is_empty():
					var recipe: Dictionary = u.portrait
					cells.append({"image": Portraits.compose(recipe, true, generic), "clash": _clashes(recipe),
						"label": "%s, %s %s (head %s): %s" % [c, Factions.KEYS[team], sex, u.head, _worn(recipe)]})
				u.free()
	_pages(cells, COLUMNS, ROWS, "units")
	return errors


## Every variant of `across` with every variant of `down`.
func _pairs(across: String, down: String) -> Array[String]:
	for slot in [across, down]:
		if not Portraits.recipe_slots().has(slot):
			return ["%s isn't a slot a recipe picks" % slot] as Array[String]
	var base := _base()
	if base.is_empty():
		return ["no class \"%s\"" % base_class] as Array[String]
	var rows: Array = _variants(down).map(func(b): return {"name": "%s=%s" % [down, _name(b)], "parts": {down: b}})
	_grid(base, across, rows, "%s_%s" % [across, down], "rows (%s): %s" % [down, ", ".join(_variants(down).map(_name))])
	return [] as Array[String]


## Every offset a roll can give `slot`, with every variant of `across`.
func _offsets(slot: String, across: String) -> Array[String]:
	for s in [slot, across]:
		if not Portraits.recipe_slots().has(s):
			return ["%s isn't a slot a recipe picks" % s] as Array[String]
	var base := _base()
	if base.is_empty():
		return ["no class \"%s\"" % base_class] as Array[String]
	var ranges := Portraits.offset_ranges(slot, base.parts.get(slot, ""))
	if ranges.is_empty():
		return ["a roll doesn't move %s (no ranges in [slots] or its rule)" % slot] as Array[String]
	# Every combination of the axes' values.
	var combos: Array = [{}]
	for axis: String in ranges:
		var more := []
		for combo: Dictionary in combos:
			for v in range(ranges[axis][0], ranges[axis][1] + 1):
				more.append(combo.merged({axis: v}))
		combos = more
	var rows: Array = combos.map(func(o): return {"name": "%s %s" % [slot, o], "offsets": {slot: o}})
	_grid(base, across, rows, "offsets_%s_%s" % [slot, across], "rows (%s offsets): %s" % [slot, ", ".join(combos.map(str))])
	return [] as Array[String]


## One unit's portrait (--base's class, a man) with no headgear, or {} for no such class.
func _base() -> Dictionary:
	if not Classes.DATA.has(base_class):
		return {}
	var u := Unit.create("Sheet", Unit.Team.PLAYER, Vector2i.ZERO, STATS.merged({"class": base_class, "gender": "male"}))
	var base: Dictionary = u.portrait
	u.free()
	for slot in MapSprites.HEADGEAR_SLOTS:
		if Portraits.OPTIONAL.has(slot):
			base.parts[slot] = ""
	base.offsets = {}
	return base


## Columns: every variant of `across`; rows: changes to the base ({"name", "parts"
## and/or "offsets"}). Wide sheets split into pages of at most 11 columns.
func _grid(base: Dictionary, across: String, rows: Array, name: String, row_legend: String) -> void:
	var columns := _variants(across)
	var per_page := mini(columns.size(), 11)
	for page in ceili(columns.size() / float(per_page)):
		var some := columns.slice(page * per_page, (page + 1) * per_page)
		var cells: Array[Dictionary] = []
		for row: Dictionary in rows:
			for a: String in some:
				var r: Dictionary = base.duplicate(true)
				r.parts.merge(row.get("parts", {}), true)
				r.offsets.merge(row.get("offsets", {}), true)
				r.parts[across] = a
				cells.append({"image": Portraits.compose(r, true, generic), "clash": _clashes(r),
					"label": "%s=%s, %s" % [across, _name(a), row.name]})
		var legend := "columns (%s): %s\n%s\nbase (%s): %s" % [across, ", ".join(some.map(_name)), row_legend, base_class, _worn(base)]
		_save(cells, some.size(), "%s_%d" % [name, page], legend)


## Whether the rules call a recipe a clash: its parts, or its offsets' gaps.
func _clashes(recipe: Dictionary) -> bool:
	return not Portraits.clashes(recipe.parts).is_empty() or not Portraits.gap_problems(recipe).is_empty()


func _variants(slot: String) -> Array:
	var result: Array = [""] if Portraits.OPTIONAL.has(slot) else []
	result.append_array(Portraits.PARTS.get(slot, {}).keys())
	return result


func _name(v: String) -> String:
	return v if v != "" else "(none)"


## A recipe's parts and colors, briefly.
func _worn(recipe: Dictionary) -> String:
	var parts: Array = recipe.parts.keys().filter(func(s): return recipe.parts[s] != "").map(func(s): return "%s=%s" % [s, recipe.parts[s]])
	var ramps: Array = recipe.get("ramps", {}).keys().map(func(r): return "%s=%s" % [r, recipe.ramps[r]])
	return "%s | %s" % [" ".join(parts), " ".join(ramps)]


## Splits `cells` into sheets of columns x rows, named <name>_<n>.
func _pages(cells: Array[Dictionary], columns: int, rows: int, name: String) -> void:
	var per := columns * rows
	for page in ceili(cells.size() / float(per)):
		var some := cells.slice(page * per, (page + 1) * per)
		_save(some, columns, "%s_%d" % [name, page], "")


## One PNG of `cells` (left to right, top to bottom) and a .txt saying what each is.
func _save(cells: Array[Dictionary], columns: int, name: String, legend: String) -> void:
	var size := Portraits.SIZE * scale
	var rows := ceili(cells.size() / float(columns))
	var sheet := Image.create_empty((size.x + 1) * columns + 1, (size.y + 1) * rows + 1, false, Image.FORMAT_RGBA8)
	sheet.fill(GAP)
	var lines: Array[String] = []
	if legend != "":
		lines.append(legend)
	for i in cells.size():
		var at := Vector2i((i % columns) * (size.x + 1) + 1, (i / columns) * (size.y + 1) + 1)
		var tile := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		tile.fill(BACKGROUND)
		var image: Image = cells[i].image.duplicate()
		image.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
		tile.blend_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
		if cells[i].clash:
			for t in scale:
				tile.fill_rect(Rect2i(0, t, size.x, 1), CLASH)
				tile.fill_rect(Rect2i(0, size.y - 1 - t, size.x, 1), CLASH)
				tile.fill_rect(Rect2i(t, 0, 1, size.y), CLASH)
				tile.fill_rect(Rect2i(size.x - 1 - t, 0, 1, size.y), CLASH)
		sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, size), at)
		lines.append("%d (row %d, column %d)%s: %s" % [i, i / columns + 1, i % columns + 1, " CLASH" if cells[i].clash else "", cells[i].label])
	sheet.save_png(out + name + ".png")
	var f := FileAccess.open(out + name + ".txt", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("%s%s.png: %d portraits" % [out, name, cells.size()])
