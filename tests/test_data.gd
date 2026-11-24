extends "res://tests/test_base.gd"
## The data files (data/*.cfg, read by GameData): how they load, and that every name
## one file uses for another's entries (skills, items, statuses, classes...) exists.


func test_data_loads_like_constants() -> void:
	check(Weapons.DATA.is_read_only(), "tables are read-only")
	check(Weapons.DATA["Cheap Bow"].is_read_only() and Weapons.DATA["Cheap Bow"].effective.is_read_only(),
		"down to their nested values")
	check(Levels.DATA["river_crossing"].players[0].is_read_only(), "maps too")
	check(Statuses.DATA["Poison"].color is Color and BattleMap.TERRAIN["."].color is Color, "hex colors load as Colors")
	check(Classes.DATA["Swordsman"].learn.has(10), "int keys stay ints")
	check(typeof(Weapons.DATA["Cheap Sword"].mt) == TYPE_INT and typeof(BattleMap.TERRAIN["="].cost["*"]) == TYPE_FLOAT,
		"ints stay ints and floats stay floats")
	check(Levels.DATA["river_crossing"].players[0].cell is Vector2i, "cells load as Vector2i")
	check_eq(Levels.DATA.keys(), Array(Levels.ORDER), "maps load in index order")
	check_eq(Chapters.DATA.keys().slice(0, Chapters.ORDER.size()), Array(Chapters.ORDER),
		"the first campaign's chapters load in its order")
	for campaign: String in Chapters.CAMPAIGNS:
		var info: Dictionary = Chapters.CAMPAIGNS[campaign]
		check(info.has("name") and not info.chapters.is_empty(), "campaign %s: a name and chapters" % campaign)
		for key: String in info:
			check(key in ["name", "description", "chapters", "start_gold", "ranch"] or Campaign.RULES.has(key),
				"campaign %s: unknown key %s" % [campaign, key])
		for species: String in info.get("ranch", {}).get("random", {}).get("species", []):
			check(Mounts.SPECIES.has(species), "campaign %s: ranch species %s exists" % [campaign, species])
		for chapter: String in info.chapters:
			for species: String in Levels.get_level(chapter).get("ranch", {}).get("random", {}).get("species", []):
				check(Mounts.SPECIES.has(species), "chapter %s: ranch species %s exists" % [chapter, species])
		for key: String in Campaign.RULE_VALUES:
			check(Campaign.RULE_VALUES[key].has(Campaign.rule(key, campaign)), "campaign %s: a known %s rule" % [campaign, key])
		_check_campaign_levels(campaign)
		var branches: Variant = Campaign.rule("promotion_branches", campaign)
		check(branches is int and branches >= 1, "campaign %s: promotion_branches is a number from 1" % campaign)
		for c: String in Campaign.rule("unavailable_classes", campaign):
			check(Classes.DATA.has(c), "campaign %s: unavailable class %s exists" % [campaign, c])
		for chapter: String in info.chapters:
			check(Chapters.DATA.has(chapter) and not Levels.DATA.has(chapter),
				"campaign %s: chapter %s loads, and isn't also a test map's id" % [campaign, chapter])
		# An army without a Lord (Objectives.has_lord) can't Seize, Escape or be caught.
		var joiners := []
		for chapter: String in info.chapters:
			joiners.append_array(Chapters.DATA[chapter].get("recruits", []))
			joiners.append_array(Chapters.DATA[chapter].get("event_units", {}).values())
		if not joiners.any(func(d): return d.get("lord", false)):
			for chapter: String in info.chapters:
				var obj := Objectives.of(Chapters.DATA[chapter])
				check(not ["seize", "escape"].has(obj.type) and not obj.has("caught_by"),
					"campaign %s has no Lord: chapter %s can't need one" % [campaign, chapter])


