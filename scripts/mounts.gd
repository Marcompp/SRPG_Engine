class_name Mounts
extends RefCounted
## Mounts: creatures units ride into battle (design: docs/mounts.md).
##
## A mount is a record (a Dictionary): {"name", "species", "gender" (visible, for
## flavor), "level", "exp", "stats": {STATS}, "growths": {STATS}, "skills", "colors":
## {COLOR_KEYS: color names its sprites are painted with}}.
## Mounting reclasses the rider into its class for the species' family (see
## Classes: each family has its own class line); the species supplies move type, tags
## and MOV. While mounted:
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
const COLOR_KEYS: Array[String] = ["fur", "mane", "eye"]

## family:   the family whose class line its riders take (Classes "mounts" and
##           "family"); default: the species itself. A variant (a Kelpie) names its
##           family ("Horse") and shares its classes.
## move:     move type while riding it (BattleMap.MOVE_TYPES).
## tags:     effectiveness tags it adds (replacing the mounted class's own; with none,
##           its move type is its tag, as a class's is).
## mov:      MOV while riding it.
## base:     stats at level 1; growths: % per level; caps: per stat (default DEFAULT_CAP).
## exp_rate: multiplier on the EXP the mount earns (see Experience.mount_combat_exp;
##           for non-combat EXP like Dance, the fixed amount times this).
## riders:   who may ride it: {"gender": [...]} (hidden unit gender).
## colors:   the pools a new mount's colors are rolled from: {"fur": [...], "mane": [...],
##           "eye": [...]}, color names (map_sprite_ramps.cfg [fur], [mane], [steed_eye]).
##           A name listed twice is twice as likely.
static var SPECIES := GameData.entries("mount_species")

static var NAMES := GameData.strings("mounts", "names", "list")


static func species_data(species: String) -> Dictionary:
	assert(SPECIES.has(species), "unknown mount species: " + species)
	return SPECIES[species]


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
		"gender": extra.get("gender", ["male", "female"].pick_random()),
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


## Why a unit can't ride `species` (translated), or "" if it can. `foot_class` names it
## in the message; `options` are the classes it could ride as (see
## Classes.class_options), by default tier 1 `foot_class`'s for that family.
static func ride_problem(foot_class: String, race: String, gender: String, species: String, options: Variant = null) -> String:
	var classes: Array = options if options != null else Classes.class_options(foot_class, {}, {}, family(species))
	if classes.is_empty():
		return TranslationServer.translate("A {class} can't ride a {species}.").format({"class": foot_class, "species": species})
	if race == "Centaur":
		return TranslationServer.translate("Centaurs don't ride: they're mounted already.")
	if not Races.allows(race, classes[0]):
		return TranslationServer.translate("{race}s can't ride.").format({"race": race})
	var genders: Array = species_data(species).get("riders", {}).get("gender", [])
	if not genders.is_empty() and not genders.has(gender):
		return TranslationServer.translate("{species} only accept {genders} riders.").format({
			"species": species if species.ends_with("s") else species + "s",
			"genders": TranslationServer.translate(" or ").join(genders)})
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
