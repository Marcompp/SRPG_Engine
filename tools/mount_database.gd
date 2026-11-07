class_name MountDatabase
extends RefCounted
## The mount tables (data/mount_families.cfg, data/mount_species.cfg) for the database
## editor (tools/database_editor.tscn): read and change families and their variants,
## preview a variant merged with its family (Mounts.merge), check them, and rename or
## delete one everywhere the data uses it. Like ClassDatabase, it works on the files,
## keeping their comments: the game sees the changes when it next starts.
##
## Renaming a species changes, besides mount_species.cfg: every roster's mount
## ("species"), map_sprites.cfg's "Class/Species" sprites (then exports them again),
## renames.cfg [species] (so saved mounts follow) and locale/messages.pot. Renaming a
## family changes mount_families.cfg, its variants' "family", rosters' "mounts" keys
## and renames.cfg [families] (saved units' picked classes are kept by family). Each
## file is checked after its edit, as ClassDatabase does.

const FAMILIES_FILE := "res://data/mount_families.cfg"
const SPECIES_FILE := "res://data/mount_species.cfg"
## Every field (see Mounts), in the order a changed entry writes them.
const FAMILY_FIELDS: Array[String] = ["move", "tags", "mov", "exp_rate", "base", "growths", "caps", "skills", "line",
	"riders", "gender_ratio"]
const SPECIES_FIELDS: Array[String] = ["family", "move", "tags", "mov", "exp_rate", "base_change", "growth_change",
	"cap_change", "skills", "line", "riders", "gender_ratio", "colors", "description"]
const RIDER_RULES: Array[String] = ["refuse_tags", "require_tags", "tier", "gender"]
const TIERS: Array[String] = ["tier1", "promoted"]
## A species' color pool -> the ramps (map_sprite_ramps.cfg) its names come from.
const POOL_RAMPS := {"fur": "fur", "mane": "mane", "eye": "steed_eye", "hoof": "hoof"}

var families := CfgDocument.open(FAMILIES_FILE)
var species := CfgDocument.open(SPECIES_FILE)
## Changes not saved yet (renames and deletes save at once).
var dirty := false


func family_ids() -> Array[String]:
	return families.section_names()


func species_ids() -> Array[String]:
	return species.section_names()


func get_family(id: String) -> Dictionary:
	return families.values(id)


func get_species(id: String) -> Dictionary:
	return species.values(id)


## A species' family: its "family", or the family named like it.
func family_of(id: String) -> String:
	return get_species(id).get("family", id)


## The species of `family`, in file order.
func species_of(family: String) -> Array[String]:
	return species_ids().filter(func(s: String) -> bool: return family_of(s) == family)


## Every species merged with its family, as the game would load them now (unsaved
## changes included). A species of an unknown family is left out.
func merged() -> Dictionary:
	var fams := {}
	for f in family_ids():
		fams[f] = get_family(f)
	var variants := {}
	for s in species_ids():
		if fams.has(family_of(s)):
			variants[s] = get_species(s)
	return Mounts.merge(fams, variants)


## Sets a field of a family (`is_family`) or species; an empty value (null, "", [], {})
## removes it (a species then inherits it).
func set_field(is_family: bool, id: String, field: String, value: Variant) -> void:
	var doc := families if is_family else species
	var empty: bool = value == null or ((value is String or value is Array or value is Dictionary) and value.is_empty())
	if doc.values(id).get(field) == value and not empty:
		return
	doc.set_value(id, field, null if empty else value)
	_sort_fields(is_family, id)
	dirty = true


## Keeps an entry's fields in FAMILY_FIELDS / SPECIES_FIELDS order.
func _sort_fields(is_family: bool, id: String) -> void:
	var order := FAMILY_FIELDS if is_family else SPECIES_FIELDS
	(families if is_family else species).section_keys(id).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return order.find(a.key) < order.find(b.key) if order.has(a.key) and order.has(b.key) else order.has(a.key))


