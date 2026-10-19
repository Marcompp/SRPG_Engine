class_name Mounts
extends RefCounted
## Mounts: creatures units ride into battle (design: docs/mounts.md).
##
## A mount is a record (a Dictionary): {"name", "species", "gender" (visible, for
## flavor), "level", "exp", "stats": {STATS}, "growths": {STATS}, "skills", "colors":
## {COLOR_KEYS: color names its sprites are painted with}}.
## Mounting reclasses the rider into the class its family's line gives for its
## weapons (see Classes.mount_options); the species supplies move type, tags, MOV
## and innate skills. While mounted:
##   effective STR/INT/DEX/AGI/LCK/DEF = rider's stat / 2 (rounded down) + mount's;
##   HP and MP stay the rider's own; MOV is the species'.
## In the campaign, mounts live in the stable (Campaign.stable) or on their rider.

const LEVEL_CAP := 10
const EXP_PER_LEVEL := 100
## Mount stats (no HP/MP: those stay the rider's own).
const STATS: Array[String] = ["str", "int", "dex", "agi", "lck", "def"]
## Every stat caps at this unless the species says otherwise (a rider's stat caps
## at 20, so rider / 2 + mount tops out at 20 too).
const DEFAULT_CAP := 10
## A mount's colors (its record's "colors").
const COLOR_KEYS: Array[String] = ["fur", "mane", "eye", "hoof"]

## Families (data/mount_families.cfg) hold the defaults; each species
## (data/mount_species.cfg) is a variant of one, inheriting everything and listing only
## what it changes. species_data() gives the merged result. Fields:
## family:      species only: its family (default: the family named like it).
## move:        move type while riding it (BattleMap.MOVE_TYPES).
## tags:        effectiveness tags it adds (replacing the mounted class's own; with
##              none, its move type is its tag, as a class's is). A variant's add to
##              the family's; "-tag" removes one.
## skills:      innate skills every mount of it has (Canto...); added and removed like tags.
## mov:         MOV while riding it.
## base, growths, caps: the family's stats at level 1, % per level and caps per stat
##              (default DEFAULT_CAP). A variant adjusts them: base_change,
##              growth_change, cap_change ({stat: +/-}).
## exp_rate:    multiplier on the EXP the mount earns (see Experience.mount_combat_exp;
##              for non-combat EXP like Dance, the fixed amount times this).
## line:        weapon type -> the mounted class a rider wielding it becomes (see
##              Classes.mount_options). A variant's replaces the family's.
## gender_ratio: odds of each visible gender for a new mount ({gender: weight}, genders
##              as in Unit.GENDERS, "none" for genderless ones); default 50/50 male
##              and female. A variant's replaces the family's (Gelding: all male).
## riders:      who may ride it, checked in this order (see ride_problem):
##              "refuse_tags" (default DEFAULT_REFUSED) and "require_tags", against
##              the rider's tags before mounting; "tier": "tier1" or "promoted";
##              "gender": [...] (hidden unit gender). A variant sets only the rules
##              it changes.
## colors:      species only: the pools a new mount's colors are rolled from: {"fur":
##              [...], "mane": [...], "eye": [...], "hoof": [...]}, color names
##              (map_sprite_ramps.cfg [fur], [mane], [steed_eye], [hoof]). A name
##              listed twice is twice as likely.
## description: species only.
static var FAMILIES := GameData.entries("mount_families")
static var SPECIES: Dictionary = GameData.frozen(merge(FAMILIES, GameData.entries("mount_species")))

## Renamed species and families: old id -> new id (data/renames.cfg), for saves.
static var RENAMED_SPECIES := GameData.section("renames", "species")
static var RENAMED_FAMILIES := GameData.section("renames", "families")

## Riders no mount takes unless it says otherwise: heavy units, ships, spirits, and
## those who are horses themselves (Centaurs).
const DEFAULT_REFUSED: Array[String] = ["heavy", "ship", "spirit", "horse"]
## What prep says when a refused tag stops a rider (by tag; others get a generic text).
const REFUSAL_TEXTS := {  # i18n
	"heavy": "Too heavy to ride.",
	"ship": "Ships don't ride.",
	"spirit": "{species} shy away from spirits.",
	"horse": "Already a horse: it doesn't ride.",
}

