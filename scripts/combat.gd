class_name Combat
extends RefCounted
## Combat math, modeled on the GBA Fire Emblem formulas.
##
## Skills (see Skills) change the numbers ("battle" modifiers), the strike order
## ("rules") and single strikes ("proc"). Their conditions can depend on who started
## the fight, so the matchup functions take an optional `initiator`; null means the
## first unit (the striker) started it, which is right for an attack being planned.

const DOUBLE_THRESHOLD := 4
const CRIT_MULTIPLIER := 3
## Effectiveness levels (see docs/races.md). Effective: weapon might x3 against a
## tag the weapon is effective against (bows vs fliers, Pike vs horses...), as in
## GBA Fire Emblem. Weak: might (or spell power) x2 against a source the target's
## tags are weak to (TAG_TRAITS). Resistant: half damage. Levels don't stack: the
## strongest one that applies counts.
const EFFECTIVE_MULTIPLIER := 3
const WEAK_MULTIPLIER := 2
## Weaknesses and resistances by tag (see Unit.tags), against damage sources:
## weapon types, "silver" and spell elements. Spirits also resist every weapon
## that isn't silver.
static var TAG_TRAITS := GameData.section("combat", "tag_traits")
const TRIANGLE_DMG := 1
const TRIANGLE_HIT := 15
## Hit lost per tile a weapon strike reaches beyond the weapon's minimum range
## (combat.cfg [range]): see range_hit_penalty.
static var RANGE_HIT_PENALTY: int = GameData.section("combat", "range").get("hit_penalty", 0)
## Key beats value. Bows and staves sit outside the triangle.
static var TRIANGLE := GameData.section("combat", "triangle")


## Positive if a has weapon-triangle advantage over b, negative if disadvantage, else
## 0: 1 step, times either side's Skills.triangle_factor (Triangle Adept doubles it).
## Bows sit outside the triangle but always win it when striking from range.
static func triangle(a: Unit, b: Unit) -> int:
	return _triangle_of(a.weapon, b.weapon, BattleMap.distance(a.cell, b.cell)) \
		* maxi(Skills.triangle_factor(a), Skills.triangle_factor(b))


## The weapon triangle between weapons `a` and `b` at distance `dist`: 1, -1 or 0. A
## "reaver" on one side (not both) turns it around and doubles it: 2 or -2.
static func _triangle_of(a: Dictionary, b: Dictionary, dist: int) -> int:
	if a.is_empty() or b.is_empty():
		return 0
	var a_bow: bool = a.type == "bow"
	var b_bow: bool = b.type == "bow"
	if a_bow != b_bow and dist >= 2:
		return 1 if a_bow else -1
	var result := 0
	if TRIANGLE.get(a.type) == b.type:
		result = 1
	elif TRIANGLE.get(b.type) == a.type:
		result = -1
	if a.get("reaver", false) != b.get("reaver", false):
		result *= -2
	return result


## Master at Arms: the weapon `u` switches to when `foe` attacks it (the best in the
## triangle among those that can strike back from where `foe` stands), or {} to keep
## its weapon (no such skill, or nothing better).
static func triangle_weapon(u: Unit, foe: Unit, map: BattleMap = null) -> Dictionary:
	var triangle := Skills.highest(u, "auto_weapon", 0) > 0
	if (not triangle and not Skills.flag(u, "auto_reach")) or foe.weapon.is_empty():
		return {}
	# Quick Draw alone: only when the weapon it holds can't counter.
	if not triangle and can_counter(foe, u, map):
		return {}
	var dist := BattleMap.distance(u.cell, foe.cell)
	var best := {}
	var best_score := _triangle_of(u.weapon, foe.weapon, dist) if can_counter(foe, u, map) else -2
	for w in u.weapons():
		if dist < w.min_rng or dist > w.max_rng + Skills.range_bonus(u, w.type, w.max_rng):
			continue
		var score := _triangle_of(w, foe.weapon, dist)
		if score > best_score:
			best = w
			best_score = score
	return best


## Agility after weapon weight burden (STR and weight skills offset weight).
static func attack_speed(u: Unit) -> int:
	return u.combat_agi() - maxi(0, u.weapon.get("wt", 0) - Skills.weight_relief(u) - u.combat_str())


# Unit-only parts of the formulas (equipped weapon, no target or terrain). These are
# what the stats screen shows; the matchup functions below build on them.

static func base_attack(u: Unit) -> int:
	return u.combat_str() + Weapons.mt(u.weapon)