## Adds a family with horse-like defaults and a plain variant named like it.
func create_family(id: String) -> String:
	var problem := name_problem(id, true)
	if problem == "":
		problem = name_problem(id, false)
	if problem != "":
		return problem
	families.add_section(id)
	var horse := get_family("Horse")
	for field in ["move", "tags", "mov", "exp_rate", "base", "growths"]:
		if horse.has(field):
			families.set_value(id, field, horse[field])
	species.add_section(id)
	species.set_value(id, "description", "")
	dirty = true
	return ""


## Adds a variant of `family` after `after` (default: the family's last variant).
func create_species(id: String, family: String, after := "") -> String:
	var problem := name_problem(id, false)
	if problem != "":
		return problem
	var siblings := species_of(family)
	species.add_section(id, after if after != "" else (siblings[-1] if not siblings.is_empty() else ""))
	if id != family:
		species.set_value(id, "family", family)
	species.set_value(id, "description", "")
	dirty = true
	return ""


func duplicate_species(id: String, new_id: String) -> String:
	var problem := create_species(new_id, family_of(id), id)
	if problem != "":
		return problem
	var data := get_species(id)
	data["family"] = family_of(id)
	for field: String in data:
		species.set_value(new_id, field, data[field])
	return ""


func move(is_family: bool, id: String, by: int) -> void:
	(families if is_family else species).move_section(id, by)
	dirty = true


func save() -> Error:
	var err := families.save()
	if err == OK:
		err = species.save()
	if err == OK:
		dirty = false
	return err


## Why `id` can't be a new family (`is_family`) or species name, or "".
func name_problem(id: String, is_family: bool) -> String:
	if id.strip_edges() != id or id == "":
		return "A name can't be empty or start or end with a space."
	for c in ["[", "]", "\"", "=", ";", "/", "\\", "#", "-"]:
		if id.contains(c):
			return "A name can't contain %s." % c
	if (families if is_family else species).has_section(id):
		return "There's already a %s called %s." % ["family" if is_family else "species", id]
	return ""


# --- Checks ---------------------------------------------------------------------------

## Everything wrong with the tables: ["Name: problem"...].
func problems() -> Array[String]:
	var result: Array[String] = []
	var types := ClassDatabase.weapon_types()
	for f in family_ids():
		_check_entry(result, f, get_family(f), FAMILY_FIELDS, types)
		if species_of(f).is_empty():
			result.append("%s: a family with no species" % f)
	for s in species_ids():
		var v := get_species(s)
		_check_entry(result, s, v, SPECIES_FIELDS, types)
		var fam := family_of(s)
		if not families.has_section(fam):
			result.append("%s: unknown family %s" % [s, fam])
			continue
		var family_data := get_family(fam)
		for key in ["tags", "skills"]:
			for name: String in v.get(key, []):
				if name.begins_with("-") and not family_data.get(key, []).has(name.substr(1)):
					result.append("%s: removes %s, which %s doesn't have" % [s, name.substr(1), fam])
		for pool: String in v.get("colors", {}):
			if not POOL_RAMPS.has(pool):
				result.append("%s: unknown color pool %s" % [s, pool])
				continue
			for color: String in v.colors[pool]:
				if not MapSprites.RAMPS.get(POOL_RAMPS[pool], {}).has(color):
					result.append("%s: no %s ramp called %s" % [s, POOL_RAMPS[pool], color])
	var all := merged()
	for s: String in all:
		for key in ["base", "growths"]:
			for stat in Mounts.STATS + Mounts.POOLS:
				if not all[s].get(key, {}).has(stat):
					result.append("%s: no %s %s (its family should set every stat)" % [s, stat, key])
	return result


