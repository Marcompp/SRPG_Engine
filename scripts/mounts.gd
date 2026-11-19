class_name Mounts
extends RefCounted
## Mounts: creatures units ride into battle (design: docs/mounts.md).
##
## A mount is a record (a Dictionary): {"name", "species", "gender" (visible, for
## flavor), "level", "exp", "stats": {STATS + POOLS}, "growths": {STATS + POOLS},
## "traits" (see roll_traits), "skills", "colors": {COLOR_KEYS: color names its
## sprites are painted with}}.
## Mounting reclasses the rider into the class its family's line gives for its
## weapons (see Classes.mount_options); the species supplies move type, tags, MOV
## and innate skills. While mounted:
##   effective STR/INT/DEX/AGI/LCK/DEF = rider's stat / 2 (rounded down) + mount's;
##   HP and MP stay the rider's own; MOV is the species'.
## A mount also has its own HP and MP (POOLS), for when it's on the map without a
## rider; they never add to the rider's.
## In the campaign, mounts live in the stable (Campaign.stable) or on their rider.

## The default level cap (see level_cap). Mount EXP and roster mounts' levels keep
## its ratio to Experience.LEVEL_CAP: one mount level per two rider levels.
const LEVEL_CAP := 10
const EXP_PER_LEVEL := 100
## The stats a mount adds to its rider's (see Unit.ridden).
const STATS: Array[String] = ["str", "int", "dex", "agi", "lck", "def"]
## The mount's own HP and MP: they don't add to the rider's, and cap at the units'
## global caps (class_stats.cfg [default_caps]), not the mount cap.
const POOLS: Array[String] = ["hp", "mp"]
## Every stat caps at this unless the campaign ("mount_cap") or the species says
## otherwise (a rider's stat caps at 20, so rider / 2 + mount tops out at 20 too).
const DEFAULT_CAP := 10
## A mount's colors (its record's "colors").
const COLOR_KEYS: Array[String] = ["fur", "mane", "eye", "hoof"]

## Each point of a trait (see roll_traits): an aptitude moves its stat's base by
## APTITUDE_BASE and growth by APTITUDE_GROWTH; potential moves every growth by
## POTENTIAL_GROWTH; talent moves every base by 1, at +/-2 only.
const APTITUDE_BASE := 1
const APTITUDE_GROWTH := 5
const POTENTIAL_GROWTH := 5
## Stats breeds barely shape: their traits count double.
const DOUBLED_TRAITS: Array[String] = ["hp", "mp", "lck"]
## The personality words for an aptitude: [positive, negative] ("" for none).
## A mount's overall grade, by its (talent, potential), each -1 low, 0 or 1 high (see
## personality).
const GRADE_WORDS := {  # i18n
	Vector2i(1, -1): "early bloomer", Vector2i(1, 0): "gifted", Vector2i(1, 1): "prodigy",
	Vector2i(0, -1): "set in its ways", Vector2i(0, 1): "promising",
	Vector2i(-1, -1): "hopeless", Vector2i(-1, 0): "clumsy", Vector2i(-1, 1): "late bloomer",
}
const TRAIT_WORDS := {  # i18n
	"str": ["aggressive", "meek"], "int": ["clever", "dull"], "dex": ["biddable", "stubborn"],
	"agi": ["energetic", "lazy"], "lck": ["lucky", "ill-starred"], "def": ["sturdy", "delicate"],
	"hp": ["robust", "sickly"], "mp": ["uncanny", ""],
}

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
##              (default: the campaign's mount cap, see cap). A variant adjusts them:
##              base_change, growth_change, cap_change ({stat: +/-}; on a stat
##              without a family cap, it moves the campaign's).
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
				"base_change", "growth_change":
					var stats_key: String = {"base_change": "base", "growth_change": "growths"}[key]
					var stats: Dictionary = data.get(stats_key, {})
					for stat: String in v[key]:
						stats[stat] = stats.get(stat, 0) + v[key][stat]
					data[stats_key] = stats
				"cap_change":
					# On a family cap, a new cap; otherwise kept as a change to the
					# campaign's mount cap (see cap).
					var caps: Dictionary = data.get("caps", {})
					var rest := {}
					for stat: String in v.cap_change:
						if caps.has(stat):
							caps[stat] += v.cap_change[stat]
						else:
							rest[stat] = v.cap_change[stat]
					data["caps"] = caps
					data["cap_change"] = rest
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


