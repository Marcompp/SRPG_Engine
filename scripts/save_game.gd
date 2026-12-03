class_name SaveGame
extends RefCounted
## Suspend data: one battle in progress, saved mid player phase and resumed from
## the title screen. Units are saved generically (every script variable), so new
## Unit fields are saved without touching this file. Exceptions:
##   - computed properties (getters over other fields) are listed in Unit.SAVE_SKIP;
##   - references to other units (carrying, passengers...) are saved as unit ids.

## 2: fired events are saved by id (see EventScript), not by index.
const VERSION := 2
## Tests point this elsewhere so they never touch a real suspend.
static var path := "user://suspend.save"


static func has_suspend() -> bool:
	return FileAccess.file_exists(path)


## `snapshot`: capture(battle, false) taken just now, if there is one (the turn's
## rewind point), so a crowded map isn't captured twice in a row.
static func write_suspend(battle: Battle, snapshot := {}) -> void:
	var data: Dictionary
	if snapshot.is_empty():
		data = capture(battle)
	else:
		data = snapshot.duplicate()  # the history holds the snapshot itself: left untouched
		data["history"] = battle.turn_history.duplicate()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(data)


static func read_suspend() -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data = file.get_var()
	if not data is Dictionary or data.get("version", 0) != VERSION:
		return {}
	return data


static func delete_suspend() -> void:
	if has_suspend():
		DirAccess.remove_absolute(path)


# --- Capture / restore ----------------------------------------------------------

## Everything needed to rebuild the battle at the current point of the player phase.
## `with_history`: include the turn rewind snapshots (themselves captured without).
static func capture(battle: Battle, with_history := true) -> Dictionary:
	var all: Array[Unit] = battle.all_units()
	var ids := {}
	for i in all.size():
		ids[all[i]] = i
	var units := []
	for u in all:
		units.append(unit_to_dict(u, ids))
	var data := {
		"version": VERSION,
		"level": Levels.selected,
		"campaign": Campaign.active,
		"campaign_id": Campaign.id,
		"turn": battle.turn,
		"grid": _encode(battle.map.grid, ids),
		"tile_hp": battle.map.tile_hp.duplicate(),
		"objects": _encode(battle.map.objects, ids),
		"danger_on": battle.danger_on,
		"marked": _encode(battle.marked, ids),
		"lent": _encode(battle.lent, ids),
		"campaign_deaths": _encode(battle.campaign_deaths, ids),
		"fallen_names": battle.fallen_names.duplicate(),
		"units": units,
		"rewinds_left": battle.rewinds_left,
		"events_fired": battle.events.fired.duplicate(),
		"event_flags": battle.events.flags.duplicate(),
		"event_campaign_flags": battle.events.campaign_flags.duplicate(true),
		"event_rest_changes": battle.events.rest_changes.duplicate(),
		"event_themes": battle.events.themes.duplicate(),
		"relations": Factions.to_save(),
		"gold": battle.gold,
		"stable_arrivals": battle.stable_arrivals.duplicate(true),
	}
	if with_history:
		data["history"] = battle.turn_history.duplicate()
	return data


## Rebuilds the battle from capture() data: terrain, then every unit (two passes, so
## references between units resolve), then battle-level state.
static func restore(battle: Battle, data: Dictionary) -> void:
	battle.map.load_layout(data.grid, Levels.get_level(data.level).get("tile_hp", {}))
	battle.map.tile_hp = data.get("tile_hp", battle.map.tile_hp)
	migrate_objects(data.objects)
	battle.map.load_objects(data.objects, Objectives.of(Levels.get_level(data.level)))
	battle.turn = data.turn
	battle.campaign_deaths.assign(data.campaign_deaths)
	battle.fallen_names.assign(data.get("fallen_names", []))
	battle.stable_arrivals.assign(data.get("stable_arrivals", []))
	for m: Dictionary in battle.stable_arrivals:
		migrate_mount(m)
	var all: Array[Unit] = []
	for entry in data.units:
		var u := Unit.new()
		u.name = entry.unit_name
		battle.units_root.add_child(u)
		all.append(u)
	for i in all.size():
		_apply(all[i], data.units[i], all)
		if not data.units[i].has("portrait"):  # from before portraits
			var u := all[i]
			u.portrait = Portraits.for_unit(null, u.race, u.gender, u.colors, "" if u.generic else u.unit_name,
				u.unit_class, Factions.KEYS[u.team])
		if not data.units[i].has("head"):  # from before heads: its portrait's, else its class's
			all[i].head = MapSprites.starting_head(all[i].portrait, all[i].unit_class, all[i].mount.get("species", ""))
	battle.danger_on = data.danger_on
	battle.marked.assign(_decode(data.marked, all))
	battle.lent.assign(_decode(data.get("lent", []), all))
	battle.rewinds_left = data.get("rewinds_left", battle.rewinds_left)
	battle.events.fired = data.get("events_fired", []).duplicate()
	battle.events.flags = data.get("event_flags", {}).duplicate()
	battle.events.campaign_flags = data.get("event_campaign_flags", battle.events.campaign_flags).duplicate(true)
	battle.events.rest_changes = data.get("event_rest_changes", {}).duplicate()
	battle.events.themes = data.get("event_themes", {}).duplicate()
	battle.events.refresh_flag_states()
	battle.gold = data.get("gold", battle.gold)
	if data.has("relations"):
		Factions.from_save(data.relations)
	else:
		Factions.reset(Levels.get_level(data.level))
	if data.has("history"):
		battle.turn_history = data.history.duplicate()