## A campaign's stat and level rules (Campaign.RULES): known tiers, and nothing set
## above the level cap it needs reaching under (a promotion level, a learned skill).
func _check_campaign_levels(campaign: String) -> void:
	var caps: Dictionary = Campaign.rule("level_caps", campaign)
	var promotion: Dictionary = Campaign.rule("promotion_levels", campaign)
	var moves: Dictionary = Campaign.rule("learn_levels", campaign)
	var luck: Variant = Campaign.rule("luck_cap", campaign)
	var mp: Variant = Campaign.rule("mp_cap", campaign)
	check(Campaign.rule("uniform_cap", campaign) is int and (luck == null or luck is int) and (mp == null or mp is int),
		"campaign %s: stat caps are numbers" % campaign)
	for key: String in caps.keys() + moves.keys():
		check(Classes.TIERS.has(key), "campaign %s: unknown tier %s" % [campaign, key])
	check(promotion.keys().all(func(k): return k in ["trainee", "skip", "tier1"]),
		"campaign %s: promotion levels are trainee, skip and tier1" % campaign)
	check(promotion.trainee <= caps.trainee and promotion.skip <= caps.trainee and promotion.tier1 <= caps.tier1,
		"campaign %s: every promotion level is reachable" % campaign)
	for id: String in Classes.DATA:
		var tier := Classes.tier(id)
		var table: Dictionary = Classes.DATA[id].get("learn", {})
		var levels: Array = table.keys().map(func(lv): return moves.get(tier, {}).get(lv, lv))
		check(levels.all(func(lv): return lv >= 1 and lv <= caps[tier]),
			"campaign %s: class %s learns its skills by its level cap" % [campaign, id])
		check(levels.all(func(lv): return levels.count(lv) == 1),
			"campaign %s: class %s learns one skill per level" % [campaign, id])


## Generic is the rule for roster units off the player's side (Unit.roster_generic), and
## a generic answers to no name, so a unit a map's events look up by name ("talk",
## "@move", "alive") or its objective names ("protect") must be a character: "generic":
## false. A speaker may be a generic
## on purpose ("generic": true: the line shows the bare label), but not by default.
func test_units_events_name_are_characters() -> void:
	var ids: Array = Levels.DATA.keys() + Chapters.DATA.keys()
	for id: String in ids:
		var level := Levels.get_level(id)
		# name -> whether every entry by that name is generic (one character answers),
		# and whether any of them is generic only by default.
		var generic := {}
		var by_default := {}
		var note := func(entry: Dictionary, team: Unit.Team, guest := false) -> void:
			var n: String = entry.get("name", "")
			generic[n] = generic.get(n, true) and Unit.roster_generic(entry, team, guest)
			by_default[n] = by_default.get(n, false) or not entry.has("generic")
		for roster: String in Factions.ROSTERS:
			for entry: Dictionary in level.get(roster, []):
				note.call(entry, Factions.ROSTERS[roster])
		for entry: Dictionary in level.get("guests", []):
			note.call(entry, Unit.Team.PLAYER, true)
		for entry: Dictionary in level.get("recruits", []):
			note.call(entry, Unit.Team.PLAYER)
		var spawned: Array = []
		for wave: Dictionary in level.get("reinforcements", []):
			spawned.append_array(wave.units)
		for group: Array in level.get("groups", {}).values():
			spawned.append_array(group)
		for n: String in level.get("event_units", {}):
			spawned.append(level.event_units[n].merged({"name": n}))
		for entry: Dictionary in spawned:
			note.call(entry, maxi(Factions.from_key(entry.get("team", "enemy")), 0) as Unit.Team)
		var events := EventScript.load_file(BattleEvents.EVENTS_DIR + id + ".txt")
		events.append_array(EventScript.from_data(level.get("events", [])))
		var looked_up := EventScript.unit_names(events, false)
		var objective: Dictionary = level.get("objective", {})
		looked_up.append_array(objective.get("protect", []))
		for n: String in [objective.get("boss", ""), objective.get("getaway", {}).get("unit", "")]:
			if n != "":
				looked_up.append(n)
		for n in EventScript.unit_names(events) + looked_up:
			check(not generic.get(n, false) or not (looked_up.has(n) or by_default[n]),
				"%s: its events name %s, a generic (give it \"generic\": false)" % [id, n])


## Mounted classes whose dismounts_to lacks some of their weapons, for want of a foot
## class with them all. Each must stay needed: see test_unhorsed_classes_keep_weapons.
const DISMOUNT_STOPGAPS: Array[String] = ["Sagittary", "Alpha"]  # sword + bow: Marksman until a foot class exists


