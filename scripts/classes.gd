class_name Classes
extends RefCounted
## Unit classes (design: docs/classes.md). A roster entry's "class" decides which
## weapon types the unit can wield, how it moves and its special abilities; stats stay
## per unit. Edit them with the database editor (tools/database_editor.tscn), which
## renames a class everywhere it's used.
##
## Every unit has a foot and a mounted configuration (see Mounts): riding reclasses it
## into the class its mount's line gives for its weapons (see mount_options), and each
## configuration promotes along its own tree. A promoted unit picks the other
## configuration's promoted class the first time it switches. Which classes are
## mounted, and who rides what, is the mounts' data: a mounted class is one a line
## names, or a promotion of one.
##
## weapons:     weapon types the class can equip (see Weapons).
## icon:        its placeholder icon on map tokens (data/icons.cfg; see ClassIcon).
## move:        one of BattleMap.MOVE_TYPES. Also the class's effectiveness tag
##              (see Unit.tags); the unit's race may change how it moves. Scouts,
##              climbers and swimmers are "foot" with a terrain skill (Forester,
##              Climbing, Swimming). A mounted class's only applies to a unit placed
##              in it without a mount: riding, the species decides. Mounted units
##              can Rescue allies; can't Shove, be Shoved or be Rescued.
## mov:         MOV (default DEFAULT_MOV). Mounted classes leave it out: riding, the
##              mount's species decides (Mounts "mov"), and a creature's is its
##              species'. A unit moving more or less than its class does it by a skill.
## tags:        more tags: effectiveness (the Cataphract counts as heavy on a horse),
##              and the ones mounts' rider rules check (a heavy class rides nothing).
## abilities:   "ship" = allies can Board it; it Unloads them without ending its
##              turn. Can't Shove or be Shoved.
## skills:      innate skills: every unit of the class has them (see Skills). A
##              promoted class lists its own full set; the old class's are dropped.
## learn:       {level: skill}: small rewards for sticking with the class, learned for
##              good on reaching that level in it (they count toward Skills.LEARNED_CAP).
##              A campaign can move them (its "learn_levels" rule: see learn_table).
## capacity:    passengers a ship can hold.
## promoted:    second-tier class.
## trainee:     tier 0: a civilian or trainee class. Its promotes_to are tier 1 foot
##              classes, its skips_to promoted ones (skipping tier 1), each from the
##              campaign's promotion level for it (see promotion_level). Its units
##              ride nothing.
## rides:       false: its units ride nothing, like a trainee's (special classes:
##              Performer, Flagbearer, the thieves). Checked on the unit's base class
##              and its foot classes (see rides).
## creature:    a body, not a job (Beast, Steed): the unit is drawn as its race, the
##              steeds sheet's cell for its species (see MapSprites.sprite_of).
## promotes_to: classes this one can promote into, in order of preference: foot
##              classes into foot classes, mounted into mounted ones. A campaign
##              offers the first few that it doesn't leave out (offered_promotions).
##              Promotion happens in the battle prep screen and keeps the unit's level.
## skips_to:    trainee classes only: see trainee. Ordered and offered the same way.
## dismounts_to: promoted mounted classes only: the promoted foot class a unit
##              unhorsed in battle (Loyal, or killed and spared its mount) becomes
##              when it has no foot branch yet, the closest by weapons, even outside
##              its own tree (see Unit.dismount). Deliberately undocumented in game.
## caps:        its own stat caps, used when the campaign's stat caps go by class
##              (Campaign.RULES "stat_caps").

static var DATA := GameData.entries("classes")

## Old class id -> new id (data/renames.cfg [classes]), for saves made before a rename.
static var RENAMED := GameData.section("renames", "classes")


## Stat caps (keys as in Experience.STATS): HP's and MP's for every class; the rest
## are the base a class's own "caps" go over (a partial dictionary is fine: unlisted
## stats keep the default) when the campaign's stat caps go by class (see caps).
static var DEFAULT_CAPS := GameData.section("class_stats", "default_caps")


## Promotion (in the campaign's prep screen): a unit at the campaign's promotion level
## (see promotion_level) can promote into one of its class's "promotes_to" classes. It
## keeps its level and gains the new class's bonus (keys as in Experience.STATS;
## capped by the new class's caps). The bonus comes once, with the class it promotes
## into: the other configuration's class, picked later, gives none.
static var DEFAULT_PROMOTION_BONUS := GameData.section("class_stats", "default_promotion_bonus")
static var PROMOTION_BONUS := GameData.entries("promotion_bonuses")

## Tiers, for the campaign rules that go by tier (see tier).
const TIERS: Array[String] = ["trainee", "tier1", "tier2", "special"]


static func is_trainee(class_id: String) -> bool:
	return DATA.get(class_id, {}).get("trainee", false)