static func base_hit(u: Unit) -> int:
	return Weapons.hit(u.weapon) + u.combat_dex() * 2 + int(u.combat_lck() * 0.5)


static func base_avoid(u: Unit) -> int:
	if Statuses.has_flag(u, "no_avoid"):
		return 0
	return attack_speed(u) * 2 + u.combat_lck()


static func base_crit(u: Unit) -> int:
	return Weapons.crit(u.weapon) + int(u.combat_dex() * 0.5) + skill_crit(u)


## Crit from skills that raise the unit's own Crit on every attack (Spellburn).
static func skill_crit(u: Unit) -> int:
	return Skills.highest(u, "crit_per_missing_mp", 0) * (u.max_mp - u.mp)


## Crit from the target's current HP (Cleave), so a follow-up after a hit gets less.
static func foe_hp_crit(u: Unit, foe: Unit) -> int:
	var per_hp := 0.0
	for skill in Skills.of(u):
		per_hp = maxf(per_hp, Skills.get_data(skill).get("crit_per_foe_hp", 0.0))
	return floori(per_hp * foe.hp)


## The final Crit chance from `crit` (after the foe's crit avoid): skills that
## multiply it (Killing Machine), then capped.
static func final_crit(u: Unit, crit: int) -> int:
	return clampi(crit * Skills.crit_factor(u), 0, 100)


## Crit from a hit chance over 100 (`margin`, before the cap), for Precision.
static func precision_crit(u: Unit, margin: int) -> int:
	return Skills.highest(u, "precision", 0) * maxi(0, margin - 100)


## Skill "battle" modifiers for `u` fighting `foe` in a fight `initiator` started.
## `spell_fight`: the initiator attacks with a spell (Spellbreaker's "foe_casting").
static func mods(u: Unit, foe: Unit, map: BattleMap, initiator: Unit, spell_fight := false) -> Dictionary:
	return Skills.battle_mods(u, foe, map, initiator == u, spell_fight)


## Attack speed in a fight, with skill modifiers.
static func speed(u: Unit, foe: Unit, map: BattleMap, initiator: Unit, spell_fight := false) -> int:
	return attack_speed(u) + mods(u, foe, map, initiator, spell_fight).as


## Avoid in a fight: speed, luck, terrain and skill modifiers.
static func avoid(u: Unit, foe: Unit, map: BattleMap, initiator: Unit, spell_fight := false) -> int:
	if Statuses.has_flag(u, "no_avoid"):
		return 0
	return speed(u, foe, map, initiator, spell_fight) * 2 + u.combat_lck() + terrain_avoid(u, foe, map) \
		+ mods(u, foe, map, initiator, spell_fight).avo


## Terrain Avo and DEF `u` gets against `foe`: none against a foe that ignores terrain
## (From Above).
static func terrain_avoid(u: Unit, foe: Unit, map: BattleMap) -> int:
	return 0 if foe != null and Skills.flag(foe, "ignore_terrain") else map.unit_terrain_avoid(u)


static func terrain_def(u: Unit, foe: Unit, map: BattleMap) -> int:
	return 0 if foe != null and Skills.flag(foe, "ignore_terrain") else map.unit_terrain_def(u)


## `pierce`: fraction of the defender's DEF ignored (Luna-style procs).
## A "magic_at_range" weapon (the Prism Blade) striking from 2 or more tiles away is a
## magic strike: half STR plus Mt, against magic defense (and it isn't a weapon hit
## for Physical Immunity). A "lower_defense" striker (Holy Strike) hits the lower of
## the two defenses.
static func damage(attacker: Unit, defender: Unit, map: BattleMap, initiator: Unit = null, pierce := 0.0,
		spell_fight := false, lower := false) -> int:
	if attacker.weapon.is_empty():
		return 0
	var magic := magic_strike(attacker, defender)
	if Skills.weapon_immune(defender) and not magic:
		return 0
	var init := initiator if initiator else attacker
	var atk: int = (floori(attacker.combat_str() / 2.0) + Weapons.mt(attacker.weapon) if magic else base_attack(attacker)) \
		+ triangle(attacker, defender) * TRIANGLE_DMG
	atk += Weapons.mt(attacker.weapon) * (multiplier(attacker.weapon, defender, attacker) - 1)
	atk += mods(attacker, defender, map, init, spell_fight).atk
	var def_mods := mods(defender, attacker, map, init, spell_fight)
	var physical_def: int = defender.combat_def() + def_mods.def
	var magic_def: int = magic_defense(defender) + def_mods.res
	var def: int = (magic_def if magic else physical_def) + terrain_def(defender, attacker, map)
	if lower or Skills.flag(attacker, "lower_defense"):
		def = mini(physical_def, magic_def) + terrain_def(defender, attacker, map)
	def -= floori(maxi(def, 0) * maxf(pierce, Skills.highest_float(attacker, "pierce")))
	var dmg := maxi(0, atk - def)
	if resists(defender, attacker.weapon, attacker):
		dmg = floori(dmg / 2.0)
	return maxi(0, dmg - Skills.strike_reduction(defender))


