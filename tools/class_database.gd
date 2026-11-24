class_name ClassDatabase
extends RefCounted
## The class table (data/classes.cfg) for the database editor
## (tools/database_editor.tscn): read and change classes, check them, and rename or
## delete one everywhere the data uses it. It works on the files, not on Classes.DATA
## (loaded once, read-only): the game sees the changes when it next starts.
##
## Renaming changes, besides classes.cfg: promotion_bonuses.cfg, map_sprites.cfg's
## sheets (then exports the sprites again), the mount lines (mount_families.cfg,
## mount_species.cfg), races.cfg's class bans, every roster in data/levels/ and the
## campaigns' chapters ("class", "base_class", a mount's "class", "mounts"),
## renames.cfg (so saves follow) and locale/messages.pot. Each file is checked after
## its edit: read back, it must hold exactly the old data with the name changed, or
## nothing is written. Code, tests, docs and events aren't changed; mentions() lists
## where the old name still shows up there.

const CLASSES_FILE := "res://data/classes.cfg"
const RENAMES_FILE := "res://data/renames.cfg"
const BONUSES_FILE := "res://data/promotion_bonuses.cfg"
const SPRITES_FILE := "res://data/map_sprites.cfg"
## Mount data whose "line" names classes.
const LINE_FILES: Array[String] = ["res://data/mount_families.cfg", "res://data/mount_species.cfg"]
## Races, whose "banned" can name classes.
const RACES_FILE := "res://data/races.cfg"
const ROSTER_DIRS: Array[String] = ["res://data/levels/", "res://data/campaigns/"]
const MENTION_DIRS: Array[String] = ["res://scripts/", "res://tests/", "res://tools/", "res://docs/", "res://events/"]
const MENTION_FILES: Array[String] = ["res://README.md"]
const ABILITIES: Array[String] = ["ship"]
## Fields that default to true: stored only as false (true removes them).
const STORED_FALSE: Array[String] = ["rides"]
## Every field a class can have (see Classes), in the order a changed class writes them.
const FIELDS: Array[String] = ["icon", "weapons", "move", "mov", "tags", "abilities", "capacity",
	"skills", "learn", "promoted", "trainee", "creature", "rides", "promotes_to", "skips_to", "dismounts_to", "caps"]

var doc := CfgDocument.open(CLASSES_FILE)
## Changes not saved yet (renames and deletes save at once).
var dirty := false


func ids() -> Array[String]:
	return doc.section_names()


func get_entry(id: String) -> Dictionary:
	return doc.values(id)


## Sets a field; an empty value (false, 0, "", [], {}) removes it. Unchanged fields keep
## their text; the class's fields are kept in FIELDS order.
func set_field(id: String, field: String, value: Variant) -> void:
	var empty: bool = value == null or (value is bool and not value and not STORED_FALSE.has(field)) \
		or (value is bool and value and STORED_FALSE.has(field)) or (value is int and value == 0) \
		or ((value is String or value is Array or value is Dictionary) and value.is_empty())
	if get_entry(id).get(field) == value and not empty:
		return
	doc.set_value(id, field, null if empty else value)
	_sort_fields(id)
	dirty = true


## Adds a class after `after` (default: at the end): a foot class with a sword.
func create(id: String, after := "") -> String:
	var problem := name_problem(id)
	if problem != "":
		return problem
	doc.add_section(id, after)
	for field in ["icon", "weapons", "move"]:
		doc.set_value(id, field, {"icon": "sword", "weapons": ["sword"], "move": "foot"}[field])
	dirty = true
	return ""


func duplicate_entry(id: String, new_id: String) -> String:
	var problem := create(new_id, id)
	if problem != "":
		return problem
	var data := get_entry(id)
	for field: String in data:
		doc.set_value(new_id, field, data[field])
	return ""


func move(id: String, by: int) -> void:
	doc.move_section(id, by)
	dirty = true