## One unit as plain data. References to other units become ids from `ids`
## (unknown ones, e.g. when saving a single unit, become -1, i.e. null).
static func unit_to_dict(u: Unit, ids := {}) -> Dictionary:
	var data := {}
	for name in saved_properties(u):
		data[name] = _encode(u.get(name), ids)
	return data


## A new Unit (not yet in the tree) from unit_to_dict() data.
static func unit_from_dict(data: Dictionary) -> Unit:
	var u := Unit.new()
	u.name = data.unit_name
	_apply(u, data, [])
	_migrate_mount(u)
	if not Races.COLOR_KEYS.all(func(k): return u.colors.has(k)):
		u.colors = Races.roll_colors(u.race, u.colors)
	# From before portraits: it rolls its own, once.
	if not data.has("portrait"):
		u.portrait = Portraits.for_unit(null, u.race, u.gender, u.colors, "" if u.generic else u.unit_name,
				u.unit_class, Factions.KEYS[u.team])
	# From before heads: its portrait's, else its class's, once.
	if not data.has("head"):
		u.head = MapSprites.starting_head(u.portrait, u.unit_class, u.mount.get("species", ""))
	return u


## Older mount records: a renamed species takes its new name (Mounts.current_species);
## one from before mounts had HP and MP gets its species' average for its level, and
## one from before traits gets neutral ones;
## one from before colors (or before a color key, like hooves) rolls the ones it's
## missing (the unit's, like wings, are rolled in unit_from_dict).
static func migrate_mount(record: Dictionary) -> void:
	if record.is_empty():
		return
	record["species"] = Mounts.current_species(record.species)
	for s in Mounts.POOLS:
		if not record.stats.has(s):
			record.stats[s] = Mounts.average_stat(record.species, s, record.level)
			record.growths[s] = Mounts.species_data(record.species).growths.get(s, 0)
	# From before traits: an unremarkable one, since its stats are already set.
	if not record.has("traits"):
		record["traits"] = {"aptitude": {}, "talent": 0, "potential": 0}
	if not Mounts.COLOR_KEYS.all(func(k): return record.get("colors", {}).has(k)):
		record["colors"] = Mounts.roll_colors(record.species, record.get("colors", {}))


## Saves from before mounts: units on a mounted class (or the old Flier/Whitewing)
## become their foot class riding a fresh mount, keeping their effective stats.
const _OLD_MOUNTED := {"Equestrian": ["Swordsman", "Horse"], "Cavalry": ["Footman", "Horse"],
	"Nomad": ["Archer", "Horse"], "Gendarme": ["Swordsmaster", "Horse"], "Hussar": ["Marksman", "Horse"],
	"Flier": ["Footman", "Pegasus"], "Whitewing": ["Hoplite", "Pegasus"]}


## Renamed classes and mount families take their new names (Classes.current_id,
## Mounts.current_family). Saves from before base classes and branches rebuild them
## from the unit's foot class, then ride again as whatever that gives now. A mount it can't ride any more is left in the unit's
## "lost_mount" meta (Campaign.load_save stables it).
static func _migrate_classes(u: Unit, data: Dictionary) -> void:
	for table: Dictionary in [u.branches, u.mount_classes]:
		for family: String in table.keys():
			var now := family if family == "foot" else Mounts.current_family(family)
			if now != family:
				table[now] = table[family]
				table.erase(family)
	u.unit_class = Classes.current_id(u.unit_class)
	u.transformed_from = Classes.current_id(u.transformed_from) if u.transformed_from != "" else ""
	u.base_class = Classes.current_id(u.base_class)
	if u.head != "":  # a sprite's name: "Class" or "Class/Species"
		var head_parts := u.head.split("/")
		head_parts[0] = Classes.current_id(head_parts[0])
		u.head = "/".join(head_parts)
	for config in u.branches:
		u.branches[config] = Classes.current_id(u.branches[config])
	if data.has("base_class") or not Classes.DATA.has(u.unit_class):
		return
	var foot := Classes.current_id(data.get("foot_class", "")) if not u.mount.is_empty() else u.unit_class
	if not Classes.DATA.has(foot) or Classes.is_mounted(foot):
		return  # a mounted class with no mount: see _migrate_mount
	var record := u.mount
	u.mount = {}
	u.set_class(foot)
	if record.is_empty():
		return
	if u.ride_problem(record.species) == "":
		u.mount_up(record)
	else:
		u.set_meta("lost_mount", record)