## A species' cap for `stat`: its own, or the campaign's mount cap changed by its
## cap_change.
static func cap(species: String, stat: String) -> int:
	if stat in POOLS:
		return Classes.DEFAULT_CAPS[stat]
	var data := species_data(species)
	if data.get("caps", {}).has(stat):
		return data.caps[stat]
	var default: Variant = Campaign.rule("mount_cap")
	if default == null:
		default = DEFAULT_CAP if Campaign.rule("stat_caps") == "uniform" else Campaign.GBA_MOUNT_CAP
	return default + data.get("cap_change", {}).get(stat, 0)


## The highest level a mount reaches: the campaign's "mount_level_cap".
static func level_cap() -> int:
	var cap_rule: Variant = Campaign.rule("mount_level_cap")
	if cap_rule != null:
		return cap_rule
	return LEVEL_CAP if Campaign.rule("promotion") == "keep" else 2 * LEVEL_CAP


## A roster mount's default level: half its rider's, counted as mount EXP counts it
## (Experience.mount_combat_exp), so a promoted rider's mount is older under "reset".
static func default_level(rider: Unit) -> int:
	var lv := rider.internal_level()
	if Campaign.rule("promotion") != "keep":
		lv -= Campaign.rule("level_caps").trainee
	return clampi(lv * LEVEL_CAP / Experience.LEVEL_CAP, 1, level_cap())


## A new mount of `species` at `level`, an individual: its traits (roll_traits) shape
## its species' bases and growths (with_traits), then each level past the first is
## rolled as a level-up. `extra` (a roster "mount" entry) can set "name", "gender",
## "skills", "traits", "stats" (kept as set, past the rolls) and "colors" (any of
## COLOR_KEYS; the rest are rolled).
static func generate(species: String, level := 1, extra := {}) -> Dictionary:
	var data := species_data(species)
	var traits: Dictionary = extra.get("traits", {}).duplicate(true)
	if traits.is_empty():
		traits = roll_traits()
	var stats := {}
	var growths := {}
	for s in STATS + POOLS:
		stats[s] = mini(with_traits(data.base.get(s, 0), s, traits, false), cap(species, s))
		growths[s] = with_traits(data.growths.get(s, 0), s, traits, true)
	var mount := {
		"name": extra.get("name", NAMES.pick_random()),
		"species": species,
		"gender": extra.get("gender", Races.pick_gender(data.get("gender_ratio", Races.DEFAULT_GENDER_RATIO))),
		"level": 1,
		"exp": 0,
		"stats": stats,
		"growths": growths,
		"traits": traits,
		"skills": extra.get("skills", []).duplicate(),
		"colors": roll_colors(species, extra.get("colors", {})),
	}
	for i in clampi(level, 1, level_cap()) - 1:
		mount.level += 1
		_roll_level_up(mount)
	stats.merge(extra.get("stats", {}), true)
	return mount


## A new mount's traits, each rolled -2 to +2 on a bell curve (2d3 - 4: 0 a third of
## the time, +/-2 one time in nine): {"aptitude": {stat: how gifted it is in it, for
## STATS + POOLS}, "talent": its bases overall, "potential": its growths overall}.
## Kept on the record, for breeding to come.
static func roll_traits() -> Dictionary:
	var aptitude := {}
	for s in STATS + POOLS:
		aptitude[s] = _bell()
	return {"aptitude": aptitude, "talent": _bell(), "potential": _bell()}


static func _bell() -> int:
	return randi_range(1, 3) + randi_range(1, 3) - 4


## A species' base (or with `growth`, growth) `value` for `stat`, changed by `traits`
## (see the trait constants; DOUBLED_TRAITS count double). A base of 0 stays 0; a
## growth of 0 only goes up, by half the change. Nothing else goes under 1.
static func with_traits(value: int, stat: String, traits: Dictionary, growth: bool) -> int:
	var aptitude: int = traits.get("aptitude", {}).get(stat, 0)
	var change: int
	if growth:
		change = APTITUDE_GROWTH * aptitude + POTENTIAL_GROWTH * int(traits.get("potential", 0))
	else:
		change = APTITUDE_BASE * aptitude + int(traits.get("talent", 0) / 2.0)
	if stat in DOUBLED_TRAITS:
		change *= 2
	if value == 0:
		return maxi(0, floori(change / 2.0)) if growth else 0
	return maxi(1, value + change)