func test_unhorsed_classes_keep_weapons() -> void:
	# Unhorsed with no foot branch (Unit.dismount), a rider becomes the closest foot
	# class by weapons: one with all of its mounted class's, so its inventory stays usable.
	var candidates: Array = Classes.DATA.keys().filter(func(id: String) -> bool:
		var c: Dictionary = Classes.DATA[id]
		return c.get("promoted", false) and not Classes.is_mounted(id) and c.get("rides", true) \
			and c.move != "heavy" and not c.get("tags", []).has("heavy"))
	var covers := func(foot: String, weapons: Array) -> bool:
		return weapons.all(func(w: String) -> bool: return Classes.DATA[foot].weapons.has(w))
	for id: String in Classes.DATA:
		var c: Dictionary = Classes.DATA[id]
		if not Classes.is_mounted(id) or not c.get("promoted", false):
			continue
		var to: String = c.get("dismounts_to", "")
		check(candidates.has(to), "%s: dismounts to a promoted, light foot class that rides (%s)" % [id, to])
		if not candidates.has(to):
			continue
		if DISMOUNT_STOPGAPS.has(id):
			var better: Array = candidates.filter(func(f: String) -> bool: return covers.call(f, c.weapons))
			check(better.is_empty(), "%s: %s now has all its weapons; replace the stopgap %s and drop it from DISMOUNT_STOPGAPS"
				% [id, ", ".join(better), to])
		else:
			check(covers.call(to, c.weapons), "%s: %s has all its weapons %s" % [id, to, c.weapons])
	for id in DISMOUNT_STOPGAPS:
		check(Classes.DATA.has(id), "DISMOUNT_STOPGAPS: %s is a class" % id)


func test_bows_hit_fliers_hard() -> void:
	# Regression: Ragefest's new bows (Fine, Lethal, Short, Gaiden) weren't effective
	# against fliers, so Tabitha took plain damage from archers.
	for w_name: String in Weapons.DATA:
		var w: Dictionary = Weapons.DATA[w_name]
		if w.type == "bow":
			check(Array(w.get("effective", [])).has("flying"), "%s is effective against fliers" % w_name)