static func is_creature(class_id: String) -> bool:
	return DATA.get(class_id, {}).get("creature", false)


## "trainee", "tier1", "tier2" (promoted), or "special": neither trainee nor promoted,
## and it promotes into nothing (Performer, Galley).
static func tier(class_id: String) -> String:
	var data := get_data(class_id)
	if data.get("trainee", false):
		return "trainee"
	if data.get("promoted", false):
		return "tier2"
	return "tier1" if not promotions(class_id).is_empty() else "special"


## The highest level a unit in `class_id` reaches (the campaign's "level_caps").
static func level_cap(class_id: String) -> int:
	return Campaign.rule("level_caps")[tier(class_id)]


## The level caps of the tiers below `class_id`'s: the trainee cap for tier 1, it and
## tier 1's for tier 2; none for trainee and special classes. Promoted units count
## them for EXP (Unit.internal_level).
static func lower_tier_levels(class_id: String) -> int:
	var caps: Dictionary = Campaign.rule("level_caps")
	match tier(class_id):
		"tier1":
			return caps.trainee
		"tier2":
			return caps.trainee + caps.tier1
	return 0


## The level a unit in `current` needs to promote into `target` (the campaign's
## "promotion_levels"): a trainee's into tier 1 or skipping to tier 2, or tier 1's.
static func promotion_level(current: String, target: String) -> int:
	var levels: Dictionary = Campaign.rule("promotion_levels")
	if not is_trainee(current):
		return levels.tier1
	return levels.skip if get_data(target).get("promoted", false) else levels.trainee


## The lowest level `class_id` can promote at (tier 1's if it doesn't).
static func first_promotion_level(class_id: String) -> int:
	var levels: Dictionary = Campaign.rule("promotion_levels")
	return mini(levels.trainee, levels.skip) if is_trainee(class_id) else levels.tier1


static func promotion_bonus(class_id: String) -> Dictionary:
	return PROMOTION_BONUS.get(class_id, DEFAULT_PROMOTION_BONUS)


## Its stat caps under the campaign's rules (see Campaign.RULES "stat_caps").
static func caps(class_id: String) -> Dictionary:
	var result: Dictionary = DEFAULT_CAPS.duplicate()
	var luck: Variant = Campaign.rule("luck_cap")
	var mp: Variant = Campaign.rule("mp_cap")
	if Campaign.rule("stat_caps") == "uniform":
		var cap: int = Campaign.rule("uniform_cap")
		for key: String in result:
			if key != "hp" and key != "mp":
				result[key] = cap
		result.lck = cap if luck == null else luck
		result.mp = result.mp if mp == null else mp
		return result
	result.lck = Campaign.GBA_LUCK_CAP if luck == null else luck
	result.mp = Campaign.GBA_MP_CAP if mp == null else mp
	result.merge(get_data(class_id).get("caps", {}), true)
	return result


## Its "learn" table, {level: skill}, with the levels the campaign moves for its tier
## (Campaign.RULES "learn_levels").
static func learn_table(class_id: String) -> Dictionary:
	var table: Dictionary = get_data(class_id).get("learn", {})
	var moves: Dictionary = Campaign.rule("learn_levels").get(tier(class_id), {})
	if moves.is_empty():
		return table
	var result := {}
	for lv: int in table:
		result[moves.get(lv, lv)] = table[lv]
	return result


static func get_data(class_id: String) -> Dictionary:
	assert(DATA.has(class_id), "unknown class: " + class_id)
	return DATA[class_id]


## MOV for a class without its own "mov" (and for a unit with no class yet).
const DEFAULT_MOV := 5


## The class's MOV ("mov", else DEFAULT_MOV).
static func mov(class_id: String) -> int:
	return DATA.get(class_id, {}).get("mov", DEFAULT_MOV)


## Every class it can promote into, in its order of preference (the full list: what
## a promotion offers is offered_promotions).
static func promotions(class_id: String) -> Array:
	return DATA.get(class_id, {}).get("promotes_to", [])


## What a promotion from `class_id` offers under the campaign's rules: the first
## "promotion_branches" of its promotes_to (`field`: "skips_to" for a trainee's skips)
## that aren't "unavailable_classes" (see Campaign.RULES). Mounted trees are their
## family's design, so they offer every available class whatever the count.
static func offered_promotions(class_id: String, field := "promotes_to") -> Array:
	var unavailable: Array = Campaign.rule("unavailable_classes")
	var available: Array = DATA.get(class_id, {}).get(field, []).filter(
		func(c: String) -> bool: return not unavailable.has(c))
	return available if is_mounted(class_id) else available.slice(0, Campaign.rule("promotion_branches"))


