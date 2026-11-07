class_name Experience
extends RefCounted
## EXP and level-ups, simplified from the GBA Fire Emblem formulas.

const EXP_PER_LEVEL := 100
## The default level cap: a unit's own is its tier's, by campaign (Unit.level_cap).
const LEVEL_CAP := 20
const KILL_BONUS := 20
## Flat EXP for each Dance (as in GBA FE) and each Inspire.
const DANCE_EXP := 10
const INSPIRE_EXP := 10
const STEAL_EXP := 10
## EXP for a spell that works without dealing damage (a heal, a cure), before
## spell_factor.
const SUPPORT_EXP := 11
## Rerolls when a level-up would give no stats at all.
const EMPTY_LEVEL_REROLLS := 2

## Growth key -> Unit property. The level-up window lays them out on its own (BattleUI.LEVEL_UP_LAYOUT).
const STATS := {
	"hp": "base_max_hp",
	"str": "strength",
	"int": "intelligence",
	"dex": "dexterity",
	"agi": "agility",
	"lck": "luck",
	"def": "defense",
	"mp": "base_max_mp",
}
const STAT_LABELS := {"hp": "HP", "str": "Str", "int": "Int", "dex": "Dex", "agi": "Agi", "lck": "Lck",  # i18n
	"def": "Def", "mp": "MP"}


## EXP a unit earns from one combat against `foe`, by their internal levels (which
## count promotions under some campaigns' rules: see Unit.internal_level).
static func combat_exp(unit: Unit, foe: Unit, dealt_damage: bool, killed: bool) -> int:
	return exp_for_levels(unit.internal_level(), foe.internal_level(), dealt_damage, killed)


## EXP a rider's mount earns from the same combat, worked out on its own: the
## mount's level against the foe's (a mount's level counts double, since mounts cap
## at Mounts.LEVEL_CAP and units at LEVEL_CAP), times its species' exp_rate. So a
## young mount under a veteran rider levels fast while the rider barely moves. When
## the campaign counts tiers into internal levels, the mount counts as a tier 1 unit
## (see Unit.internal_level).
static func mount_combat_exp(mount: Dictionary, foe: Unit, dealt_damage: bool, killed: bool) -> int:
	var level := roundi(mount.level * float(LEVEL_CAP) / Mounts.LEVEL_CAP)
	if Campaign.rule("promotion") != "keep":
		level += Campaign.rule("level_caps").trainee
	var gained := exp_for_levels(level, foe.internal_level(), dealt_damage, killed)
	return clampi(roundi(gained * Mounts.species_data(mount.species).exp_rate), 1, EXP_PER_LEVEL)


static func exp_for_levels(own_level: int, foe_level: int, dealt_damage: bool, killed: bool) -> int:
	if not dealt_damage:
		return 1
	var gained := maxi(1, int((31 + foe_level - own_level) / 3.0))
	if killed:
		gained += maxi(0, KILL_BONUS + (foe_level - own_level) * 3)
	return clampi(gained, 1, EXP_PER_LEVEL)


## Spells' EXP grows with their base MP cost (not what the caster pays after Mana
## Thrift or Blood Magic): (MP + 4) / 8, so a 4 MP spell is x1 and a 10 MP one
## x1.75. Never below x1: cheap spells earn what a weapon would.
static func spell_factor(spell: Dictionary) -> float:
	return maxf(1.0, (spell.get("mp", 0) + 4.0) / 8.0)


## `base` EXP for casting `spell`, times spell_factor, capped at one level.
static func spell_exp(base: int, spell: Dictionary) -> int:
	return clampi(roundi(base * spell_factor(spell)), 1, EXP_PER_LEVEL)


## Points one level-up gives from a `growth` rate: one per full 100%, plus one more
## at the remainder's chance (so 130% is +1, or +2 three times in ten).
static func roll_growth(growth: int) -> int:
	if growth <= 0:
		return 0
	return growth / 100 + (1 if randi_range(0, 99) < growth % 100 else 0)


## Rolls each stat against the unit's growth rates. Returns {growth_key: points} for
## stats that rose, never past their caps. Capped stats never roll, so they can't
## trigger (or absorb) the empty-level reroll.
static func roll_level_up(unit: Unit) -> Dictionary:
	var gains := {}
	for attempt in EMPTY_LEVEL_REROLLS + 1:
		for key in STATS:
			if unit.is_capped(key):
				continue
			var room: int = unit.stat_cap(key) - unit.get(STATS[key])
			var points := mini(roll_growth(unit.growth_rate(key)), room)
			if points > 0:
				gains[key] = points
		if not gains.is_empty():
			break
	return gains


static func apply_level_up(unit: Unit, gains: Dictionary) -> void:
	unit.level += 1
	unit.total_level += 1
	for key in gains:
		var prop: String = STATS[key]
		unit.set(prop, mini(unit.get(prop) + gains[key], unit.stat_cap(key)))
	if gains.has("hp"):
		unit.hp += gains.hp
	if gains.has("mp"):
		unit.mp += gains.mp
	unit.queue_redraw()