func _check_entry(result: Array[String], id: String, e: Dictionary, fields: Array[String], types: Array[String]) -> void:
	var say := func(text: String) -> void: result.append("%s: %s" % [id, text])
	for key: String in e:
		if not fields.has(key):
			say.call("unknown field \"%s\"" % key)
	if e.has("move") and not BattleMap.MOVE_TYPES.has(e.move):
		say.call("move must be one of %s" % ", ".join(BattleMap.MOVE_TYPES))
	for name: String in e.get("skills", []):
		if not Skills.DATA.has(name.trim_prefix("-")):
			say.call("unknown skill %s" % name.trim_prefix("-"))
	for key in ["base", "growths", "caps", "base_change", "growth_change", "cap_change"]:
		# HP and MP cap at the units' global caps, not per species.
		var known: Array = Mounts.STATS if key.begins_with("cap") else Mounts.STATS + Mounts.POOLS
		for stat in e.get(key, {}):
			if not known.has(stat):
				say.call("unknown stat %s in %s" % [stat, key])
			elif not e[key][stat] is int:
				say.call("%s %s must be a whole number" % [key, stat])
	if e.has("mov") and not (e.mov is int and e.mov > 0):
		say.call("MOV must be a whole number above 0")
	if e.has("exp_rate") and not ((e.exp_rate is float or e.exp_rate is int) and e.exp_rate > 0):
		say.call("exp_rate must be a number above 0")
	for w: String in e.get("line", {}):
		var target: String = e.line[w]
		if not types.has(w):
			say.call("line: no weapon is of type %s" % w)
		elif not Classes.DATA.has(target):
			say.call("line: %s riders become unknown class %s" % [w, target])
		elif not Classes.DATA[target].weapons.has(w):
			say.call("line: %s riders become %s, which can't wield %s" % [w, target, w])
	for rule: String in e.get("riders", {}):
		if not RIDER_RULES.has(rule):
			say.call("unknown rider rule %s" % rule)
	if e.get("riders", {}).has("tier") and not TIERS.has(e.riders.tier):
		say.call("riders: tier must be one of %s" % ", ".join(TIERS))
	for g in e.get("riders", {}).get("gender", []) + e.get("gender_ratio", {}).keys():
		if not Unit.GENDERS.has(g):
			say.call("unknown gender %s" % g)


# --- References -----------------------------------------------------------------------

## Where the data uses species or family `id`: ["file: what"...].
func references(id: String, is_family: bool) -> Array[String]:
	var result: Array[String] = []
	if is_family:
		for s in species_of(id):
			result.append("mount_species.cfg: %s is one" % s)
	else:
		for sprite in ClassDatabase._sprite_names(ClassDatabase.parsed(FileAccess.get_file_as_string(ClassDatabase.SPRITES_FILE))):
			if sprite.ends_with("/" + id):
				result.append("map_sprites.cfg: sprite %s" % sprite)
	for path in ClassDatabase.roster_files():
		var count := _count(ClassDatabase.parsed(FileAccess.get_file_as_string(path)), id, is_family)
		if count > 0:
			result.append("%s: %d roster unit(s)" % [path.trim_prefix("res://data/"), count])
	return result


static func _count(value: Variant, id: String, is_family: bool) -> int:
	var count := 0
	if value is Dictionary:
		for k in value:
			if not is_family and k is String and k == "species" and value[k] is String and value[k] == id:
				count += 1
			elif is_family and k is String and k == "mounts" and value[k] is Dictionary and value[k].has(id):
				count += 1
			else:
				count += _count(value[k], id, is_family)
	elif value is Array:
		for v in value:
			count += _count(v, id, is_family)
	return count


# --- Rename and delete ----------------------------------------------------------------