## Damage sources a weapon or spell counts as, for weaknesses and resistances; a
## weapon in `user`'s hands also counts as its skills' elements (Sacred Blade).
static func sources(attack: Dictionary, user: Unit = null) -> Array[String]:
	var result: Array[String] = []
	if Items.is_weapon(attack):
		result.append(attack.type)
		if attack.get("silver", false):
			result.append("silver")
		if user:
			result.append_array(Skills.weapon_elements(user))
	if attack.has("element"):
		result.append(attack.element)
	return result


## Whether `attacker`'s strike on `defender` is a magic one ("magic_at_range" from 2+).
static func magic_strike(attacker: Unit, defender: Unit) -> bool:
	return attacker.weapon.get("magic_at_range", false) and BattleMap.distance(attacker.cell, defender.cell) >= 2


## Whether `weapon` (or a spell) is effective against `target` (its might is
## tripled): by its own "effective" tags, or by `user`'s skills (Exorcism). Never
## against a target with "no_effective" (a Warding Charm).
static func is_effective(weapon: Dictionary, target: Unit, user: Unit = null) -> bool:
	if Skills.flag(target, "no_effective"):
		return false
	var tags: Array = weapon.get("effective", [])
	if user:
		tags = tags + Skills.effective_tags(user)
	return tags.any(func(t): return target.tags.has(t))


## Whether `target`'s tags are weak to the weapon or spell `attack`.
static func is_weak(target: Unit, attack: Dictionary, user: Unit = null) -> bool:
	return _trait_matches(target, attack, "weak", user)


## Might (or spell power) multiplier: x3 effective, x2 weak, else x1.
static func multiplier(attack: Dictionary, target: Unit, user: Unit = null) -> int:
	if is_effective(attack, target, user):
		return EFFECTIVE_MULTIPLIER
	if is_weak(target, attack, user):
		return WEAK_MULTIPLIER
	return 1


## Whether `target` takes half damage from `attack`. Spirits resist weapons that
## aren't silver. Being effective or weak beats resisting (levels don't stack).
static func resists(target: Unit, attack: Dictionary, user: Unit = null) -> bool:
	if multiplier(attack, target, user) > 1:
		return false
	if target.tags.has("spirit") and Items.is_weapon(attack) and not attack.get("silver", false):
		return true
	return _trait_matches(target, attack, "resist", user)


static func _trait_matches(target: Unit, attack: Dictionary, kind: String, user: Unit = null) -> bool:
	return _tags_match(target.tags, attack, kind, user)


## Whether any of `tags` has `attack`'s sources (weapon type, element...) among its
## TAG_TRAITS `kind` ("weak" or "resist").
static func _tags_match(tags: Array, attack: Dictionary, kind: String, user: Unit = null) -> bool:
	var from := sources(attack, user)
	for tag in tags:
		for source: String in TAG_TRAITS.get(tag, {}).get(kind, []):
			if from.has(source):
				return true
	return false


# --- Breakable tiles ------------------------------------------------------------
# A tile has no defense, never dodges and never counters. Its terrain "tags"
# (data/terrain.cfg) work like a unit's: a wooden door is weak to axes and fire.

## Multiplier for `attack`'s might (or spell power) against a tile with `tags`:
## x3 if `attack` (or `user`'s skills) is effective against one of them, x2 if a tag
## is weak to it, else x1. `effective_tiles` skills (Battering) make weapons
## effective against every tile.
static func tile_multiplier(attack: Dictionary, tags: Array, user: Unit = null) -> int:
	var effective: Array = attack.get("effective", [])
	if user:
		effective = effective + Skills.effective_tags(user)
		if Items.is_weapon(attack) and Skills.flag(user, "effective_tiles"):
			return EFFECTIVE_MULTIPLIER
	if effective.any(func(t): return tags.has(t)):
		return EFFECTIVE_MULTIPLIER
	if _tags_match(tags, attack, "weak", user):
		return WEAK_MULTIPLIER
	return 1


