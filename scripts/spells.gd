class_name Spells
extends RefCounted
## Spell definitions. Spells cost MP, are cast as an action on the caster's own
## phase, and never trigger as counters.

## MP regained at the start of its own phase: one per MP_REGEN_INT points of INT,
## rounded up (INT 0 regains none). Kept low because current MP is also magic
## defense: spent MP should stay spent for a while. See Unit.mp_regen.
const MP_REGEN_INT := 5

## target: "ally"  = heal another unit on a side friendly to the caster's (its own,
##                   and green allies for the player's; with "cures": cure its
##                   statuses instead, healing nothing; see Statuses).
##         "enemy" = single-target damage; the target may counter.
##         "area"  = damage every enemy within `radius` of a chosen cell; no counters.
## element: "fire", "ice", "water", "earth", "lightning", "light" or "dark"; some
##          tags are weak to or resist elements (Combat.TAG_TRAITS).
## terraform: terrain key the target cell becomes after the cast (area spells only).
##            Such spells may target empty cells, but only ones whose terrain can change.
## ability:  a racial attack (Fire Breath...): granted by a skill's "abilities", used
##           from its own unit menu entry rather than the Magic menu, no MP cost.
## physical: damage is STR + power against DEF, instead of INT + power against
##           magic defense.
## inflict:  {"status", "chance"}: each hit gives the target that status (see Statuses)
##           with `chance`% odds. Also on weapons (Weapons).
## status_only: deals no damage and can't be countered: it's only for its `inflict`.
## drain:    true: heals the caster by the damage it deals (Leech).
## range_per_int: the caster's INT times this, rounded down, adds to the max range
##           (Far Heal: 0.5, FE7's Physic, which reaches Mag/2).
## EXP: from the base MP cost (Experience.spell_factor): damage and statuses that take
##      as an attack, heals and cures Experience.SUPPORT_EXP.
## halve_hp: true: takes half the target's HP (rounded down, so never its last)
##           instead of its power, and never crits (Equinox).
## Breakable tiles: damaging "enemy" spells (racial attacks too) can target them, and
## "area" spells hit those in their blast; always for full damage (Combat.spell_tile_damage),
## no counter, no EXP. Status-only, healing and terraforming spells leave them be.
static var DATA := GameData.entries("spells")
## Old spell name -> new (data/renames.cfg [spells]), for saves made before a rename.
static var RENAMED := GameData.section("renames", "spells")

## Terrain that terraforming spells can transform.
const TERRAFORMABLE: Array[String] = [".", "=", "F", "S", "D", "*"]


## `spell_name`, or what it was renamed to if it's no longer a spell (see RENAMED).
static func current_id(spell_name: String) -> String:
	return GameData.current_id(spell_name, RENAMED, [DATA])


static func get_spell(spell_name: String) -> Dictionary:
	return DATA[spell_name]


static func is_support(spell_name: String) -> bool:
	return get_spell(spell_name).target == "ally"


## HP restored by a healing spell: INT + power, times the caster's Skills.heal_factor
## (Healer), capped by the target's missing HP.
static func heal_amount(caster: Unit, spell: Dictionary, target: Unit) -> int:
	if spell.get("cures", false):
		return 0
	var amount := floori((caster.combat_int() + spell.power) * Skills.heal_factor(caster))
	return mini(amount, target.max_hp - target.hp)


static func can_afford(caster: Unit, spell_name: String) -> bool:
	return not cost_split(caster, cost(caster, spell_name)).is_empty()


## What `spell_name` costs `caster` in MP: its "mp", times the caster's
## Skills.spell_cost_factor (Mana Thrift), rounded up.
static func cost(caster: Unit, spell_name: String) -> int:
	return ceili(get_spell(spell_name).mp * Skills.spell_cost_factor(caster))


## How `caster` pays `cost` MP: {"mp", "hp"}. Past its MP, Blood Magic-style skills
## (Skills.hp_per_mp) pay the rest in HP, never its last HP. Empty if it can't pay.
static func cost_split(caster: Unit, cost: int) -> Dictionary:
	if caster.mp >= cost:
		return {"mp": cost, "hp": 0}
	var hp := (cost - caster.mp) * Skills.hp_per_mp(caster)
	if hp == 0 or hp >= caster.hp:
		return {}
	return {"mp": caster.mp, "hp": hp}


## `caster`'s range skills ("spell" in Skills "range") add to the max range.
static func reaches(spell_name: String, dist: int, caster: Unit = null) -> bool:
	var s := get_spell(spell_name)
	return dist >= s.min_rng and dist <= max_range(s, caster)


## A spell's max range for `caster`: its own, plus range skills and "range_per_int",
## times its range factor (Remote Casting).
static func max_range(s: Dictionary, caster: Unit = null) -> int:
	if caster == null:
		return s.max_rng
	return (s.max_rng + Skills.range_bonus(caster, "spell", s.max_rng) + floori(caster.combat_int() * s.get("range_per_int", 0.0))) \
		* Skills.range_factor(caster, "spell")