## Renames species or family `old` to `new` everywhere the data uses it, saving pending
## changes too. Returns what ClassDatabase.rename does (errors, changed, warnings,
## mentions, texts on a dry run).
func rename(old: String, new: String, is_family: bool, dry_run := false) -> Dictionary:
	var out := {"errors": [], "changed": [], "warnings": [], "mentions": [], "texts": {}}
	var problem := name_problem(new, is_family)
	if not (families if is_family else species).has_section(old):
		problem = "There's no %s called %s." % ["family" if is_family else "species", old]
	if problem != "":
		out.errors.append(problem)
		return out
	var texts := {}
	var q := "\"%s\"" % ClassDatabase.escape(old)
	var wanted := "\"" + new.c_escape() + "\""
	if not is_family:
		var source := FileAccess.get_file_as_string(ClassDatabase.SPRITES_FILE)
		ClassDatabase.stage(texts, out, ClassDatabase.SPRITES_FILE, source,
			ClassDatabase.regex_replace(source, "(\"[^\"/]+/)%s(\"\\s*:)" % ClassDatabase.escape(old), "$1%s$2" % new),
			_rename_sprite_species(ClassDatabase.parsed(source), old, new))
	for path in ClassDatabase.roster_files():
		var source := FileAccess.get_file_as_string(path)
		var text := source
		if is_family:
			var key := RegEx.create_from_string("(\"mounts\"\\s*:\\s*\\{[^{}]*?)%s(\\s*:)" % q)
			while key.search(text):
				text = key.sub(text, "$1" + wanted + "$2")
		else:
			text = ClassDatabase.regex_replace(text, "(\"species\"\\s*:\\s*)%s" % q, "$1" + wanted)
		ClassDatabase.stage(texts, out, path, source, text, _renamed(ClassDatabase.parsed(source), old, new, is_family))
	var renames := CfgDocument.open(ClassDatabase.RENAMES_FILE)
	var section := "families" if is_family else "species"
	var table := renames.values(section)
	for key: String in table:
		if table[key] == old:
			renames.set_value(section, key, new)
	renames.set_value(section, new, null)
	renames.set_value(section, old, new)
	texts[ClassDatabase.RENAMES_FILE] = renames.text()
	if not out.errors.is_empty():
		return out
	# The mount files themselves (copies on a dry run).
	var real := [families, species]
	var was_dirty := dirty
	if dry_run:
		families = _copy(families)
		species = _copy(species)
	if is_family:
		for s in species_ids():
			if family_of(s) == old:
				species.set_value(s, "family", new)
		families.rename_section(old, new)
	else:
		var implicit := family_of(old) == old and not get_species(old).has("family")
		species.rename_section(old, new)
		if implicit:
			# It was the plain variant named like its family: it names the family now.
			species.set_value(new, "family", old)
			_sort_fields(false, new)
	texts[FAMILIES_FILE] = families.text()
	texts[SPECIES_FILE] = species.text()
	if dry_run:
		families = real[0]
		species = real[1]
		dirty = was_dirty
		out.texts = texts
		out.mentions = ClassDatabase.new().mentions(old)
		return out
	for path: String in texts:
		ClassDatabase.write_file(path, texts[path])
		out.changed.append(path.trim_prefix("res://"))
	dirty = false
	if texts.has(ClassDatabase.SPRITES_FILE):
		for e in MapSpriteExporter.run():
			out.warnings.append("map sprite export: " + e)
	out.warnings.append_array(ClassDatabase.write_pot())
	out.mentions = ClassDatabase.new().mentions(old)
	return out


## Deletes a species or a family, saving pending changes too. Refused, with the
## reasons, while anything uses it (a family while it has species).
func delete(id: String, is_family: bool) -> Array[String]:
	var blockers := references(id, is_family)
	if not blockers.is_empty():
		return blockers
	(families if is_family else species).remove_section(id)
	save()
	return []


static func _copy(doc: CfgDocument) -> CfgDocument:
	var copy := CfgDocument.new()
	copy.path = doc.path
	copy.parse(doc.text())
	return copy


static func _rename_sprite_species(data: Dictionary, old: String, new: String) -> Dictionary:
	var result := data.duplicate(true)
	for sheet: String in result.get("sheets", {}):
		var sprites: Dictionary = result.sheets[sheet].get("sprites", {})
		var renamed := {}
		for sprite: String in sprites:
			renamed[sprite.trim_suffix("/" + old) + "/" + new if sprite.ends_with("/" + old) else sprite] = sprites[sprite]
		if result.sheets[sheet].has("sprites"):
			result.sheets[sheet].sprites = renamed
	return result


## `value` with every roster use of species (or family) `old` changed to `new`.
static func _renamed(value: Variant, old: String, new: String, is_family: bool) -> Variant:
	if value is Dictionary:
		var out := {}
		for k in value:
			var v: Variant = value[k]
			if not is_family and k is String and k == "species" and v is String:
				out[k] = new if v == old else v
			elif is_family and k is String and k == "mounts" and v is Dictionary:
				var pairs := {}
				for f in v:
					pairs[new if f == old else f] = v[f]
				out[k] = pairs
			else:
				out[k] = _renamed(v, old, new, is_family)
		return out
	if value is Array:
		return value.map(func(v): return _renamed(v, old, new, is_family))
	return value