## Damage `u` deals to a tile with `tags` by striking it with weapon `w`: STR + might
## times tile_multiplier, halved if a tag resists it.
static func weapon_tile_damage(u: Unit, w: Dictionary, tags: Array) -> int:
	if w.is_empty():
		return 0
	var mult := tile_multiplier(w, tags, u)
	var dmg: int = u.combat_str() + Weapons.mt(w) * mult
	if mult == 1 and _tags_match(tags, w, "resist", u):
		dmg = floori(dmg / 2.0)
	return dmg


## Damage `spell` (or a racial attack) deals to a tile with `tags` and `hp` left:
## INT + power (STR + power if physical), power times tile_multiplier, halved if a
## tag resists it. Status-only spells deal none; "halve_hp" (Equinox) takes half,
## rounded up so a tile (unlike a unit) can be worn down to nothing.
static func spell_tile_damage(caster: Unit, spell: Dictionary, tags: Array, hp: int) -> int:
	if spell.get("status_only", false):
		return 0
	if spell.get("halve_hp", false):
		return ceili(hp / 2.0)
	var mult := tile_multiplier(spell, tags, caster)
	var stat: int = caster.combat_str() if spell.get("physical", false) else caster.combat_int()
	var dmg: int = stat + spell.power * mult
	if mult == 1 and _tags_match(tags, spell, "resist", caster):
		dmg = floori(dmg / 2.0)
	return dmg


static func hit_chance(attacker: Unit, defender: Unit, map: BattleMap, initiator: Unit = null,
		spell_fight := false) -> int:
	if attacker.weapon.is_empty():
		return 0
	return clampi(hit_margin(attacker, defender, map, initiator, spell_fight), 0, 100)


## The hit chance before it's capped to 0-100.
static func hit_margin(attacker: Unit, defender: Unit, map: BattleMap, initiator: Unit = null,
		spell_fight := false) -> int:
	var init := initiator if initiator else attacker
	var hit: int = base_hit(attacker) + triangle(attacker, defender) * TRIANGLE_HIT \
		+ mods(attacker, defender, map, init, spell_fight).hit - range_hit_penalty(attacker, defender)
	return hit - avoid(defender, attacker, map, init, spell_fight)


## Hit `attacker`'s weapon loses striking `defender` from where they stand:
## RANGE_HIT_PENALTY per tile beyond the weapon's minimum range (a Hatchet thrown at 2,
## a bow at 3). Weapons only: spells (spell_hit_chance) don't pay it.
static func range_hit_penalty(attacker: Unit, defender: Unit) -> int:
	if attacker.weapon.is_empty():
		return 0
	var beyond := BattleMap.distance(attacker.cell, defender.cell) - int(attacker.weapon.min_rng)
	return maxi(beyond, 0) * RANGE_HIT_PENALTY


static func crit_chance(attacker: Unit, defender: Unit, map: BattleMap = null, initiator: Unit = null,
		spell_fight := false) -> int:
	if attacker.weapon.is_empty():
		return 0
	var init := initiator if initiator else attacker
	var crit: int = base_crit(attacker) + foe_hp_crit(attacker, defender) + mods(attacker, defender, map, init, spell_fight).crit
	if map:
		crit += precision_crit(attacker, hit_margin(attacker, defender, map, init, spell_fight))
	var dodge: int = defender.combat_lck() + mods(defender, attacker, map, init, spell_fight).crit_avo
	return 0 if Skills.flag(defender, "crit_immune") else final_crit(attacker, crit - dodge)


static func doubles(a: Unit, b: Unit, map: BattleMap = null, initiator: Unit = null) -> bool:
	var init := initiator if initiator else a
	return speed(a, b, map, init) >= speed(b, a, map, init) + DOUBLE_THRESHOLD


## Whether `defender` strikes back: in its weapon's range (any range with
## "counter_any"), unless the attacker has "no_counter".
static func can_counter(attacker: Unit, defender: Unit, map: BattleMap = null, spell_fight := false) -> bool:
	if defender.weapon.is_empty() or Skills.rules(attacker, defender, map, true, spell_fight).has("no_counter") \
			or Statuses.restricts(defender, "act"):
		return false
	if Skills.rules(defender, attacker, map, false).has("counter_any"):
		return true
	return defender.can_attack_at(BattleMap.distance(attacker.cell, defender.cell))