## Renamed items, spells and skills (data/renames.cfg) take their new names, in a
## saved unit's data (before it's applied: its items and skills are looked up then).
static func _migrate_names(data: Dictionary) -> void:
	if data.has("items"):
		data.items = data.items.map(Items.migrate)
	if data.has("spells"):
		data.spells = data.spells.map(Spells.current_id)
	for key in ["personal_skills", "learned", "temporary_skills"]:
		if data.has(key):
			data[key] = data[key].map(Skills.current_id)
	for key: String in ["spell_table", "learn_table"]:
		var rename := Spells.current_id if key == "spell_table" else Skills.current_id
		for level in data.get(key, {}):
			data[key][level] = rename.call(data[key][level])


## Map objects' items (chests, shop stock) and steeds (ranch stock) under their current
## names.
static func migrate_objects(objects: Array) -> void:
	for o: Dictionary in objects:
		if o.has("item"):
			o.item = Items.current_id(o.item)
		if o.get("type", "") == "ranch":
			for offer: Dictionary in o.get("stock", []):
				migrate_mount(offer.mount)
		elif o.has("stock"):
			o.stock = o.stock.map(func(e: Variant) -> Variant:
				return Items.current_id(e) if e is String else e.merged({"item": Items.current_id(e.item)}, true))


static func _migrate_mount(u: Unit) -> void:
	# The old ids, as they're called now (renames ran first, in _migrate_classes).
	var old := ""
	for id: String in _OLD_MOUNTED:
		if Classes.current_id(id) == u.unit_class:
			old = id
	if not u.mount.is_empty() or old == "":
		return
	var foot := Classes.current_id(_OLD_MOUNTED[old][0])
	var species := Mounts.current_species(_OLD_MOUNTED[old][1])
	var genders: Array = Mounts.species_data(species).riders.get("gender", [])
	if not genders.is_empty() and not genders.has(u.gender):
		u.gender = genders[0]  # pegasi took any rider back then
	var record := Mounts.generate(species, maxi(1, u.level / 2))
	for s in Mounts.STATS:
		var prop: String = Experience.STATS[s]
		u.set(prop, clampi(2 * (u.get(prop) - record.stats[s]), 0, 20))
	u.unit_class = foot
	u.set_class(foot)
	u.mount_up(record)


static func _apply(u: Unit, data: Dictionary, all: Array[Unit]) -> void:
	_migrate_names(data)
	for name in data:
		_set_property(u, name, _decode(data[name], all))
	migrate_mount(u.mount)
	_migrate_classes(u, data)
	# Saves from before total levels were counted.
	if u.total_level == 0:
		u.start_counting_levels()
	u.set_cell(u.cell)
	u.visible = u.carried_by == null and not u.escaped
	u.queue_redraw()


## Script variables worth saving: everything except computed properties.
static func saved_properties(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for p in u.get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not Unit.SAVE_SKIP.has(p.name):
			result.append(p.name)
	return result


static func _set_property(u: Unit, name: String, value: Variant) -> void:
	var current: Variant = u.get(name)
	if current is Array and value is Array:
		current.assign(value)  # keeps typed arrays (Array[String]...) typed
	else:
		u.set(name, value)


## Units become {"__unit": id}; containers are copied (untyped) recursively.
static func _encode(value: Variant, ids: Dictionary) -> Variant:
	if value is Unit:
		return {"__unit": ids.get(value, -1)}
	if value is Array:
		var out := []
		for v in value:
			out.append(_encode(v, ids))
		return out
	if value is Dictionary:
		var out := {}
		for k in value:
			out[k] = _encode(value[k], ids)
		return out
	return value


static func _decode(value: Variant, all: Array[Unit]) -> Variant:
	if value is Dictionary and value.size() == 1 and value.has("__unit"):
		return all[value.__unit] if value.__unit >= 0 and value.__unit < all.size() else null
	if value is Array:
		var out := []
		for v in value:
			out.append(_decode(v, all))
		return out
	if value is Dictionary:
		var out := {}
		for k in value:
			out[k] = _decode(value[k], all)
		return out
	return value