static var NAMES := GameData.strings("mounts", "names", "list")


static func species_data(species: String) -> Dictionary:
	assert(SPECIES.has(species), "unknown mount species: " + species)
	return SPECIES[species]


## Each of `variants` merged with its family in `families` (see the fields above). The
## database editor previews unsaved data with it too.
static func merge(families: Dictionary, variants: Dictionary) -> Dictionary:
	var result := {}
	for species: String in variants:
		var v: Dictionary = variants[species]
		var fam: String = v.get("family", species)
		assert(families.has(fam), "%s: unknown mount family %s" % [species, fam])
		var data: Dictionary = families.get(fam, {}).duplicate(true)
		data["family"] = fam
		for key: String in v:
			match key:
				"tags", "skills":
					data[key] = _with_changes(data.get(key, []), v[key])
				"base_change", "growth_change", "cap_change":
					var stats_key: String = {"base_change": "base", "growth_change": "growths", "cap_change": "caps"}[key]
					var stats: Dictionary = data.get(stats_key, {})
					for stat: String in v[key]:
						stats[stat] = stats.get(stat, DEFAULT_CAP if stats_key == "caps" else 0) + v[key][stat]
					data[stats_key] = stats
				"riders":
					data["riders"] = data.get("riders", {}).merged(v.riders, true)
				_:
					data[key] = v[key]
		var riders: Dictionary = data.get("riders", {})
		if not riders.has("refuse_tags"):
			riders["refuse_tags"] = DEFAULT_REFUSED.duplicate()
		data["riders"] = riders
		result[species] = data
	return result


## `base` plus `changes`, minus the names `changes` lists as "-name".
static func _with_changes(base: Array, changes: Array) -> Array:
	var result := base.duplicate()
	for c: String in changes:
		if c.begins_with("-"):
			result.erase(c.substr(1))
		elif not result.has(c):
			result.append(c)
	return result


static func cap(species: String, stat: String) -> int:
	return species_data(species).get("caps", {}).get(stat, DEFAULT_CAP)


## A mount of `species` at `level`, with average stats for that level (base plus
## growth x levels gained, rounded down), so roster and enemy mounts are predictable.
## `extra` (a roster "mount" entry) can set "name", "gender", "skills", "stats" and
## "colors" (any of COLOR_KEYS; the rest are rolled).
static func generate(species: String, level := 1, extra := {}) -> Dictionary:
	var data := species_data(species)
	level = clampi(level, 1, LEVEL_CAP)
	var stats := {}
	for s in STATS:
		stats[s] = mini(data.base[s] + floori(data.growths[s] * (level - 1) / 100.0), cap(species, s))
	stats.merge(extra.get("stats", {}), true)
	return {
		"name": extra.get("name", NAMES.pick_random()),
		"species": species,
		"gender": extra.get("gender", Races.pick_gender(data.get("gender_ratio", Races.DEFAULT_GENDER_RATIO))),
		"level": level,
		"exp": 0,
		"stats": stats,
		"growths": data.growths.duplicate(),
		"skills": extra.get("skills", []).duplicate(),
		"colors": roll_colors(species, extra.get("colors", {})),
	}


## A mount's colors (COLOR_KEYS): what `given` sets, the rest picked from the species'
## pools ("" for an empty pool: the art's own colors).
static func roll_colors(species: String, given := {}) -> Dictionary:
	var pools: Dictionary = species_data(species).get("colors", {})
	var colors := {}
	for key in COLOR_KEYS:
		colors[key] = given.get(key, Races.pick_color(pools.get(key, [])))
	return colors


## `id` (a species), or what it was renamed to if it's no longer one (see RENAMED_SPECIES).
static func current_species(id: String) -> String:
	return _current(id, SPECIES, RENAMED_SPECIES)


## `id` (a family), or what it was renamed to if it's no longer one.
static func current_family(id: String) -> String:
	return _current(id, FAMILIES, RENAMED_FAMILIES)