## How many times each side strikes: Vector2i(attacker, defender). Doubling (or
## "quick_riposte" for the defender), unless either side has "wary_fighter".
static func strike_counts(attacker: Unit, defender: Unit, map: BattleMap = null) -> Vector2i:
	var counter := can_counter(attacker, defender, map)
	var counts := Vector2i(1, 1 if counter else 0)
	var att_rules := Skills.rules(attacker, defender, map, true)
	var def_rules := Skills.rules(defender, attacker, map, false)
	if att_rules.has("wary_fighter") or def_rules.has("wary_fighter"):
		return counts
	if doubles(attacker, defender, map, attacker):
		counts.x = 2
	if counter and (doubles(defender, attacker, map, attacker) or def_rules.has("quick_riposte")):
		counts.y = 2
	return counts


## List of [striker, target] pairs in the order they happen: attacker, defender,
## then follow-ups. "vantage" lets the defender strike first; "desperation" moves
## the attacker's follow-up right after its first strike.
static func strike_order(attacker: Unit, defender: Unit, map: BattleMap = null) -> Array:
	var counts := strike_counts(attacker, defender, map)
	var a := [attacker, defender]
	var d := [defender, attacker]
	var order := []
	var left_a := counts.x
	var left_d := counts.y
	if left_d > 0 and Skills.rules(defender, attacker, map, false).has("vantage"):
		order.append(d)
		left_d -= 1
	order.append(a)
	left_a -= 1
	if left_a > 0 and Skills.rules(attacker, defender, map, true).has("desperation"):
		order.append(a)
		left_a -= 1
	if left_d > 0:
		order.append(d)
		left_d -= 1
	if left_a > 0:
		order.append(a)
	if left_d > 0:
		order.append(d)
	# A brave weapon strikes twice each time (so does Raking Talons).
	var twice := {attacker: strikes_twice(attacker, defender, map, attacker),
		defender: strikes_twice(defender, attacker, map, attacker)}
	var result := []
	for pair in order:
		result.append(pair)
		if twice[pair[0]]:
			result.append(pair)
	return result


## Whether each of `u`'s strikes on `foe` hits twice: a brave weapon, or "twin_strikes"
## when it initiated and doesn't double (Raking Talons).
static func strikes_twice(u: Unit, foe: Unit, map: BattleMap, initiator: Unit) -> bool:
	if u.weapon.get("brave", false):
		return true
	return u == initiator and Skills.flag(u, "twin_strikes") and not doubles(u, foe, map, initiator)


## GBA "true hit": average of two rolls, so high rates hit more often than shown
## and low rates less often.
static func roll_hit(chance: int) -> bool:
	return (randi_range(0, 99) + randi_range(0, 99)) / 2 < chance