## Writes classes.cfg. An old id in renames.cfg that's a class again stops being renamed.
func save() -> Error:
	var err := doc.save()
	if err != OK:
		return err
	dirty = false
	var renames := CfgDocument.open(RENAMES_FILE)
	var reused := renames.values("classes").keys().filter(func(old: String) -> bool: return doc.has_section(old))
	for old: String in reused:
		renames.set_value("classes", old, null)
	return renames.save() if not reused.is_empty() else OK


## Why `id` can't be a new class name, or "".
func name_problem(id: String) -> String:
	if id.strip_edges() != id or id == "":
		return "A class name can't be empty or start or end with a space."
	for c in ["[", "]", "\"", "=", ";", "/", "\\", "#"]:
		if id.contains(c):
			return "A class name can't contain %s." % c
	if doc.has_section(id):
		return "There's already a class called %s." % id
	return ""


# --- Checks ---------------------------------------------------------------------------

## The mount lines (see Mounts): {"family" or "species (family)": {weapon: class}}, as
## the files have them now.
static func lines() -> Dictionary:
	var result := {}
	var families := parsed(FileAccess.get_file_as_string(LINE_FILES[0]))
	for f: String in families:
		if families[f].has("line"):
			result[f] = families[f].line
	var species := parsed(FileAccess.get_file_as_string(LINE_FILES[1]))
	for sp: String in species:
		if species[sp].has("line"):
			result["%s (%s)" % [sp, species[sp].get("family", sp)]] = species[sp].line
	return result


## Whether `id` is a mounted class: a line names it, or it promotes from one that is.
func is_mounted(id: String, all_lines := lines()) -> bool:
	for line: Dictionary in all_lines.values():
		for target: String in line.values():
			if target == id or get_entry(target).get("promotes_to", []).has(id):
				return true
	return false


## Mount families (see Mounts.family).
func families() -> Array[String]:
	var result: Array[String] = []
	for species: String in Mounts.SPECIES:
		if not result.has(Mounts.family(species)):
			result.append(Mounts.family(species))
	return result


## Weapon types the weapons use, except "natural": a skill grants those, not a class.
static func weapon_types() -> Array[String]:
	var result: Array[String] = []
	for w: String in Weapons.DATA:
		if not result.has(Weapons.DATA[w].type) and not Weapons.is_natural(Weapons.DATA[w]):
			result.append(Weapons.DATA[w].type)
	return result