func test_data_references_exist() -> void:
	var skill := func(name: String, where: String) -> void:
		check(Skills.DATA.has(name), "%s: unknown skill %s" % [where, name])
	var item := func(name: String, where: String) -> void:
		check(Weapons.DATA.has(name) or Items.CONSUMABLES.has(name), "%s: unknown item %s" % [where, name])
	var status := func(name: String, where: String) -> void:
		check(Statuses.DATA.has(name), "%s: unknown status %s" % [where, name])
	for id: String in Classes.DATA:
		var c: Dictionary = Classes.DATA[id]
		for s: String in c.get("skills", []) + c.get("learn", {}).values():
			skill.call(s, "class " + id)
	for id: String in Classes.DATA:
		var icon: String = Classes.DATA[id].get("icon", "")
		check(icon == "" or ClassIcon.ICONS.has(icon), "class %s: unknown icon %s" % [id, icon])
	for id: String in ClassIcon.ICONS:
		var rows: Array = ClassIcon.ICONS[id].pixels
		check(rows.all(func(r: String) -> bool: return r.length() == rows[0].length() \
			and r.replace("#", "").replace(".", "") == ""), "icon %s: equal rows of # and ." % id)
	for id: String in Races.DATA:
		var r: Dictionary = Races.DATA[id]
		for s: String in r.get("skills", []):
			skill.call(s, "race " + id)
		for ban: String in r.get("banned", []):
			check(ban == "mounted" or BattleMap.MOVE_TYPES.has(ban) or Classes.DATA.has(ban), "race %s: unknown ban %s" % [id, ban])
		for m: String in r.get("only", []):
			check(BattleMap.MOVE_TYPES.has(m), "race %s: unknown move type %s" % [id, m])
		for key: String in r.get("caps", {}).keys() + r.get("growths", {}).keys():
			check(Experience.STATS.has(key), "race %s: unknown stat %s" % [id, key])
		for g: String in r.get("gender_ratio", {}):
			check(Unit.GENDERS.has(g), "race %s: unknown gender %s" % [id, g])
		for key: String in r:
			check(key in ["tags", "skills", "banned", "only", "caps", "growths", "gender_ratio",
				"colors", "description"], "race %s: unknown key %s" % [id, key])
	for id: String in Weapons.DATA:
		var w: Dictionary = Weapons.DATA[id]
		for s: String in w.get("skills", []):
			skill.call(s, "weapon " + id)
		if w.has("inflict"):
			status.call(w.inflict.status, "weapon " + id)
	for id: String in Items.CONSUMABLES:
		var it: Dictionary = Items.CONSUMABLES[id]
		for s: String in it.get("skills", []) + ([it.skill] if it.has("skill") else []):
			skill.call(s, "item " + id)
		if it.has("cures"):
			status.call(it.cures, "item " + id)
		if it.has("spell"):
			check(Spells.DATA.has(it.spell), "item %s: unknown spell %s" % [id, it.spell])
	for id: String in Spells.DATA:
		var sp: Dictionary = Spells.DATA[id]
		if sp.has("inflict"):
			status.call(sp.inflict.status, "spell " + id)
		if sp.has("terraform"):
			check(BattleMap.TERRAIN.has(sp.terraform), "spell %s: unknown terrain %s" % [id, sp.terraform])
	for id: String in Items.PRICES:
		item.call(id, "prices")
	for id: String in Ranch.PRICES:
		check(Mounts.SPECIES.has(id) or Mounts.FAMILIES.has(id), "mount price: %s is a species or family" % id)
	for id: String in Shop.DEFAULT_STOCK:
		check(Items.cost(id) > 0, "default shop stock: %s has a price" % id)
	for species: String in Mounts.SPECIES:
		var sp: Dictionary = Mounts.species_data(species)
		for key: String in sp:
			check(key in ["family", "move", "tags", "skills", "mov", "exp_rate", "base", "growths", "caps", "cap_change", "line",
				"riders", "gender_ratio", "colors", "description"], "mount species %s: unknown key %s" % [species, key])
		for g: String in sp.get("gender_ratio", {}):
			check(Unit.GENDERS.has(g), "mount species %s: unknown gender %s" % [species, g])
		for s: String in sp.get("skills", []):
			skill.call(s, "mount species " + species)
		check(BattleMap.MOVE_TYPES.has(sp.move), "mount species %s: unknown move type %s" % [species, sp.move])
		for rule: String in sp.riders:
			check(rule in ["refuse_tags", "require_tags", "tier", "gender"], "mount species %s: unknown rider rule %s" % [species, rule])
	# MOV is the class's (Classes "mov"): a unit that moves more or less does it by a skill.
	for dir in ["res://data/levels/", "res://data/campaigns/"]:
		for path in _cfg_files(dir):
			check(not FileAccess.get_file_as_string(path).contains("\"mov\":"), "%s: a unit sets its own MOV" % path)
	for id: String in Classes.DATA:
		var c: Dictionary = Classes.DATA[id]
		for key: String in c:
			check(key in ["icon", "weapons", "move", "mov", "tags", "abilities", "skills", "learn", "learn_spells",
				"capacity", "promoted", "trainee", "creature", "rides", "promotes_to", "skips_to", "dismounts_to", "caps"],
				"class %s: unknown key %s" % [id, key])
		for p: String in Classes.promotions(id):
			check(Classes.DATA.has(p), "class %s: promotes to unknown class %s" % [id, p])
		# Class caps (docs/classes.md): STR, INT, DEX, AGI and DEF, from 20 to 30; HP, MP
		# and LCK are the campaign's.
		var caps: Dictionary = c.get("caps", {})
		for stat: String in caps:
			check(stat in ["str", "int", "dex", "agi", "def"] and caps[stat] >= 20 and caps[stat] <= 30,
				"class %s: a %s cap of 20 to 30" % [id, stat])
			# A rider's stats are halved: an odd cap would waste its last point.
			check(not Classes.is_mounted(id) or caps[stat] % 2 == 0, "mounted class %s: an even %s cap" % [id, stat])
	for old: String in Classes.RENAMED:
		check(not Classes.DATA.has(old), "renames: %s is a class again" % old)
		check(Classes.DATA.has(Classes.current_id(old)), "renames: %s leads to a class" % old)
	for old: String in Items.RENAMED:
		var now := Items.current_id(old)
		check(now != old and (Weapons.DATA.has(now) or Items.CONSUMABLES.has(now)), "renames: %s leads to an item" % old)
	for old: String in Spells.RENAMED:
		check(Spells.current_id(old) != old and Spells.DATA.has(Spells.current_id(old)), "renames: %s leads to a spell" % old)
	for old: String in Skills.RENAMED:
		check(Skills.current_id(old) != old and Skills.DATA.has(Skills.current_id(old)), "renames: %s leads to a skill" % old)
	for key: String in BattleMap.TERRAIN:
		var t: Dictionary = BattleMap.TERRAIN[key]
		for m: String in t.cost:
			check(m == "*" or BattleMap.MOVE_TYPES.has(m), "terrain %s: unknown move type %s" % [key, m])
		if t.has("breakable"):
			check(BattleMap.TERRAIN.has(t.breakable.becomes), "terrain %s: becomes unknown terrain" % key)
	for preset: String in AIProfiles.PRESETS:
		for k: String in AIProfiles.PRESETS[preset]:
			check(AIProfiles.DEFAULTS.has(k), "AI preset %s: unknown setting %s" % [preset, k])
	for id: String in Levels.DATA.keys() + Chapters.DATA.keys():
		_check_map(id, skill, item)