## Resolves one strike: {"hit", "crit", "dmg", "heal" (for the striker, from
## drain procs), "procs": [[unit, skill]] that fired}. One attack proc (striker)
## and one defense proc (target) at most.
## `crit_bonus`: extra Crit for this strike only (Fury). `forced`: "hit", "miss" or
## "crit" decides the strike (an event's @fight): no rolls, no procs, no status; with
## `damage` (0 or more), a landed one deals exactly that.
## `spell_fight`: a counter to a spell (see mods).
static func strike(attacker: Unit, defender: Unit, map: BattleMap, initiator: Unit = null, crit_bonus := 0,
		forced := "", damage := -1, spell_fight := false) -> Dictionary:
	var init := initiator if initiator else attacker
	var result := {"hit": false, "crit": false, "dmg": 0, "heal": 0, "procs": []}
	if forced == "miss" or forced == "" and not roll_hit(hit_chance(attacker, defender, map, init, spell_fight)):
		return result
	result.hit = true
	result.inflict = roll_inflict(attacker.weapon) if forced == "" else ""
	result.crit = forced == "crit" if forced != "" \
		else randi_range(0, 99) < mini(crit_chance(attacker, defender, map, init, spell_fight) + crit_bonus, 100)
	if forced != "" and damage >= 0:
		result.dmg = damage
		return result
	var effect := {}
	var attack_procs: Array = []
	if forced == "":
		attack_procs = Skills.procs(attacker, defender, map, init == attacker, "attack")
	if result.crit and forced == "":
		attack_procs += Skills.procs(attacker, defender, map, init == attacker, "crit")
	for skill in attack_procs:
		if Skills.get_data(skill).proc.effect == "lethal" and (defender.is_boss or Skills.weapon_immune(defender)):
			continue  # bosses can't be felled in one blow, nor can a weapon fell the immune
		if Skills.roll_proc(attacker, skill):
			effect = Skills.get_data(skill).proc
			result.procs.append([attacker, skill])
			break
	var kind: String = effect.get("effect", "")
	var dmg := damage(attacker, defender, map, init, effect.value if kind == "pierce" else 0.0, spell_fight,
		kind == "lower_defense")
	if kind == "damage_bonus":
		dmg += effect.value
	elif kind == "other_stat":
		dmg += floori(attacker.combat_int() * effect.value)
	elif kind == "stat_damage":
		dmg += floori(Skills.stat_value(attacker, effect.stat) * effect.value)
	dmg *= Skills.crit_taken(defender) if result.crit else 1
	if kind == "lethal":
		dmg = maxi(dmg, defender.hp)
	for skill in (Skills.procs(defender, attacker, map, init == defender, "defend") if forced == "" else []):
		var guard: Dictionary = Skills.get_data(skill).proc
		var applies: bool = (guard.effect == "reduce" and dmg > 0) \
			or (guard.effect == "survive" and dmg >= defender.hp and defender.hp > 1)
		if applies and Skills.roll_proc(defender, skill):
			if guard.effect == "reduce":
				dmg -= floori(dmg * guard.value)
			else:
				dmg = defender.hp - 1
			result.procs.append([defender, skill])
			break
	var held := Skills.sturdy(defender, dmg)
	if held[1] != "":
		result.procs.append([defender, held[1]])
	result.dmg = held[0]
	if kind == "drain":
		result.heal = floori(mini(dmg, defender.hp) * effect.value)
	return result


## Per-side numbers for the forecast window. `initiator`: who started the fight
## (null: `attacker`); `spell_fight`: it's a counter to a spell (see mods).
static func side_stats(attacker: Unit, defender: Unit, map: BattleMap, initiator: Unit = null,
		spell_fight := false) -> Dictionary:
	var init := initiator if initiator else attacker
	return {
		"dmg": damage(attacker, defender, map, init, 0.0, spell_fight),
		"hit": hit_chance(attacker, defender, map, init, spell_fight),
		"crit": crit_chance(attacker, defender, map, init, spell_fight),
		"double": doubles(attacker, defender, map, init),
		"brave": strikes_twice(attacker, defender, map, init),
		"triangle": triangle(attacker, defender),
		"multiplier": 1 if attacker.weapon.is_empty() else multiplier(attacker.weapon, defender, attacker),
		"resisted": not attacker.weapon.is_empty() and resists(defender, attacker.weapon, attacker),
		"inflict": attacker.weapon.get("inflict", {}),
	}


## The status a landed hit with `source` (a weapon or spell) inflicts, if its
## "inflict" chance rolls; "" otherwise.
static func roll_inflict(source: Dictionary) -> String:
	var inflict: Dictionary = source.get("inflict", {})
	if inflict.is_empty() or randi_range(0, 99) >= inflict.get("chance", 100):
		return ""
	return inflict.status


# --- Magic --------------------------------------------------------------------
# Spells target magic defense instead of DEF, ignore the weapon triangle and never double.

## Current MP, so a caster that has spent MP is easier to hurt with magic; plus a
## share of DEF under Arcane Hide (Skills "res_per_def").
static func magic_defense(u: Unit) -> int:
	var per: int = Skills.highest(u, "res_per_def", 0)
	return u.mp + (floori(u.combat_def() / float(per)) if per > 0 else 0)


## Physical abilities (Fire Breath) use STR against DEF instead.
## A "halve_hp" spell (Equinox) takes half the target's HP instead, never its last.
static func spell_damage(caster: Unit, target: Unit, spell: Dictionary, map: BattleMap) -> int:
	if spell.get("status_only", false):
		return 0
	if spell.get("halve_hp", false):
		return floori(target.hp / 2.0)
	var power: int = spell.power * multiplier(spell, target, caster)
	var physical: bool = spell.get("physical", false)
	var atk: int = (caster.combat_str() if physical else caster.combat_int()) + power \
		+ mods(caster, target, map, caster, true).atk
	var res: int = (target.combat_def() if physical else magic_defense(target)) + terrain_def(target, caster, map) \
		+ mods(target, caster, map, caster, true)["def" if physical else "res"]
	var dmg := maxi(0, atk - res)
	if resists(target, spell, caster):
		dmg = floori(dmg / 2.0)
	return dmg