## Everything wrong with the table: ["Class: problem"...].
func problems() -> Array[String]:
	var result: Array[String] = []
	var types := weapon_types()
	var all_lines := lines()
	for owner: String in all_lines:
		for w: String in all_lines[owner]:
			var target: String = all_lines[owner][w]
			if not doc.has_section(target):
				result.append("%s line: %s riders become unknown class %s" % [owner, w, target])
			elif not get_entry(target).get("weapons", []).has(w):
				result.append("%s line: %s riders become %s, which can't wield %s" % [owner, w, target, w])
	for id in ids():
		var c := get_entry(id)
		var say := func(text: String) -> void: result.append("%s: %s" % [id, text])
		for key: String in c:
			if not FIELDS.has(key):
				say.call("unknown field \"%s\"" % key)
		if not BattleMap.MOVE_TYPES.has(c.get("move", "")):
			say.call("move must be one of %s" % ", ".join(BattleMap.MOVE_TYPES))
		if c.has("mov") and not (c.mov is int and c.mov > 0):
			say.call("mov must be a whole number above 0")
		if c.has("icon") and not ClassIcon.ICONS.has(c.icon):
			say.call("unknown icon %s" % c.icon)
		for w in c.get("weapons", []):
			if not types.has(w):
				say.call("no weapon is of type %s" % w)
		for s in c.get("skills", []) + c.get("learn", {}).values():
			if not Skills.DATA.has(s):
				say.call("unknown skill %s" % s)
		for lv in c.get("learn", {}):
			if not lv is int:
				say.call("learn levels must be numbers (%s)" % lv)
		for a in c.get("abilities", []):
			if not ABILITIES.has(a):
				say.call("unknown ability %s" % a)
		for stat in c.get("caps", {}):
			if not Experience.STATS.has(stat):
				say.call("unknown stat %s in caps" % stat)
		var mounted := is_mounted(id, all_lines)
		var trainee: bool = c.get("trainee", false)
		for p in c.get("promotes_to", []):
			var promo := get_entry(p)
			if not doc.has_section(p):
				say.call("promotes to unknown class %s" % p)
			elif trainee:
				if promo.get("promoted", false) or promo.get("trainee", false) or is_mounted(p, all_lines):
					say.call("promotes to %s, which isn't a tier 1 foot class" % p)
			elif not promo.get("promoted", false) or is_mounted(p, all_lines) != mounted:
				say.call("promotes to %s, which isn't a promoted %s class" % [p, "mounted" if mounted else "foot"])
		for field in ["promotes_to", "skips_to"]:
			var listed: Array = c.get(field, [])
			for p in listed:
				if listed.count(p) > 1:
					say.call("lists %s twice in %s" % [p, field])
					break
		for p in c.get("skips_to", []):
			if not doc.has_section(p):
				say.call("skips to unknown class %s" % p)
			elif not get_entry(p).get("promoted", false) or is_mounted(p, all_lines):
				say.call("skips to %s, which isn't a promoted foot class" % p)
		if c.has("skips_to") and not trainee:
			say.call("only trainee classes skip to tier 2")
		if c.has("rides") and (c.rides != false or mounted):
			say.call("\"rides\" is only written as false, on a foot class")
		if trainee and (c.get("promoted", false) or mounted):
			say.call("a trainee class is unpromoted and on foot")
		if c.get("promoted", false) and c.has("promotes_to"):
			say.call("a promoted class doesn't promote again")
		if c.has("dismounts_to"):
			var to: String = c.dismounts_to
			var target := get_entry(to)
			if not mounted or not c.get("promoted", false):
				say.call("only promoted mounted classes dismount to a class")
			elif not doc.has_section(to):
				say.call("dismounts to unknown class %s" % to)
			elif not target.get("promoted", false) or is_mounted(to, all_lines) or target.get("rides", true) == false:
				say.call("dismounts to %s, which isn't a promoted foot class that rides" % to)
		elif mounted and c.get("promoted", false):
			say.call("a promoted mounted class needs dismounts_to (its class when unhorsed)")
	return result


# --- References -----------------------------------------------------------------------

## Where the data uses class `id` (not counting its own entry): ["file: what"...].
func references(id: String) -> Array[String]:
	var result: Array[String] = []
	for other in ids():
		var c := get_entry(other)
		if c.get("promotes_to", []).has(id):
			result.append("classes.cfg: %s promotes to it" % other)
		if c.get("skips_to", []).has(id):
			result.append("classes.cfg: %s skips to it" % other)
		if c.get("dismounts_to", "") == id:
			result.append("classes.cfg: %s dismounts to it" % other)
	var all_lines := lines()
	for owner: String in all_lines:
		for w: String in all_lines[owner]:
			if all_lines[owner][w] == id:
				result.append("mount lines: %s riders of %s become it" % [w, owner])
	if CfgDocument.open(BONUSES_FILE).has_section(id):
		result.append("promotion_bonuses.cfg: its promotion bonus")
	var races := parsed(FileAccess.get_file_as_string(RACES_FILE))
	for race: String in races:
		if races[race].get("banned", []).has(id):
			result.append("races.cfg: %s can't take it" % race)
	for sprite in _sprite_names(parsed(FileAccess.get_file_as_string(SPRITES_FILE))):
		if sprite == id or sprite.begins_with(id + "/"):
			result.append("map_sprites.cfg: sprite %s" % sprite)
	for path in roster_files():
		var count := _count_refs(parsed(FileAccess.get_file_as_string(path)), id)
		if count > 0:
			result.append("%s: %d roster unit(s)" % [path.trim_prefix("res://data/"), count])
	return result


