class_name Classes
extends RefCounted
## Unit classes (design: docs/classes.md). A roster entry's "class" decides which
## weapon types the unit can wield, how it moves and its special abilities; stats stay
## per unit. Edit them with the database editor (tools/database_editor.tscn), which
## renames a class everywhere it's used.
##
## Every unit has a foot and a mounted configuration (see Mounts): riding reclasses it
## into the mounted class its tier 1 foot class pairs with for that mount family, and
## each configuration promotes along its own tree. A promoted unit picks the other
## configuration's promoted class the first time it switches (see class_options).
##
## weapons:     weapon types the class can equip (see Weapons).
## icon:        its placeholder icon on map tokens (data/icons.cfg; see ClassIcon).
## move:        one of BattleMap.MOVE_TYPES. Also the class's effectiveness tag
##              (see Unit.tags); the unit's race may change how it moves. Scouts,
##              climbers and swimmers are "foot" with a terrain skill (Forester,
##              Climbing, Swimming). A mounted class's only applies to a unit placed
##              in it without a mount: riding, the species decides.
## tags:        more effectiveness tags (the Cataphract counts as heavy on a horse).
## mounts:      foot classes: {mount family: the mounted class it becomes on that
##              family's mounts}. Families it doesn't list, it can't ride (Pegasi take
##              spear users only). A tier 1 class pairs with a tier 1 mounted class; a
##              promoted one with promoted mounted classes, for families that take
##              promoted riders only (Gryphon...) or that it doesn't reach through its
##              tier 1 class (an Assassin on a bear). A roster "mounts" overrides it for
##              one unit.
## family:      mounted classes: the mount family they ride (Mounts.family). Mounted
##              units can Rescue allies; can't Shove, be Shoved or be Rescued.
## abilities:   "ship" = allies can Board it; it Unloads them without ending its
##              turn. Can't Shove or be Shoved.
## skills:      innate skills: every unit of the class has them (see Skills). A
##              promoted class lists its own full set; the old class's are dropped.
## learn:       {level: skill}: small rewards for sticking with the class, learned for
##              good on reaching that level in it (they count toward Skills.LEARNED_CAP).
## capacity:    passengers a ship can hold.
## promoted:    second-tier class.
## promotes_to: classes this one can promote into: foot classes into foot classes,
##              mounted into mounted ones of the same family. Promotion happens in the
##              battle prep screen and keeps the unit's level.

static var DATA := GameData.entries("classes")

## Old class id -> new id (data/renames.cfg [classes]), for saves made before a rename.
static var RENAMED := GameData.section("renames", "classes")


## Stat caps (keys as in Experience.STATS). Every class uses these unless it sets
## its own "caps" (a partial dictionary is fine: unlisted stats keep the default).
static var DEFAULT_CAPS := GameData.section("class_stats", "default_caps")


## Promotion (in the campaign's prep screen): a unit at PROMOTION_LEVEL or above can
## promote into one of its class's "promotes_to" classes. It keeps its level and gains
## the new class's bonus (keys as in Experience.STATS; capped by the new class's caps).
## The bonus comes once, with the class it promotes into: the other configuration's
## class, picked later, gives none.
const PROMOTION_LEVEL := 15
static var DEFAULT_PROMOTION_BONUS := GameData.section("class_stats", "default_promotion_bonus")
static var PROMOTION_BONUS := GameData.entries("promotion_bonuses")


static func promotion_bonus(class_id: String) -> Dictionary:
	return PROMOTION_BONUS.get(class_id, DEFAULT_PROMOTION_BONUS)


static func caps(class_id: String) -> Dictionary:
	var result: Dictionary = DEFAULT_CAPS.duplicate()
	result.merge(get_data(class_id).get("caps", {}), true)
	return result


static func get_data(class_id: String) -> Dictionary:
	assert(DATA.has(class_id), "unknown class: " + class_id)
	return DATA[class_id]


static func promotions(class_id: String) -> Array:
	return DATA.get(class_id, {}).get("promotes_to", [])


## `id`, or what it was renamed to if it's no longer a class (see RENAMED).
static func current_id(id: String) -> String:
	var seen := {}
	while not DATA.has(id) and RENAMED.has(id) and not seen.has(id):
		seen[id] = true
		id = RENAMED[id]
	return id


static func is_mounted(class_id: String) -> bool:
	return DATA.get(class_id, {}).has("family")


## The mounted class tier 1 `foot_class` becomes on `family`'s mounts, or "" if it
## can't ride them. `overrides`: one unit's own pairing (roster "mounts").
static func mounted_class(foot_class: String, family: String, overrides := {}) -> String:
	return overrides.get(family, DATA.get(foot_class, {}).get("mounts", {}).get(family, ""))


## Tier 1 classes that promote into `class_id`, in file order.
static func bases_of(class_id: String) -> Array:
	return DATA.keys().filter(func(id: String) -> bool: return promotions(id).has(class_id))


## A unit's classes in `config` ("foot" or a mount family), from its tier 1 foot class
## `base`, the promoted classes it has picked (`branches`, by configuration) and its
## own pairing (`overrides`): one when that's settled; several when a promoted unit
## hasn't picked that configuration's class yet (it picks among the promotions of the
## tier 1 class it would have there, plus what its promoted foot class pairs with
## directly); none when it can't take it.
static func class_options(base: String, branches: Dictionary, overrides: Dictionary, config: String) -> Array:
	if branches.has(config):
		return [branches[config]]
	var tier1 := base if config == "foot" else mounted_class(base, config, overrides)
	var result: Array = []
	if DATA.has(tier1):
		result = promotions(tier1).duplicate() if not branches.is_empty() else [tier1]
	# Promoted-only families (Gryphon...): a promoted foot class pairs directly.
	if config != "foot" and not branches.is_empty():
		for foot in class_options(base, branches, overrides, "foot"):
			var direct := mounted_class(foot, config)
			if direct != "" and not result.has(direct):
				result.append(direct)
	return result


## What a unit in `current` (with tier 1 foot class `base` and `branches` as above)
## can promote into: its current class's promotions, foot or mounted. Special classes
## don't promote, and riding doesn't change that.
static func promotion_options(base: String, branches: Dictionary, current: String) -> Array:
	if not branches.is_empty() or promotions(base).is_empty():
		return []
	return promotions(current)


## STR/DEF bonus an Inspire from a unit of this level gives: +1, then +1 more every 5 levels.
static func inspire_bonus(level: int) -> int:
	return 1 + floori(level / 5.0)