static func spell_hit_chance(caster: Unit, target: Unit, spell: Dictionary, map: BattleMap) -> int:
	return clampi(spell_hit_margin(caster, target, spell, map), 0, 100)


## The spell's hit chance before it's capped to 0-100. Hex-style skills add Hit to
## spells that inflict a status.
static func spell_hit_margin(caster: Unit, target: Unit, spell: Dictionary, map: BattleMap) -> int:
	var hit: int = spell.hit + caster.combat_dex() * 2 + int(caster.combat_lck() * 0.5) \
		+ mods(caster, target, map, caster, true).hit
	if spell.has("inflict"):
		hit += Skills.status_spell_hit(caster, target, map)
	return hit - avoid(target, caster, map, caster, true)


static func spell_crit_chance(caster: Unit, target: Unit, spell: Dictionary, map: BattleMap = null) -> int:
	var crit: int = spell.get("crit", 0) + int(caster.combat_dex() * 0.5) + skill_crit(caster) \
		+ foe_hp_crit(caster, target) + mods(caster, target, map, caster, true).crit
	if map:
		crit += precision_crit(caster, spell_hit_margin(caster, target, spell, map))
	if Skills.flag(target, "crit_immune") or spell.get("halve_hp", false):
		return 0
	return final_crit(caster, crit - target.combat_lck() - mods(target, caster, map, caster, true).crit_avo)


## Hexcraft (Skills "hexcraft"): a random status (Statuses.random_pick) for a foe its
## spell hit, at factor * (base - the foe's LCK) %; "" otherwise.
static func hexcraft_status(caster: Unit, target: Unit) -> String:
	if target.team == caster.team:
		return ""
	for skill in Skills.of(caster):
		var hex: Dictionary = Skills.get_data(skill).get("hexcraft", {})
		if not hex.is_empty() and randi_range(0, 99) < int(hex.factor) * (int(hex.base) - target.combat_lck()):
			return Statuses.random_pick()
	return ""


## Resolves one spell hit, same shape as strike().
static func spell_strike(caster: Unit, target: Unit, spell: Dictionary, map: BattleMap) -> Dictionary:
	var result := {"hit": false, "crit": false, "dmg": 0, "heal": 0, "procs": [], "spell": true,
		"no_damage": spell.get("status_only", false)}
	if not roll_hit(spell_hit_chance(caster, target, spell, map)):
		return result
	result.hit = true
	result.inflict = roll_inflict(spell)
	if result.inflict == "":
		result.inflict = hexcraft_status(caster, target)
	if result.no_damage:
		return result
	result.crit = randi_range(0, 99) < spell_crit_chance(caster, target, spell, map)
	var dmg := spell_damage(caster, target, spell, map)
	# Duality ("other_stat"), the one proc spells roll: + part of the stat it isn't using.
	for skill in Skills.procs(caster, target, map, true, "attack"):
		var proc: Dictionary = Skills.get_data(skill).proc
		if proc.effect == "other_stat" and Skills.roll_proc(caster, skill):
			var other: int = caster.combat_int() if spell.get("physical", false) else caster.combat_str()
			dmg += floori(other * proc.value)
			result.procs.append([caster, skill])
			break
	# Arcane Aegis: a "reduce" proc of the target's that rolls against spells.
	for skill in Skills.procs(target, caster, map, false, "spell"):
		var guard: Dictionary = Skills.get_data(skill).proc
		if guard.effect == "reduce" and dmg > 0 and Skills.roll_proc(target, skill):
			dmg -= floori(dmg * guard.value)
			result.procs.append([target, skill])
			break
	var held := Skills.sturdy(target, dmg * (Skills.crit_taken(target) if result.crit else 1))
	if held[1] != "":
		result.procs.append([target, held[1]])
	result.dmg = held[0]
	# A "drain" spell (Leech) heals the caster by the damage dealt.
	if spell.get("drain", false):
		result.heal = mini(result.dmg, target.hp)
	return result