## Lines in code, tests, docs and events that mention `id` as a word: ["path:line: text"...].
func mentions(id: String) -> Array[String]:
	var result: Array[String] = []
	var word := RegEx.create_from_string("\\b%s\\b" % escape(id))
	var paths: Array[String] = MENTION_FILES.duplicate()
	for dir in MENTION_DIRS:
		paths.append_array(files(dir, ["gd", "md", "txt"]))
	for path in paths:
		var text_lines := FileAccess.get_file_as_string(path).split("\n")
		for i in text_lines.size():
			if word.search(text_lines[i]):
				result.append("%s:%d: %s" % [path.trim_prefix("res://"), i + 1, text_lines[i].strip_edges().left(120)])
	return result


static func roster_files() -> Array[String]:
	var result: Array[String] = []
	for dir in ROSTER_DIRS:
		result.append_array(files(dir, ["cfg"]).filter(func(p: String) -> bool:
			return not p.get_file() in ["index.cfg", "campaign.cfg"]))
	return result


# --- Rename and delete ----------------------------------------------------------------

## Renames class `old` to `new` everywhere the data uses it, saving pending changes too.
## Returns {"errors": [...] (nothing was written if any), "changed": [files],
## "warnings": [...], "mentions": mentions(old)}. `dry_run`: write nothing; "texts"
## holds each file's new text instead.
func rename(old: String, new: String, dry_run := false) -> Dictionary:
	var out := {"errors": [], "changed": [], "warnings": [], "mentions": [], "texts": {}}
	var problem := name_problem(new)
	if not doc.has_section(old):
		problem = "There's no class called %s." % old
	if problem != "":
		out.errors.append(problem)
		return out
	# New texts by file, each checked before anything is written.
	var texts := {}
	var q := "\"%s\"" % escape(old)
	var wanted := "\"" + new.c_escape() + "\""
	# promotion_bonuses.cfg: its section.
	var source := FileAccess.get_file_as_string(BONUSES_FILE)
	stage(texts, out, BONUSES_FILE, source, regex_replace(source, "(?m)^\\[%s\\](\\s*)$" % escape(old), "[%s]$1" % new),
		_rename_section(parsed(source), old, new))
	# map_sprites.cfg: its sprites, "Old" and "Old/Species".
	source = FileAccess.get_file_as_string(SPRITES_FILE)
	stage(texts, out, SPRITES_FILE, source,
		regex_replace(source, "%s(\\s*:)" % q, wanted + "$1").replace("\"%s/" % old, "\"%s/" % new),
		_rename_sprites(parsed(source), old, new))
	# The mount lines: weapon -> class.
	for path in LINE_FILES:
		source = FileAccess.get_file_as_string(path)
		var text := source
		var line := RegEx.create_from_string("(?m)(^line=\\{[^\\n]*?:\\s*)%s" % q)
		while line.search(text):
			text = line.sub(text, "$1" + wanted)
		stage(texts, out, path, source, text, _rename_lines(parsed(source), old, new))
	# races.cfg: classes a race can't take.
	source = FileAccess.get_file_as_string(RACES_FILE)
	var bans := source
	var ban := RegEx.create_from_string("(?m)(^banned=\\[[^\\n]*?)%s" % q)
	while ban.search(bans):
		bans = ban.sub(bans, "$1" + wanted)
	stage(texts, out, RACES_FILE, source, bans, _rename_bans(parsed(source), old, new))
	# Rosters.
	for path in roster_files():
		source = FileAccess.get_file_as_string(path)
		var text := regex_replace(source, "(\"(?:class|base_class)\"\\s*:\\s*)%s" % q, "$1" + wanted)
		var mounts := RegEx.create_from_string("(\"mounts\"\\s*:\\s*\\{[^{}]*?:\\s*)%s" % q)
		while mounts.search(text):
			text = mounts.sub(text, "$1" + wanted)
		stage(texts, out, path, source, text, _renamed_refs(parsed(source), old, new))
	# renames.cfg: old -> new, and earlier renames into old now lead to new.
	var renames := CfgDocument.open(RENAMES_FILE)
	var table := renames.values("classes")
	for key: String in table:
		if table[key] == old:
			renames.set_value("classes", key, new)
	renames.set_value("classes", new, null)
	renames.set_value("classes", old, new)
	texts[RENAMES_FILE] = renames.text()
	if not out.errors.is_empty():
		return out
	# classes.cfg itself (a copy of it on a dry run).
	var real := doc
	var was_dirty := dirty
	if dry_run:
		doc = CfgDocument.new()
		doc.path = real.path
		doc.parse(real.text())
	doc.rename_section(old, new)
	for id in ids():
		var c := get_entry(id)
		for field in ["promotes_to", "skips_to"]:
			if c.get(field, []).has(old):
				var list: Array = c[field]
				list[list.find(old)] = new
				set_field(id, field, list)
		if c.get("dismounts_to", "") == old:
			set_field(id, "dismounts_to", new)
	texts[CLASSES_FILE] = doc.text()
	if dry_run:
		doc = real
		dirty = was_dirty
		out.texts = texts
		out.mentions = mentions(old)
		return out
	for path: String in texts:
		write_file(path, texts[path])
		out.changed.append(path.trim_prefix("res://"))
	dirty = false
	if texts.has(SPRITES_FILE):
		for e in MapSpriteExporter.run():
			out.warnings.append("map sprite export: " + e)
	out.warnings.append_array(write_pot())
	out.mentions = mentions(old)
	return out