## A map's rosters (every side, recruits, reinforcements) and objects.
func _check_map(id: String, skill: Callable, item: Callable) -> void:
	var level := Levels.get_level(id)
	var roster: Array = level.get("recruits", [])
	for key: String in Factions.ROSTERS:
		roster += level.get(key, [])
	for wave: Dictionary in level.get("reinforcements", []):
		roster += wave.units
	roster += level.get("event_units", {}).values()
	for group: Array in level.get("groups", {}).values():
		roster += group
	for u: Dictionary in roster:
		var where := "%s: %s" % [id, u.get("name", "?")]
		for it: String in u.get("items", []):
			item.call(it, where)
		for sp: String in u.get("spells", []) + u.get("learn_spells", {}).values():
			check(Spells.DATA.has(sp), "%s: unknown spell %s" % [where, sp])
		for s: String in u.get("skills", []):
			skill.call(s, where)
		if u.has("ai") and u.ai.has("preset"):
			check(AIProfiles.PRESETS.has(u.ai.preset), "%s: unknown AI preset %s" % [where, u.ai.preset])
		for key: String in u.get("colors", {}):
			var role: String = {"eye": "eye_l"}.get(key, key)
			check(Races.COLOR_KEYS.has(role) and MapSprites.RAMPS[role].has(u.colors[key]),
				"%s: color %s %s has a ramp" % [where, key, u.colors[key]])
		for family: String in u.get("mounts", {}):
			check(Mounts.FAMILIES.has(family), "%s: unknown mount family %s in \"mounts\"" % [where, family])
		if u.has("mount"):
			check(Mounts.SPECIES.has(u.mount.species), "%s: unknown mount species" % where)
			for key: String in u.mount.get("colors", {}):
				var role: String = {"eye": "steed_eye"}.get(key, key)
				check(Mounts.COLOR_KEYS.has(key) and MapSprites.RAMPS[role].has(u.mount.colors[key]),
					"%s: mount color %s %s has a ramp" % [where, key, u.mount.colors[key]])
	for set_name: String in level.get("tile_changes", {}):
		for change: Dictionary in level.tile_changes[set_name]:
			check(BattleMap.TERRAIN.has(change.terrain), "%s: tile_changes %s: unknown terrain %s" % [id, set_name, change.terrain])
	for entry: Variant in level.get("shop", []):
		var it := Shop.item_of(entry)
		item.call(it, "%s: prep shop" % id)
		check(Items.cost(it) > 0, "%s: prep shop sells %s, which has no price" % [id, it])
		check(entry is String or int(entry.get("count", 1)) > 0, "%s: prep shop: %s's count is above 0" % [id, it])
	for o: Dictionary in level.get("objects", []):
		var stock: Array = o.get("stock", []) if o.get("type", "") == "shop" else []
		for it: String in ([o.item] if o.has("item") else []) + stock.map(Shop.item_of):
			item.call(it, "%s: %s" % [id, o.type])


## Every .cfg under `dir`, recursively.
func _cfg_files(dir: String) -> Array[String]:
	var result: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".cfg"):
			result.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		result.append_array(_cfg_files(dir + d + "/"))
	return result