static func _current(id: String, table: Dictionary, renamed: Dictionary) -> String:
	var seen := {}
	while not table.has(id) and renamed.has(id) and not seen.has(id):
		seen[id] = true
		id = renamed[id]
	return id


static func family(species: String) -> String:
	return species_data(species).get("family", species)


## The species that stands for `family` (its sprites' default): the one named after
## it, or the first of that family.
static func family_species(family_id: String) -> String:
	if SPECIES.has(family_id):
		return family_id
	for species: String in SPECIES:
		if family(species) == family_id:
			return species
	return ""


## The mount family whose line reaches mounted class `class_id` (directly or as a
## promotion), or "".
static func class_family(class_id: String) -> String:
	for species: String in SPECIES:
		for target: String in SPECIES[species].get("line", {}).values():
			if target == class_id or Classes.promotions(target).has(class_id):
				return family(species)
	return ""


## The tags a unit with foot class `foot_class` and `race` has before mounting: its
## class's, its race's and its race's body skills' (Equine: horse). Unit.rider_tags
## also counts the unit's own skills.
static func rider_tags(foot_class: String, race: String) -> Array:
	var c: Dictionary = Classes.DATA.get(foot_class, {})
	var r := Races.get_data(race)
	var result: Array = [c.get("move", "foot")] + c.get("tags", []) + r.get("tags", [])
	for skill: String in r.get("skills", []):
		result.append_array(Skills.get_data(skill).get("tags", []))
	return result


## Why a rider can't ride `species` (translated), or "" if it can. `rider`: {"class"
## (its foot class, also named in the messages), "race", "gender", and optionally
## "tags" (before mounting; default rider_tags()), "promoted" and "options" (the
## classes it could ride as; default: Classes.mount_options for a tier 1 "class")}.
## The rules, in order: refused and required tags, tier, a class for its weapons,
## its race's bans, gender.
static func ride_problem(rider: Dictionary, species: String) -> String:
	var rules: Dictionary = species_data(species).riders
	var plural := species if species.ends_with("s") else species + "s"
	var tags: Array = rider.get("tags", rider_tags(rider["class"], rider.race))
	for tag: String in rules.refuse_tags:
		if tags.has(tag):
			return TranslationServer.translate(REFUSAL_TEXTS.get(tag, "{species} won't carry this rider.")).format({"species": plural})
	for tag: String in rules.get("require_tags", []):
		if not tags.has(tag):
			return TranslationServer.translate("{species} won't carry this rider.").format({"species": plural})
	var promoted: bool = rider.get("promoted", false)
	if rules.get("tier", "") == "promoted" and not promoted:
		return TranslationServer.translate("{species} only take promoted riders.").format({"species": plural})
	if rules.get("tier", "") == "tier1" and promoted:
		return TranslationServer.translate("{species} don't take promoted riders.").format({"species": plural})
	var options: Array = rider.get("options", Classes.mount_options(rider["class"], {}, {}, species))
	if options.is_empty():
		return TranslationServer.translate("A {class} can't ride a {species}.").format({"class": rider["class"], "species": species})
	if not Races.allows(rider.race, options[0]):
		return TranslationServer.translate("{race}s can't ride.").format({"race": rider.race})
	var genders: Array = rules.get("gender", [])
	if not genders.is_empty() and not genders.has(rider.gender):
		return TranslationServer.translate("{species} only accept {genders} riders.").format({
			"species": plural, "genders": TranslationServer.translate(" or ").join(genders)})
	return ""


## Gives a mount EXP; returns the stat gains of each level gained ([{stat: 1}...]).
static func gain_exp(mount: Dictionary, amount: int) -> Array:
	var level_ups := []
	if mount.level >= LEVEL_CAP:
		return level_ups
	mount.exp += amount
	while mount.exp >= EXP_PER_LEVEL and mount.level < LEVEL_CAP:
		mount.exp -= EXP_PER_LEVEL
		mount.level += 1
		var gains := {}
		for s in STATS:
			if mount.stats[s] < cap(mount.species, s) and randi_range(0, 99) < mount.growths.get(s, 0):
				mount.stats[s] += 1
				gains[s] = 1
		level_ups.append(gains)
	if mount.level >= LEVEL_CAP:
		mount.exp = 0
	return level_ups