## Deletes class `id` (and its promotion bonus), saving pending changes too. Refused,
## with the reasons, while anything else uses it.
func delete(id: String) -> Array[String]:
	var blockers: Array[String] = references(id).filter(func(r: String) -> bool:
		return not r.begins_with("promotion_bonuses.cfg"))
	if not blockers.is_empty():
		return blockers
	var bonuses := CfgDocument.open(BONUSES_FILE)
	if bonuses.has_section(id):
		bonuses.remove_section(id)
		bonuses.save()
	doc.remove_section(id)
	save()
	return []


# --- Helpers --------------------------------------------------------------------------

func _sort_fields(id: String) -> void:
	doc.section_keys(id).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return FIELDS.find(a.key) < FIELDS.find(b.key) if FIELDS.has(a.key) and FIELDS.has(b.key) else FIELDS.has(a.key))


## Keeps `text` as `path`'s new text if, read back, it holds `expected`; else an error.
static func stage(texts: Dictionary, out: Dictionary, path: String, source: String, text: String, expected: Dictionary) -> void:
	if text == source:
		if parsed(source) != expected:
			out.errors.append("%s uses the class in a way the editor can't rename: edit it by hand." % path.trim_prefix("res://"))
		return
	if parsed(text) != expected:
		out.errors.append("%s: renaming changed more than the class name, so it was left alone: edit it by hand." % path.trim_prefix("res://"))
		return
	texts[path] = text