## A vague picture of a mount's traits, as the stable and ranch can show it ("Late
## bloomer, very stubborn"): its grade (GRADE_WORDS: talent and potential, each
## counted at +/-2, or at +/-1 when the other isn't 0), then its one or two strongest
## aptitudes ("very" at +/-2); "" for an unremarkable mount.
static func personality(mount: Dictionary) -> String:
	var traits: Dictionary = mount.get("traits", {})
	var words: Array[String] = []
	var talent: int = traits.get("talent", 0)
	var potential: int = traits.get("potential", 0)
	var grade := Vector2i(_grade(talent, potential), _grade(potential, talent))
	if GRADE_WORDS.has(grade):
		words.append(String(TranslationServer.translate(GRADE_WORDS[grade])))
	var order: Array[String] = STATS + POOLS
	var ranked := []  # [stat, aptitude]
	for s in order:
		var value: int = traits.get("aptitude", {}).get(s, 0)
		if value != 0 and TRAIT_WORDS[s][0 if value > 0 else 1] != "":
			ranked.append([s, value])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		return absi(a[1]) > absi(b[1]) or (absi(a[1]) == absi(b[1]) and order.find(a[0]) < order.find(b[0])))
	for pair: Array in ranked.slice(0, 2):
		var word := String(TranslationServer.translate(TRAIT_WORDS[pair[0]][0 if pair[1] > 0 else 1]))
		words.append(String(TranslationServer.translate("very %s")) % word if absi(pair[1]) == 2 else word)
	var text := ", ".join(words)
	return text.left(1).to_upper() + text.substr(1)


## A `species` mount's `stat` at `level` on average: base plus growth x levels gained
## (rounded down), within its cap. For old records missing a stat (SaveGame.migrate_mount).
static func average_stat(species: String, stat: String, level: int) -> int:
	var data := species_data(species)
	return mini(data.base.get(stat, 0) + floori(data.growths.get(stat, 0) * (level - 1) / 100.0), cap(species, stat))


## -1, 0 or 1: `value`'s sign at +/-2, or at +/-1 when `other` isn't 0.
static func _grade(value: int, other: int) -> int:
	return signi(value) if absi(value) == 2 or other != 0 else 0


## Rolls one level-up's stat gains ({stat: points}) into `mount`, against its growths.
static func _roll_level_up(mount: Dictionary) -> Dictionary:
	var gains := {}
	for s in STATS + POOLS:
		var room: int = cap(mount.species, s) - mount.stats.get(s, 0)
		var points := mini(Experience.roll_growth(mount.growths.get(s, 0)), room)
		if points > 0:
			mount.stats[s] = mount.stats.get(s, 0) + points
			gains[s] = points
	return gains


## A mount record for a creature placed on the map (Tame): its name (a mount's name
## for a generic), gender, level and stats, up to a mount's caps; growths, traits and
## the colors it wasn't given rolled as for a new mount of its species.
static func from_creature(u: Unit) -> Dictionary:
	var level := clampi(u.level, 1, level_cap())
	var record := generate(u.race, 1, {"gender": u.gender, "colors": u.colors})
	if not u.generic:
		record.name = u.real_name()
	record.level = level
	for s in STATS + POOLS:
		var value: int = u.get(Experience.STATS[s])
		record.stats[s] = value if POOLS.has(s) else mini(value, cap(u.race, s))
	return record


## Every skill a mount gives its rider: its own, then its species'.
static func skills_of(mount: Dictionary) -> Array:
	var skills: Array = mount.get("skills", []).duplicate()
	for skill: String in species_data(mount.species).get("skills", []):
		if not skills.has(skill):
			skills.append(skill)
	return skills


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


## The creature class a riderless mount of `species` is in (see Unit.from_mount):
## Beast if its species has a natural weapon (it can fight), else Steed.
static func riderless_class(species: String) -> String:
	for skill: String in species_data(species).get("skills", []):
		if Skills.get_data(skill).has("natural_weapons"):
			return "Beast"
	return "Steed"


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
## The rules, in order: a class that rides nothing (trainees, "rides": false), refused and required tags, tier, a class for its weapons,
## its race's bans, gender.
static func ride_problem(rider: Dictionary, species: String) -> String:
	var rules: Dictionary = species_data(species).riders
	var plural := species if species.ends_with("s") else species + "s"
	var tags: Array = rider.get("tags", rider_tags(rider["class"], rider.race))
	if not Classes.DATA.get(rider["class"], {}).get("rides", true) or Classes.is_trainee(rider["class"]):
		return TranslationServer.translate("A {class} doesn't ride.").format({"class": rider["class"]})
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
	if mount.level >= level_cap():
		return level_ups
	mount.exp += amount
	while mount.exp >= EXP_PER_LEVEL and mount.level < level_cap():
		mount.exp -= EXP_PER_LEVEL
		mount.level += 1
		level_ups.append(_roll_level_up(mount))
	if mount.level >= level_cap():
		mount.exp = 0
	return level_ups