## HP each side ends on if every strike in `order` ([striker, target] pairs) lands,
## even ones a fallen side wouldn't get to make, so each side sees the whole threat
## against it: Vector2i(attacker's, defender's). Crits and procs aren't counted.
static func hp_after(attacker: Unit, defender: Unit, order: Array, atk_dmg: int, def_dmg: int) -> Vector2i:
	var hp := {attacker: attacker.hp, defender: defender.hp}
	for pair in order:
		hp[pair[1]] = maxi(0, hp[pair[1]] - (atk_dmg if pair[0] == attacker else def_dmg))
	return Vector2i(hp[attacker], hp[defender])


## The proc skills of `u` that could fire in this fight, for the forecast: [{"skill",
## "rate"}]. `strikes`: whether `u` strikes (its attack and crit procs); `struck`:
## whether it's struck by weapons (its defense procs; spells skip them).
static func forecast_procs(u: Unit, foe: Unit, map: BattleMap, initiating: bool, strikes: bool,
		struck: bool) -> Array:
	var ons: Array[String] = []
	if strikes:
		ons.append_array(["attack", "crit"])
	if struck:
		ons.append("defend")
	var result := []
	for on in ons:
		for skill in Skills.procs(u, foe, map, initiating, on):
			var proc: Dictionary = Skills.get_data(skill).proc
			if proc.effect == "lethal" and (foe.is_boss or Skills.weapon_immune(foe)):
				continue
			var rate := Skills.proc_rate(u, skill)
			if rate > 0:
				result.append({"skill": skill, "rate": mini(rate, 100)})
	return result


## Forecast for a single-target spell; the target counters with its weapon (once).
## Of the caster's procs, only Duality's ("other_stat") works on spells.
static func spell_forecast(caster: Unit, target: Unit, spell: Dictionary, map: BattleMap) -> Dictionary:
	var counter: bool = not spell.get("status_only", false) and can_counter(caster, target, map, true)
	var def_side := side_stats(target, caster, map, caster, true)
	def_side.double = false
	def_side.triangle = 0
	def_side.strikes = 1 if counter else 0
	var atk := {
		"dmg": spell_damage(caster, target, spell, map),
		"hit": spell_hit_chance(caster, target, spell, map),
		"crit": spell_crit_chance(caster, target, spell, map),
		"double": false,
		"strikes": 1,
		"triangle": 0,
		"multiplier": multiplier(spell, target, caster),
		"resisted": resists(target, spell, caster),
		"inflict": spell.get("inflict", {}),
		"procs": forecast_procs(caster, target, map, true, false, counter),
	}
	for skill in Skills.procs(caster, target, map, true, "attack"):
		if Skills.get_data(skill).proc.effect == "other_stat":
			atk.procs.push_front({"skill": skill, "rate": mini(Skills.proc_rate(caster, skill), 100)})
	def_side.procs = forecast_procs(target, caster, map, false, counter, false)
	var order := [[caster, target]]
	if counter:
		order.append([target, caster])
	var after := hp_after(caster, target, order, atk.dmg, def_side.dmg)
	atk.hp_after = after.x
	def_side.hp_after = after.y
	return {"atk": atk, "def": def_side, "can_counter": counter}


static func forecast(attacker: Unit, defender: Unit, map: BattleMap) -> Dictionary:
	# Master at Arms: the defender fights with the weapon it'll switch to.
	var switch := triangle_weapon(defender, attacker, map)
	var kept := defender.items.duplicate()
	var kept_natural := defender.natural_held
	var held_weapon: String = defender.weapon.get("name", "")
	if not switch.is_empty():
		defender.wield(switch)
	var counts := strike_counts(attacker, defender, map)
	var atk := side_stats(attacker, defender, map, attacker)
	var def := side_stats(defender, attacker, map, attacker)
	atk.double = counts.x > 1
	def.double = counts.y > 1
	# Strikes each side makes (x2 for doubling, x2 again for a brave weapon).
	atk.strikes = counts.x * (2 if atk.brave else 1)
	def.strikes = counts.y * (2 if def.brave else 1)
	atk.procs = forecast_procs(attacker, defender, map, true, true, counts.y > 0)
	def.procs = forecast_procs(defender, attacker, map, false, counts.y > 0, true)
	var after := hp_after(attacker, defender, strike_order(attacker, defender, map), atk.dmg, def.dmg)
	atk.hp_after = after.x
	def.hp_after = after.y
	if not switch.is_empty():
		def["weapon"] = defender.weapon.name
		def["switched_from"] = held_weapon
		defender.items = kept
		defender.natural_held = kept_natural
	return {"atk": atk, "def": def, "can_counter": counts.y > 0}