## Furthest distance from the caster a spell can affect (cast range + area radius).
static func reach_ranges(spell_name: String, caster: Unit = null) -> Vector2i:
	var s := get_spell(spell_name)
	var radius: int = s.get("radius", 0)
	return Vector2i(maxi(1, s.min_rng - radius), max_range(s, caster) + radius)


## Valid unit targets for a heal or single-target spell from the caster's current cell.
static func targets_for(caster: Unit, spell_name: String, units: Array[Unit]) -> Array[Unit]:
	var result: Array[Unit] = []
	var spell := get_spell(spell_name)
	for u in units:
		if u == caster:
			continue
		match spell.target:
			"ally":
				var needs := not u.statuses.is_empty() if spell.get("cures", false) else u.hp < u.max_hp
				if not Factions.friendly(caster.team, u.team) or not needs:
					continue
			"enemy":
				if not Factions.hostile(caster.team, u.team):
					continue
			_:
				continue
		if reaches(spell_name, BattleMap.distance(caster.cell, u.cell), caster):
			result.append(u)
	return result


## Whether `spell_name` damages breakable tiles (see the header).
static func hits_tiles(spell_name: String) -> bool:
	var s := get_spell(spell_name)
	return s.target in ["enemy", "area"] and not s.get("status_only", false) and not s.has("terraform")


## Breakable tiles a single-target spell can be cast at from the caster's current cell.
static func tile_targets(caster: Unit, spell_name: String, map: BattleMap) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if get_spell(spell_name).target != "enemy" or not hits_tiles(spell_name):
		return result
	for cell in map.breakable_cells():
		if reaches(spell_name, BattleMap.distance(caster.cell, cell), caster):
			result.append(cell)
	return result


## Breakable tiles inside an area spell's blast (none if it doesn't hit tiles).
static func area_tiles(spell_name: String, center: Vector2i, map: BattleMap) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not hits_tiles(spell_name):
		return result
	for c in area_cells(spell_name, center, map):
		if map.breakable_hp(c) >= 0:
			result.append(c)
	return result


## Cells hit by an area spell centered on `center`.
static func area_cells(spell_name: String, center: Vector2i, map: BattleMap) -> Array[Vector2i]:
	var radius: int = get_spell(spell_name).get("radius", 0)
	var result: Array[Vector2i] = []
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if absi(dx) + absi(dy) <= radius and map.in_bounds(c):
				result.append(c)
	return result


## Enemies of the caster inside an area spell's blast.
static func area_targets(caster: Unit, spell_name: String, center: Vector2i, units: Array[Unit], map: BattleMap) -> Array[Unit]:
	var cells := area_cells(spell_name, center, map)
	var result: Array[Unit] = []
	for u in units:
		if Factions.hostile(caster.team, u.team) and cells.has(u.cell):
			result.append(u)
	return result


## Cells an area spell can be centered on from the caster's current cell.
## Terraforming spells skip cells whose terrain can't change or that hold an ally.
static func area_centers(caster: Unit, spell_name: String, map: BattleMap, units: Array[Unit]) -> Array[Vector2i]:
	var s := get_spell(spell_name)
	var result: Array[Vector2i] = []
	var far: int = max_range(s, caster)
	for dx in range(-far, far + 1):
		for dy in range(-far, far + 1):
			var c := caster.cell + Vector2i(dx, dy)
			if not map.in_bounds(c) or not reaches(spell_name, absi(dx) + absi(dy), caster):
				continue
			if s.has("terraform"):
				if not TERRAFORMABLE.has(map.terrain_key(c)):
					continue
				if units.any(func(u: Unit) -> bool: return u.cell == c and u.team == caster.team):
					continue
			result.append(c)
	return result


## Whether an area spell may be cast at `center`: it must hit an enemy or a
## breakable tile, unless it terraforms (then any valid center will do).
static func can_cast_at(caster: Unit, spell_name: String, center: Vector2i, units: Array[Unit], map: BattleMap) -> bool:
	if get_spell(spell_name).has("terraform"):
		return area_centers(caster, spell_name, map, units).has(center)
	return not area_targets(caster, spell_name, center, units, map).is_empty() \
		or not area_tiles(spell_name, center, map).is_empty()


## Whether the spell has anything worth casting at from the caster's current cell.
static func has_targets(caster: Unit, spell_name: String, units: Array[Unit], map: BattleMap) -> bool:
	if get_spell(spell_name).target == "area":
		for c in area_centers(caster, spell_name, map, units):
			if can_cast_at(caster, spell_name, c, units, map):
				return true
		return false
	return not targets_for(caster, spell_name, units).is_empty() or not tile_targets(caster, spell_name, map).is_empty()