## `id`, or what it was renamed to if it's no longer a class (see RENAMED).
static func current_id(id: String) -> String:
	var seen := {}
	while not DATA.has(id) and RENAMED.has(id) and not seen.has(id):
		seen[id] = true
		id = RENAMED[id]
	return id


## Mounted classes: those a mount line names, and their promotions (see Mounts).
static var _mounted := {}


static func is_mounted(class_id: String) -> bool:
	if _mounted.is_empty():
		for species: String in Mounts.SPECIES:
			for target: String in Mounts.SPECIES[species].get("line", {}).values():
				_mounted[target] = true
				for p in promotions(target):
					_mounted[p] = true
	return _mounted.has(class_id)


## Classes that promote into `class_id`: tier 1 ones for a promoted class, trainee ones
## for a tier 1 class (skips_to doesn't count). Those listing it earliest come first
## (a Chaplain's base is the Monk, its slot 1, not the Footman, its slot 4), then file
## order: a unit placed straight into a promoted class takes the first as its base.
static func bases_of(class_id: String) -> Array:
	var found: Array = DATA.keys().filter(func(id: String) -> bool: return promotions(id).has(class_id))
	var result: Array = []
	for slot in range(found.reduce(func(m, id): return maxi(m, promotions(id).find(class_id)), 0) + 1):
		result.append_array(found.filter(func(id: String) -> bool: return promotions(id).find(class_id) == slot))
	return result


## Whether a unit with tier 1 foot class `base` and `branches` (as in foot_options) may
## ride at all: not a trainee, and neither its base class nor its promoted foot class
## says "rides": false (a Gent that skipped to Phantom has the Rogue as its base).
static func rides(base: String, branches: Dictionary) -> bool:
	if is_trainee(base) or not DATA.get(base, {}).get("rides", true):
		return false
	return DATA.get(branches.get("foot", ""), {}).get("rides", true)


## A unit's foot classes, from its tier 1 foot class `base` and the promoted classes
## it has picked (`branches`: "foot" and mount families): its own, or while a promoted
## unit hasn't picked one yet, its base class's promotions.
static func foot_options(base: String, branches: Dictionary) -> Array:
	if branches.has("foot"):
		return [branches.foot]
	if not DATA.has(base):
		return []
	return offered_promotions(base) if not branches.is_empty() else [base]


## The classes a unit (as in foot_options; `overrides`: its roster "mounts", {family:
## class}) could ride `species` as, from the species' line (weapon type -> class):
## - tier 1 targets, by its base class's weapons: a tier 1 unit becomes one; a
##   promoted unit picks among its promotions;
## - promoted targets, by the weapons of its base and promoted foot classes: promoted
##   units only (an Assassin, with bows, rides a bear as a Beastmaster).
## A family it has picked a class for gives that one, if this species' line allows it.
## Several are options (prep asks); none: it can't ride it.
static func mount_options(base: String, branches: Dictionary, overrides: Dictionary, species: String) -> Array:
	if not rides(base, branches):
		return []
	var family := Mounts.family(species)
	var line: Dictionary = Mounts.species_data(species).get("line", {})
	var promoted := not branches.is_empty()
	var result: Array = []
	var targets: Array = [overrides[family]] if overrides.has(family) else \
		DATA.get(base, {}).get("weapons", []).map(func(w): return line.get(w, ""))
	if promoted and not overrides.has(family):
		for foot in foot_options(base, branches):
			targets.append_array(DATA.get(foot, {}).get("weapons", []).map(func(w): return line.get(w, "")))
	for target: String in targets:
		if not DATA.has(target):
			continue
		var found: Array = []
		if DATA[target].get("promoted", false):
			found = [target] if promoted else []
		elif DATA.get(base, {}).get("weapons", []).any(func(w): return line.get(w, "") == target) or overrides.has(family):
			found = offered_promotions(target) if promoted else [target]
		for c in found:
			if not result.has(c):
				result.append(c)
	if branches.has(family):
		return [branches[family]] if result.has(branches[family]) else []
	return result


## What a unit in `current` (with tier 1 foot class `base` and `branches` as above)
## can promote into: its current class's promotions, foot or mounted, and a trainee's
## skips_to. Special classes don't promote, and riding doesn't change that. `level`
## (-1: any) leaves out those it isn't high enough for (see promotion_level).
static func promotion_options(base: String, branches: Dictionary, current: String, level := -1) -> Array:
	if not branches.is_empty() or promotions(base).is_empty():
		return []
	var result: Array = offered_promotions(current) + offered_promotions(current, "skips_to")
	return result.filter(func(c: String) -> bool: return level < 0 or level >= promotion_level(current, c))


## STR/DEF bonus an Inspire from a unit of this level gives: +1, then +1 more every 5 levels.
static func inspire_bonus(level: int) -> int:
	return 1 + floori(level / 5.0)