## A file's data: {section: {key: value}} ("" for keys outside sections).
static func parsed(text: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.parse(text) != OK:
		return {"__unreadable": true}
	var result := {}
	for section in config.get_sections():
		result[section] = {}
		for key in config.get_section_keys(section):
			result[section][key] = config.get_value(section, key)
	return result


static func _rename_section(data: Dictionary, old: String, new: String) -> Dictionary:
	var result := {}
	for section: String in data:
		result[new if section == old else section] = data[section]
	return result


static func _rename_lines(data: Dictionary, old: String, new: String) -> Dictionary:
	var result := data.duplicate(true)
	for section: String in result:
		var line: Dictionary = result[section].get("line", {})
		for w in line:
			if line[w] == old:
				line[w] = new
	return result


static func _rename_bans(data: Dictionary, old: String, new: String) -> Dictionary:
	var result := data.duplicate(true)
	for section: String in result:
		var banned: Array = result[section].get("banned", [])
		for i in banned.size():
			if banned[i] == old:
				banned[i] = new
	return result


static func _sprite_names(data: Dictionary) -> Array:
	var names := []
	for sheet: String in data.get("sheets", {}):
		names.append_array(data.sheets[sheet].get("sprites", {}).keys())
	return names


static func _rename_sprites(data: Dictionary, old: String, new: String) -> Dictionary:
	var result := data.duplicate(true)
	for sheet: String in result.get("sheets", {}):
		var sprites: Dictionary = result.sheets[sheet].get("sprites", {})
		var renamed := {}
		for sprite: String in sprites:
			var key := sprite
			if sprite == old or sprite.begins_with(old + "/"):
				key = new + sprite.substr(old.length())
			renamed[key] = sprites[sprite]
		if result.sheets[sheet].has("sprites"):
			result.sheets[sheet].sprites = renamed
	var necks: Dictionary = result.get("heads", {}).get("neck", {})
	for sprite: String in necks.keys():
		if sprite == old or sprite.begins_with(old + "/"):
			necks[new + sprite.substr(old.length())] = necks[sprite]
			necks.erase(sprite)
	# The heads' portrait pieces, keeping their order (the first listed head wins).
	if result.get("heads", {}).has("portrait"):
		var pieces := {}
		for sprite: String in result.heads.portrait:
			var key := new + sprite.substr(old.length()) if sprite == old or sprite.begins_with(old + "/") else sprite
			pieces[key] = result.heads.portrait[sprite]
		result.heads.portrait = pieces
	return result


## `value` with every roster use of class `old` changed to `new`.
static func _renamed_refs(value: Variant, old: String, new: String) -> Variant:
	if value is Dictionary:
		var out := {}
		for k in value:
			var v: Variant = value[k]
			if k is String and k in ["class", "base_class"] and v is String:
				out[k] = new if v == old else v
			elif k is String and k == "mounts" and v is Dictionary:
				var pairs := {}
				for f in v:
					pairs[f] = new if v[f] is String and v[f] == old else v[f]
				out[k] = pairs
			else:
				out[k] = _renamed_refs(v, old, new)
		return out
	if value is Array:
		return value.map(func(v): return _renamed_refs(v, old, new))
	return value


static func _count_refs(value: Variant, id: String) -> int:
	var count := 0
	if value is Dictionary:
		for k in value:
			if k is String and k in ["class", "base_class"] and value[k] is String and value[k] == id:
				count += 1
			elif k is String and k == "mounts" and value[k] is Dictionary:
				count += value[k].values().count(id)
			else:
				count += _count_refs(value[k], id)
	elif value is Array:
		for v in value:
			count += _count_refs(v, id)
	return count


static func regex_replace(text: String, pattern: String, replacement: String) -> String:
	return RegEx.create_from_string(pattern).sub(text, replacement, true)


static func escape(text: String) -> String:
	var out := ""
	for c in text:
		out += "\\" + c if "\\^$.|?*+()[]{}".contains(c) else c
	return out


static func write_file(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Writes locale/messages.pot again (tools/extract_strings.gd); returns any problem.
static func write_pot() -> Array[String]:
	var extractor = load("res://tools/extract_strings.gd")
	var f := FileAccess.open(extractor.OUTPUT, FileAccess.WRITE)
	if f == null:
		return ["couldn't write %s" % extractor.OUTPUT]
	f.store_string(extractor.to_pot(extractor.collect()))
	f.close()
	return []


static func files(dir: String, extensions: Array) -> Array[String]:
	var result: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if extensions.has(f.get_extension()):
			result.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		result.append_array(files(dir.path_join(sub), extensions))
	return result
